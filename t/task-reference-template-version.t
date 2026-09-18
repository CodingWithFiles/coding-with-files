#!/usr/bin/env perl
#
# task-reference-template-version.t - the three readers of a workflow file's
# **Template Version** field, which Task 275.3 moved onto one reading:
#
#   S6  CWF::WorkflowFiles::get_template_version (via template_version)
#   S7  CWF::TaskPath::detect_format
#   S8  .cwf/scripts/migrations/migrate-v2.1-file-order
#
# Each used to scan from line 1 and stop at the first `## ` line that was not
# `## Task Reference`. Now the field is read from inside the Task Reference
# section, whose extent is same-or-higher level, with fenced lines ignored.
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

# Each case: [ name, body, expected template_version (undef = absent) ].
my @CASES = (
    [ 'normal',
      "# T\n\n## Task Reference\n- **Task**: 1\n- **Template Version**: 2.1\n\n## Goal\nx\n",
      '2.1' ],
    [ 'heading between the section and the field',
      "# T\n\n## Task Reference\n### Detail\n- **Template Version**: 2.1\n\n## Goal\n",
      '2.1' ],
    [ 'fenced example of the field outside the section',
      "# T\n\n## Task Reference\n- **Task**: 1\n\n## Goal\n```\n- **Template Version**: 2.1\n```\n",
      undef ],
    [ 'fenced example of the field inside the section',
      "# T\n\n## Task Reference\n```\n- **Template Version**: 2.1\n```\n\n## Goal\n",
      undef ],
    [ 'the section heading is matched case-insensitively',
      "# T\n\n## task reference\n- **Template Version**: 2.1\n\n## Goal\n",
      '2.1' ],
    [ 'a level-1 heading ends the section before the field',
      "## Task Reference\n- **Task**: 1\n# Elsewhere\n- **Template Version**: 2.1\n",
      undef ],
    [ 'no field',
      "# T\n\n## Task Reference\n- **Task**: 1\n\n## Goal\n",
      undef ],
);

sub write_file {
    my ($path, $body) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print $fh $body;
    close $fh or die "$path: $!";
    return $path;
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

subtest 'S7 - detect_format takes the header when it is read' => sub {
    plan tests => scalar @CASES;
    my $n = 0;
    for my $c (@CASES) {
        my ($name, $body, $want) = @$c;
        # A 2.0 file set, so a header read (2.1) and a fallback (2.0) differ.
        my $dir = "$tmp/s7-" . ++$n;
        make_path($dir);
        write_file("$dir/a-plan.md", $body);
        local $SIG{__WARN__} = sub { };
        is(CWF::TaskPath::detect_format($dir), $want // '2.0', "detect_format: $name");
    }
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
