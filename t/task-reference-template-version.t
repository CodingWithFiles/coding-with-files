#!/usr/bin/env perl
#
# task-reference-template-version.t - the three readers of a workflow file's
# **Template Version** field, which Task 275.3 moved onto one reading:
#
#   S6  CWF::WorkflowFiles::get_template_version (via template_version)
#   S7  CWF::TaskPath::detect_format, and the mismatch warning it emits
#   S8  .cwf/scripts/migrations/migrate-v2.1-file-order
#
# Each used to scan from line 1 and stop at the first `## ` line that was not
# `## Task Reference`. Now the field is read from inside the Task Reference
# section, whose extent is same-or-higher level, with fenced lines ignored.
#
# S7 covers both halves of detect_format's contract: the value returned, and
# the five-line diagnostic warned when a read header disagrees with what the
# files indicate. The warning is asserted by list length plus the identifying
# first line -- not by pinning all five texts, three of which are advisory
# prose whose rewording is not a defect.
#
# Tier C for S8: requires git.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Cwd qw(abs_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::Common qw(run_quiet);
use CWF::WorkflowFiles qw(get_template_version template_version);
use CWF::TaskPath ();

my $tmp    = tempdir(CLEANUP => 1);
my $script = abs_path("$FindBin::Bin/../.cwf/scripts/migrations/migrate-v2.1-file-order");

# Each case: [ name, body, expected template_version (undef = absent),
#              warnings detect_format emits for this body ].
#
# The fourth column is stated per case rather than derived from the third. It
# records an independent property -- that the mismatch precondition holds --
# which a predicate such as `defined $want ? 5 : 0` would couple to the very
# column it exists to corroborate. Five, not one: detect_format emits five
# warn calls per mismatch. The counts hold only because S7 builds a fresh
# directory per case; the warning is memoised once per path, so consolidating
# the fixtures would silently drop every expectation to 0.
my @CASES = (
    [ 'normal',
      "# T\n\n## Task Reference\n- **Task**: 1\n- **Template Version**: 2.1\n\n## Goal\nx\n",
      '2.1', 5 ],
    [ 'heading between the section and the field',
      "# T\n\n## Task Reference\n### Detail\n- **Template Version**: 2.1\n\n## Goal\n",
      '2.1', 5 ],
    [ 'fenced example of the field outside the section',
      "# T\n\n## Task Reference\n- **Task**: 1\n\n## Goal\n```\n- **Template Version**: 2.1\n```\n",
      undef, 0 ],
    [ 'fenced example of the field inside the section',
      "# T\n\n## Task Reference\n```\n- **Template Version**: 2.1\n```\n\n## Goal\n",
      undef, 0 ],
    [ 'the section heading is matched case-insensitively',
      "# T\n\n## task reference\n- **Template Version**: 2.1\n\n## Goal\n",
      '2.1', 5 ],
    [ 'a level-1 heading ends the section before the field',
      "## Task Reference\n- **Task**: 1\n# Elsewhere\n- **Template Version**: 2.1\n",
      undef, 0 ],
    [ 'no field',
      "# T\n\n## Task Reference\n- **Task**: 1\n\n## Goal\n",
      undef, 0 ],
);

sub write_file {
    my ($path, $body) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print $fh $body;
    close $fh or die "$path: $!";
    return $path;
}

# Run $code with warnings captured; returns the list of warnings emitted. The
# shape is copied from t/workflowfiles-v21.t:23 rather than called: that one is
# a file-scoped sub, neither exported nor in t/lib/CWFTest/. It discards the
# code's return value, so a caller wanting both captures the return separately.
sub warnings_from {
    my ($code) = @_;
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };
    $code->();
    return @warnings;
}

# The readers open files as bytes today, so no file case can carry a decoded
# KELVIN SIGN; the pattern is pinned directly for the day one decodes.
subtest 'the section pattern folds ASCII case only' => sub {
    plan tests => 1;
    unlike("## Tas\x{212A} Reference", $CWF::WorkflowFiles::TASK_REFERENCE_RE,
           'KELVIN SIGN does not fold to k');
};

subtest 'S6 - template_version and get_template_version' => sub {
    plan tests => 2 * @CASES + 2;
    my $n = 0;
    for my $c (@CASES) {
        my ($name, $body, $want) = @$c;
        my $f = write_file("$tmp/s6-" . ++$n . '.md', $body);
        is(template_version($f), $want, "template_version: $name");
        is(get_template_version($f), $want // '1.0', "get_template_version: $name");
    }
    is(template_version("$tmp/nonexistent.md"), undef, 'unreadable file: undef');
    is(get_template_version("$tmp/nonexistent.md"), '1.0', 'unreadable file: 1.0');
};

# No plan count: the assertion set is asymmetric -- three assertions for each
# case that warns, two for each that does not -- so no multiplier of @CASES is
# correct and a hard-coded count would assert a uniformity this subtest lacks.
subtest 'S7 - detect_format takes the header when it is read' => sub {
    my $n = 0;
    for my $c (@CASES) {
        my ($name, $body, $want, $want_warnings) = @$c;
        # A 2.0 file set, so a header read (2.1) and a fallback (2.0) differ.
        my $dir = "$tmp/s7-" . ++$n;
        make_path($dir);
        write_file("$dir/a-plan.md", $body);
        my $got;
        my @warnings = warnings_from(sub { $got = CWF::TaskPath::detect_format($dir) });
        is($got, $want // '2.0', "detect_format: $name");
        # Length, not the five texts: three of the five are advisory prose, and
        # only the first carries the identity of what mismatched. A filtered
        # count would still pass with four fifths of the diagnostic deleted.
        is(scalar @warnings, $want_warnings, "warnings emitted: $name");
        next unless $want_warnings;
        like($warnings[0], qr/^WARNING: Version mismatch in \Q$dir\E$/,
             "first warning names the path: $name");
    }
    # The other thing `plan tests` was doing: asserting every case ran. This
    # counts iterations, not assertions, so it is immune to the asymmetry that
    # ruled out a plan count -- and it keeps a future `next`/`last` in the loop,
    # or a case dropped from @CASES, from shrinking coverage silently.
    is($n, scalar @CASES, 'every case ran');
    done_testing;
};

SKIP: {
    skip 'git not available', 1 unless run_quiet('git', '--version') == 0;
    skip 'migration script not executable', 1 unless -x $script;

    subtest 'S8 - the migration reads the header the same way' => sub {
        plan tests => scalar @CASES;
        my $n = 0;
        for my $c (@CASES) {
            my ($name, $body, $want) = @$c;
            my $repo = "$tmp/s8-" . ++$n;
            make_path("$repo/implementation-guide/25-feature-old-order");
            run_quiet('git', '-C', $repo, 'init', '-q') == 0 or die 'git init';
            # No e-implementation-exec.md: the filename fallback must not decide.
            write_file("$repo/implementation-guide/25-feature-old-order/a-task-plan.md", $body);
            my $out = do {
                my $guard = TRTV::Chdir->new($repo);
                open my $ph, '-|', $script, '25' or die "run $script: $!";
                local $/;
                my $o = <$ph> // '';
                close $ph;
                $o;
            };
            my $said = $out =~ /is v2\.1 format - proceeding/ ? '2.1'
                     : $out =~ /is not v2\.1 format/          ? undef
                     :                                          'no verdict';
            is($said, $want, "migration: $name");
        }
    };
}

{
    package TRTV::Chdir;
    sub new {
        my ($class, $to) = @_;
        my $from = Cwd::getcwd();
        chdir $to or die "chdir $to: $!";
        return bless { from => $from }, $class;
    }
    sub DESTROY {
        my ($self) = @_;
        local ($!, $@);
        chdir $self->{from} or warn "cannot chdir back to $self->{from}: $!\n";
        return;
    }
}

done_testing;
