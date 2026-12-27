#!/usr/bin/env perl
#
# validate-perl-conventions.t - Unit tests for CWF::Validate::PerlConventions
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(mode_guard);

CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::Validate::PerlConventions', qw(validate)) }

# Fixture roots hold none of the files the real exemption tables name, so a
# fixture run would report every entry as unused. Fixture runs see empty
# tables (TC-14c puts the real Git -z one back); validate_tree runs the real
# ones on the live tree.
my %REAL_GIT_Z = %CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT;
our (%FIXTURE_GIT_Z, %FIXTURE_IO);
sub validate_tree { return CWF::Validate::PerlConventions::validate(@_) }
{
    no warnings 'redefine';
    *validate = sub {
        local %CWF::Validate::PerlConventions::IO_BYTES_EXEMPT = %FIXTURE_IO;
        local %CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT = %FIXTURE_GIT_Z;
        return CWF::Validate::PerlConventions::validate(@_);
    };
}

# The violations of the rules that predate the walk: TC-U3..TC-U10 assert on
# those, and their qx{git} and raw-open fixtures trip the per-match rows too.
sub legacy {
    return grep { $_->{field} !~ /\A(?:no_shell_spawn|io_boundary|init_script)\z/ } validate(@_);
}

# Build a fixture file under $root at $rel with $content.
sub write_fixture {
    my ($root, $rel, $content) = @_;
    my $abs = "$root/$rel";
    my ($dir) = $abs =~ m{^(.*)/[^/]+$};
    make_path($dir) if $dir && !-d $dir;
    CWFTest::Fixtures::write_file($abs, $content);
    return $abs;
}

# Each subtest builds a fresh fixture root so cases stay isolated.
sub fresh_root { return tempdir(CLEANUP => 1) }

#==============================================================================
# Source-pragma assertion
#==============================================================================

subtest 'TC-U1: module with non-ASCII + use utf8; passes' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T1.pm', <<'PERL');
package CWF::T1;
use strict;
use warnings;
use utf8;
my $em = "—";
1;
PERL
    my @v = validate($root);
    is(scalar @v, 0, 'no violations when use utf8; declared');
};

subtest 'TC-U2: module without use utf8; fails source-pragma (unconditional)' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T2.pm', <<'PERL');
package CWF::T2;
use strict;
use warnings;
my $em = "—";
1;
PERL
    my @v = validate($root);
    is(scalar @v, 1, 'exactly one violation for missing use utf8;');
    is($v[0]{field}, 'use_utf8', 'violation field = use_utf8');
};

subtest 'TC-U2c: missing use strict / use warnings each fail' => sub {
    plan tests => 5;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T2c.pm', <<'PERL');
package CWF::T2c;
use warnings;
use utf8;
1;
PERL
    my @v = validate($root);
    is(scalar @v, 1, 'missing use strict is one violation');
    is($v[0]{field}, 'use_strict', 'violation field = use_strict');

    $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T2d.pm', <<'PERL');
package CWF::T2d;
use strict;
use utf8;
1;
PERL
    @v = validate($root);
    is(scalar @v, 1, 'missing use warnings is one violation');
    is($v[0]{field}, 'use_warnings', 'violation field = use_warnings');

    # The remediation string for use_utf8 has always told the author to add the
    # pragma "after 'use strict; use warnings;'". Until now nothing checked that
    # the preamble it names exists.
    $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T2e.pm', "package CWF::T2e;\n1;\n");
    @v = validate($root);
    is_deeply(
        [ sort map { $_->{field} } @v ],
        [ qw(use_strict use_utf8 use_warnings) ],
        'a bare package fails all three preamble rules',
    );
};

subtest 'TC-U2b: ASCII-only module without use utf8; ALSO fails (rule is unconditional)' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/T2b.pm', <<'PERL');
package CWF::T2b;
use strict;
use warnings;
my $msg = "no special characters here";
1;
PERL
    my @v = validate($root);
    is(scalar @v, 1, 'pragma is required even with no non-ASCII bytes');
    is($v[0]{field}, 'use_utf8', 'violation field = use_utf8');
};

#==============================================================================
# Git output-capture assertion (scripts only)
#==============================================================================

subtest 'TC-U3: script captures git status without -z fails git-z' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s3', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain};
PERL
    my @v = legacy($root);
    is(scalar @v, 1, 'exactly one violation for missing -z');
    is($v[0]{field}, 'git_z', 'violation field = git_z');
};

subtest 'TC-U4: script captures git status with -z passes' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s4', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain -z};
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'no violations when -z is present');
};

subtest 'TC-U4b: script uses open(-|, git, ...status, -z) passes' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s4b', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
open(my $fh, '-|', 'git', '-C', '/tmp', 'status', '--porcelain', '-z')
    or die $!;
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'open-pipe form with -z is recognised');
};

subtest 'TC-U4c: bareword open my $fh, -|, git, ..., -z passes (no parens)' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s4c', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
open my $fh, '-|', 'git', 'status', '--porcelain', '-z'
    or die $!;
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'bareword open form with -z is also recognised');
};

subtest 'TC-U4d: bareword open my $fh, -|, git, ...status (no -z) fails' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s4d', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
open my $fh, '-|', 'git', 'status', '--porcelain'
    or die $!;
PERL
    my @v = legacy($root);
    is(scalar @v, 1, 'bareword open without -z is flagged');
    is($v[0]{field}, 'git_z', 'violation field = git_z');
};

subtest 'TC-U5: offending pattern only inside POD passes' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s5', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;

=head1 NOTES

Run something like C<git status --porcelain> to see the working tree.

=cut

print "no actual git invocation here\n";
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'POD-only mention is not a violation');
};

subtest 'TC-U6: system(git, log, --, $path) without captured output passes' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s6', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
system('git', 'log', '--oneline', '--', '/tmp/some/path');
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'arg-only path use (no captured output) is out of scope');
};

#==============================================================================
# Shebang assertion (universal — every Perl script in scan roots)
#==============================================================================

subtest 'TC-U3c: hardcoded -C shebang rejected regardless of trailing flags' => sub {
    plan tests => 3;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s3c', <<'PERL');
#!/usr/bin/perl -CDSLA
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain -z};
PERL
    my @v = legacy($root);
    is(scalar @v, 1, 'exactly one violation (shebang); -z is present so no git_z complaint');
    is($v[0]{field}, 'shebang', 'violation field = shebang');
    is($v[0]{expected}, '#!/usr/bin/env perl', 'expected literal = env perl');
};

subtest 'TC-U3b: capturing script with env shebang passes shebang; only -z violation' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s3b', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain};
PERL
    my @v = legacy($root);
    is(scalar @v, 1, 'env shebang passes; only -z violation remains');
    is($v[0]{field}, 'git_z', 'sole violation field = git_z');
};

#==============================================================================
# Allowlist
#==============================================================================

subtest 'TC-U7: grandfathered file skips git-z but not shebang or source-pragma' => sub {
    plan tests => 3;
    my $root = fresh_root();
    my $rel  = '.cwf/scripts/hooks/legacy-hook';
    write_fixture($root, $rel, <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
{ no warnings 'once'; $CWF::TaskPath::TRAP_BROKEN_TREE = 1 }
my $out = qx{git diff --name-only};
my $em = "—";
PERL
    local @CWF::Validate::PerlConventions::GRANDFATHERED = ($rel);
    my @v = legacy($root);
    is(scalar @v, 1, 'exactly one violation (use_utf8) — git-z skipped by grandfathering, shebang already env perl');
    is($v[0]{field}, 'use_utf8', 'allowlist does not silence source-pragma');
    like($v[0]{file}, qr/legacy-hook$/, 'violation cites the grandfathered file');
};

#==============================================================================
# New universal shebang rule coverage
#==============================================================================

subtest 'TC-U9: env perl + -z + use utf8; passes with zero violations' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s9', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain -z};
PERL
    my @v = legacy($root);
    is(scalar @v, 0, 'canonical-form script has no violations');
};

subtest 'TC-U10: hardcoded -CDSLA shebang rejected even with -z present' => sub {
    plan tests => 3;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s10', <<'PERL');
#!/usr/bin/perl -CDSLA
use strict;
use warnings;
use utf8;
my $out = qx{git status --porcelain -z};
PERL
    my @v = legacy($root);
    is(scalar @v, 1, '-z is present so no git_z; only shebang violation');
    is($v[0]{field}, 'shebang', 'violation field = shebang');
    is($v[0]{expected}, '#!/usr/bin/env perl', 'expected literal = env perl');
};

#==============================================================================
# Discovery filter
#==============================================================================

subtest 'TC-U8: non-Perl files are ignored' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/notes.txt', "An — em-dash here.\n");
    my @v = validate($root);
    is(scalar @v, 0, 'plain-text files are not Perl and are skipped');
};

#==============================================================================
# Phase-set contract (Task 264)
#
# A source-matching rule's failure mode is silently never matching, which passes
# a clean tree whether or not it works. So the POSITIVE case is planted, and the
# comment-only negative is what proves the match is call-shaped rather than a
# name grep.
#==============================================================================

subtest 'TC-P1: a direct get_workflow_files call is a violation' => sub {
    plan tests => 3;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/P1.pm', <<'PERL');
package CWF::P1;
use strict;
use warnings;
use utf8;
sub go {
    my $files = CWF::WorkflowFiles::V21::get_workflow_files('feature');
    return scalar @$files;
}
1;
PERL
    # TWO violations since Task 265, and the fixture earns both: it takes a bare
    # arrayref (row 1) AND reaches a version backend directly (row 2). They are
    # distinct defects with distinct remedies — fixing row 1 alone, by switching
    # to V21::phase_set, leaves row 2 standing and the caller still picking the
    # backend, detecting the format and sniffing the type for itself.
    my @v = sort { $a->{field} cmp $b->{field} } validate($root);
    is(scalar @v, 2, 'two violations — the call breaks two rules');
    is_deeply([ map { $_->{field} } @v ],
              [ 'phase_set_contract', 'phase_set_owner' ],
              'the shape rule and the route rule both fire');
    is_deeply([ map { $_->{expected} } @v ],
              [ 'a phase_set call', 'a CWF::TaskLayout call' ],
              'and each names its own replacement');
};

subtest 'TC-P1a: the route rule fires on its own for a correctly-shaped call' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/P1a.pm', <<'PERL');
package CWF::P1a;
use strict;
use warnings;
use utf8;
sub go {
    my $set = CWF::WorkflowFiles::V21::phase_set('feature');
    return $set->{determined};
}
1;
PERL
    # The RIGHT shape by the WRONG route: this call gets a proper
    # determinability-carrying hashref, so row 1 is satisfied. What is still
    # wrong is that the caller picked the backend itself.
    my @v = validate($root);
    is(scalar @v, 1, 'exactly one violation');
    is($v[0]{field}, 'phase_set_owner',
       'row 2 catches what row 1 cannot: the right answer by the wrong route');
};

subtest 'TC-P1c: a list-context state metric is caught' => sub {
    plan tests => 3;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/P1c.pm', <<'PERL');
package CWF::P1c;
use strict;
use warnings;
use utf8;
sub bad {
    my @r = CWF::TaskState::state_done('/some/dir');
    return @r ? $r[0] : undef;
}
1;
PERL
    my @v = grep { $_->{field} eq 'state_metric_context' } validate($root);
    is(scalar @v, 1, 'the list-context assignment is caught');

    # The hazard the rule exists for: `@r` is TRUE when state_done answered
    # undef, so `@r ? ...` above reads "unknown" as "got a value".
    like($v[0]{fix}, qr/one-element list containing undef/,
         'and the remediation names why, not just what');

    # Scalar context is not flagged.
    my $ok = fresh_root();
    write_fixture($ok, '.cwf/lib/CWF/P1d.pm', <<'PERL');
package CWF::P1d;
use strict;
use warnings;
use utf8;
sub good {
    my $r = CWF::TaskState::state_done('/some/dir');
    return defined $r ? $r : undef;
}
1;
PERL
    my @none = grep { $_->{field} eq 'state_metric_context' } validate($ok);
    is(scalar @none, 0, 'a scalar-context call is not flagged');
};

subtest 'TC-P1b: the sniff rule is keyed on shape, not on one anchor' => sub {
    plan tests => 3;

    # Three copies of this sniff existed and all three used `^`. A row keyed to
    # that literal would miss the next copy — the first one written to this
    # project's own \A convention.
    for my $anchor ('^', '\\A') {
        my $root = fresh_root();
        write_fixture($root, '.cwf/lib/CWF/P1b.pm', <<"PERL");
package CWF::P1b;
use strict;
use warnings;
use utf8;
sub sniff {
    my (\$dir) = \@_;
    my (\$type) = \$dir =~ /$anchor\[0-9.\]+-(\[a-z\]+)-/;
    return \$type || 'feature';
}
1;
PERL
        my @v = grep { $_->{field} eq 'task_type_sniff' } validate($root);
        is(scalar @v, 1, "the $anchor-anchored copy is caught");
    }

    # And the owner is not flagged for holding the one implementation. Run
    # against the REAL repo, because that is where the canonical sniff lives —
    # a fixture copy would be testing the exemption list against itself.
    my @owner = grep { $_->{field} eq 'task_type_sniff' }
                validate_tree("$FindBin::Bin/..");
    is(scalar @owner, 0, 'the canonical implementation is not flagged as a copy');
};

subtest 'TC-P2: the exempt files do not fire' => sub {
    my @exempt = sort keys %CWF::Validate::PerlConventions::PHASE_SET_EXEMPT;
    plan tests => scalar @exempt;

    for my $rel (@exempt) {
        my $root = fresh_root();
        write_fixture($root, $rel, <<'PERL');
package CWF::Exempt;
use strict;
use warnings;
use utf8;
sub go { return CWF::WorkflowFiles::V20::get_workflow_files('feature') }
1;
PERL
        my @v = grep { $_->{field} eq 'phase_set_contract' } validate($root);
        is(scalar @v, 0, "$rel is exempt");
    }
};

subtest 'TC-P3: a mention in a comment or POD is not a call' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/P3.pm', <<'PERL');
package CWF::P3;
use strict;
use warnings;
use utf8;

=head1 NAME

Replaces get_workflow_files($type) with the phase-set contract.

=cut

# Historically this called get_workflow_files($type) directly.
sub go { return 1 }
1;
PERL
    my @v = grep { $_->{field} eq 'phase_set_contract' } validate($root);
    is(scalar @v, 0, 'neither the POD nor the comment satisfies the rule');
};

subtest 'TC-P4: a sub definition and an export entry are not calls' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/lib/CWF/P4.pm', <<'PERL');
package CWF::P4;
use strict;
use warnings;
use utf8;
use Exporter 'import';
our @EXPORT_OK = qw(get_workflow_files);
sub get_workflow_files { return [] }
1;
PERL
    my @v = grep { $_->{field} eq 'phase_set_contract' } validate($root);
    is(scalar @v, 0, 'defining and exporting the function is not calling it');
};

#==============================================================================
# glob_enumeration (Task 271) — the rule is the only standing defence against
# reintroducing the csh word-splitting defect, so its COVERAGE is asserted as
# code, not merely by the tree happening to be clean today.
#==============================================================================

subtest 'TC-12: glob_enumeration matches every call form that reintroduces the defect' => sub {
    my @positive = (
        [ 'paren call'          => 'my @d = glob("$dir/*-*-*");'      ],
        [ 'bare double-quoted'  => 'for my $d (glob "$dir/*") { }'    ],
        [ 'bare single-quoted'  => 'my @d = glob \'lib/*.pm\';'       ],
        [ 'scalar variable'     => 'my @d = glob $pat;'               ],
        [ 'fully qualified'     => 'my @d = File::Glob::glob($p);'    ],
        # csh_glob IS the word-splitting implementation. The (?<!\w) lookbehind
        # was written to exclude bsd_glob and excluded this by the same accident,
        # which would have let `use File::Glob qw(csh_glob)` reintroduce the
        # exact defect with the rule silent.
        [ 'csh_glob'            => 'my @d = csh_glob("$dir/*");'      ],
        [ 'qualified csh_glob'  => 'my @d = File::Glob::csh_glob($p);'],
    );
    my @negative = (
        [ 'bsd_glob'            => 'my @d = File::Glob::bsd_glob($p, $f);' ],
        [ 'bare bsd_glob'       => 'my @d = bsd_glob($pattern);'      ],
        [ 'a name containing it'=> 'sub globulate { return 1 }'       ],
        [ 'a hash key'          => 'my $x = $e->{globs};'             ],
        [ 'opendir, the answer' => 'opendir(my $dh, $dir) or return;' ],
        # The two RESIDUALS the rule's own comment states. They are negatives
        # here not because they are safe but because the rule does not reach
        # them: the discriminating class decides on the character after the
        # name. Pinned as executable negatives so a later widening or narrowing
        # of the pattern shows up as a test change rather than as silence.
        [ 'residual: glob @list'   => 'my @d = glob @patterns;'       ],
        [ 'residual: glob join()'  => 'my @d = glob join("/", $a, $b);' ],
    );
    plan tests => scalar(@positive) + scalar(@negative);

    for my $case (@positive, @negative) {
        my ($label, $code) = @$case;
        my $expect_hit = (grep { $_->[0] eq $label } @positive) ? 1 : 0;
        my $root = fresh_root();
        write_fixture($root, '.cwf/lib/CWF/G.pm', <<"PERL");
package CWF::G;
use strict;
use warnings;
use utf8;
sub f { $code }
1;
PERL
        my $hit = grep { $_->{field} eq 'glob_enumeration' } validate($root);
        is($hit ? 1 : 0, $expect_hit,
           $expect_hit ? "matches: $label" : "does not match: $label");
    }
};

subtest 'TC-12b: the rule does not fire on its own definition' => sub {
    plan tests => 1;
    # PerlConventions.pm is inside its own scan roots and this row has an EMPTY
    # exemption set, so a message string written with a matching call form in it
    # would make the file violate the rule it defines. It happened once during
    # implementation, via a TRAILING comment (the stripper deliberately leaves
    # those, to avoid mangling qr/#/), which is why this is asserted rather than
    # trusted.
    my $repo = "$FindBin::Bin/..";
    my @v = grep { $_->{field} eq 'glob_enumeration' } validate_tree($repo);
    is(scalar @v, 0, 'the live tree has no glob_enumeration violation')
        or diag(explain([map { $_->{file} } @v]));
};

#==============================================================================
# Row 8 (Task 289.4, TC numbers: its e-testing-plan.md) — the walker's
# primitives are called from CWF::TaskPath only.
#==============================================================================

subtest 'TC-20/20b/20c: task_tree_listing fires on a call outside TaskPath.pm, and only there' => sub {
    my @cases = (
        [ 'list_task_dirs outside', '.cwf/lib/CWF/W.pm', 'my @d = CWF::TaskPath::list_task_dirs($dir);', 1 ],
        [ 'read_task_level outside', '.cwf/scripts/w', 'my $l = read_task_level($dir);', 1 ],
        [ 'inside TaskPath.pm', '.cwf/lib/CWF/TaskPath.pm', 'my @d = list_task_dirs($dir); my $l = read_task_level($d);', 0 ],
        [ 'a comment', '.cwf/lib/CWF/W.pm', "1;\n# list_task_dirs(\$dir) was here", 0 ],
        [ 'an export entry', '.cwf/lib/CWF/W.pm', 'our @EXPORT_OK = qw(list_task_dirs read_task_level);', 0 ],
        # The residual the row's comment records: a hand-written walker is not
        # call-shaped. Pinned so a widening shows as a test change.
        [ 'residual: an opendir walker', '.cwf/lib/CWF/W.pm', 'opendir(my $dh, $dir) or return; my @e = readdir $dh;', 0 ],
    );
    plan tests => scalar @cases;
    for my $case (@cases) {
        my ($label, $rel, $code, $expect) = @$case;
        my $root = fresh_root();
        my $head = $rel =~ m{/scripts/} ? "#!/usr/bin/env perl\n" : "package CWF::W;\n";
        write_fixture($root, $rel, "${head}use strict;\nuse warnings;\nuse utf8;\nsub f { $code }\n1;\n");
        my $hit = grep { $_->{field} eq 'task_tree_listing' } validate($root);
        is($hit ? 1 : 0, $expect, ($expect ? 'fires: ' : 'does not fire: ') . $label);
    }
};

subtest 'TC-20d: the live tree, PerlConventions.pm included, has no task_tree_listing violation' => sub {
    plan tests => 1;
    my @v = grep { $_->{field} eq 'task_tree_listing' } validate_tree("$FindBin::Bin/..");
    is(scalar @v, 0, 'none') or diag(explain([map { $_->{file} } @v]));
};

# Task 291 TC-21/TC-22 (its e-testing-plan.md); TC-23 is the live-tree case above,
# which validates every row.
subtest 'Task 291 TC-21/22: task_tree_second_listing fires on a second opendir in TaskPath.pm only' => sub {
    my $one = 'opendir(my $dh, $dir) or return; my @e = readdir $dh;';
    my @cases = (
        [ 'two in TaskPath.pm', '.cwf/lib/CWF/TaskPath.pm', "$one opendir(my \$d2, \$x) or return;", 1 ],
        [ 'one in TaskPath.pm', '.cwf/lib/CWF/TaskPath.pm', $one, 0 ],
        [ 'the second in a comment', '.cwf/lib/CWF/TaskPath.pm', "$one\n# opendir(my \$d2, \$x)", 0 ],
        [ 'two elsewhere', '.cwf/lib/CWF/W.pm', "$one opendir(my \$d2, \$x) or return;", 0 ],
    );
    plan tests => scalar @cases + 1;
    for my $case (@cases) {
        my ($label, $rel, $code, $expect) = @$case;
        my $root = fresh_root();
        write_fixture($root, $rel, "package CWF::W;\nuse strict;\nuse warnings;\nuse utf8;\nsub f { $code\n}\n1;\n");
        my $hit = grep { $_->{field} eq 'task_tree_second_listing' } validate($root);
        is($hit ? 1 : 0, $expect, ($expect ? 'fires: ' : 'does not fire: ') . $label);
    }
    my @v = grep { $_->{field} eq 'task_tree_second_listing' } validate_tree("$FindBin::Bin/..");
    is(scalar @v, 0, 'the live tree: none') or diag(explain([map { $_->{file} } @v]));
};

#==============================================================================
# The -z arm over the shared call form (Task 272)
#==============================================================================

subtest 'TC-14: a path-emitting capture_git call without -z fires git_z' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s14', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $out = capture_git({ stderr => 'inherit' }, 'ls-files', '--others');
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 1, 'the migrated call form is still visible to the -z rule');
    is($v[0]{file}, '.cwf/scripts/s14', 'named at the file that carries it');
};

subtest 'TC-14b: the bare-args adapter forms are seen too' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s14b', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $a = capture_git_soft('ls-files', '--others');
my ($b, $c) = capture_git_lines('diff', '--name-only');
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 2, 'both delegating adapters are matched, not only the shared name');
    is($v[0]{file}, '.cwf/scripts/s14b', 'named at the file that carries them');
};

# `env => { … }` is a documented option, so an option hash containing a nested
# brace is an ordinary call shape. The first cut's `\{[^{}]*\}` could not cross the
# inner brace, so adding `env =>` to a compliant call removed it from this rule
# with no signal — the arm reintroducing the failure it exists to prevent.
subtest 'TC-14e: a nested brace in the option hash does not hide the call' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s14e', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $d = shift;
my $out = capture_git({ chdir => $d, env => { GIT_ATTR_NOSYSTEM => '1' } }, 'ls-files', '--others');
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 1, 'the nested option hash is still matched by the -z arm');
};

# The exemption is keyed on the file AND on the call, which is the whole point:
# a file-keyed entry would switch -z enforcement off for that file entirely —
# including every call written after.
subtest 'TC-14c: the exemption is call-site-granular, not file-wide' => sub {
    plan tests => 3;
    local %FIXTURE_GIT_Z = %REAL_GIT_Z;
    my $root = fresh_root();
    my $rel  = '.cwf/scripts/command-helpers/security-review-changeset';
    write_fixture($root, $rel, <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my ($anchor, $end) = @ARGV;
my @CHAIN = (':(top)');
my $exclude = [];
my $body = capture_git({ %$isolated }, 'diff', '--no-color', '--no-renames', '--no-ext-diff',
                       '--no-textconv', $anchor, $end, '--', @CHAIN);
my $numstat = capture_git('diff', '--numstat', $anchor, '--', @$exclude);
my $names = capture_git({ %$isolated }, 'diff', '--no-color', '--no-renames', '--no-ext-diff',
                        '--no-textconv', '--name-only', $anchor, $end, '--', @CHAIN);
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 2, 'the exempted body call is silent; numstat and the flag copy are not');
    like($v[0]{actual} . $v[1]{actual}, qr/numstat/, 'the numstat call, no longer exempt');
    like($v[0]{actual} . $v[1]{actual}, qr/name-only/,
         'and a call copying the body flags plus --name-only is not exempt');
};

subtest 'TC-345-17: the uncommitted plan change is exempt, a variant of it is not' => sub {
    plan tests => 2;
    local %FIXTURE_GIT_Z = %REAL_GIT_Z;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/command-helpers/plan-round-resolve', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my ($opt, $deriv, $plan_rel) = ({}, @ARGV);
my @LOG_DIFF_HARDENING = ();
my ($body, $code) = capture_git({ %$opt, chdir => $deriv, stderr => 'discard' },
    'diff', '--no-index', @LOG_DIFF_HARDENING,
    '--', "head/$plan_rel", "work/$plan_rel");
my ($names) = capture_git({ %$opt, chdir => $deriv, stderr => 'discard' },
    'diff', '--no-index', '--name-only', @LOG_DIFF_HARDENING,
    '--', "head/$plan_rel", "work/$plan_rel");
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 1, 'one of the two calls is reported');
    like($v[0]{actual}, qr/name-only/, 'the one that lists names');
};

subtest 'TC-14d: the exemption does not leak to another file' => sub {
    plan tests => 1;
    my $root = fresh_root();
    # The same call text, in a file that is not the exempted one.
    write_fixture($root, '.cwf/scripts/s14d', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $anchor = shift;
my @included = ();
my $body = capture_git('diff', "$anchor", '--', @included);
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 1, 'the exemption is keyed on the file as well as the call');
};

subtest 'Task 289.2 TC-4.1: every hook sets the broken-tree trap (AC11)' => sub {
    my $root = fresh_root();
    my $head = "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nuse utf8;\n";
    my $trap = "{ no warnings 'once'; \$CWF::TaskPath::TRAP_BROKEN_TREE = 1 }\n";
    write_fixture($root, '.cwf/scripts/hooks/no-trap', $head . "exit 0;\n");
    write_fixture($root, '.cwf/scripts/hooks/with-trap', $head . $trap . "exit 0;\n");
    write_fixture($root, '.cwf/templates/install/githooks/post-checkout.d/20-no-trap', $head . "exit 0;\n");
    write_fixture($root, '.cwf/templates/install/githooks/hook-stub', "#!/bin/sh\nexit 0\n");
    my @v = sort map { $_->{file} } grep { $_->{field} eq 'hook_trap' } validate($root);
    is_deeply(\@v, [ '.cwf/scripts/hooks/no-trap',
                     '.cwf/templates/install/githooks/post-checkout.d/20-no-trap' ],
              'a Claude Code hook and a git part without it are flagged; a shell stub is not');
    my @repo = grep { $_->{field} eq 'hook_trap' } validate_tree("$FindBin::Bin/..");
    is(scalar @repo, 0, 'this repository passes') or diag explain \@repo;
};

subtest 'Task 289.5 TC-6: the trap line counts only where it runs' => sub {
    my $root = fresh_root();
    my $head = "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nuse utf8;\n";
    my $trap = "{ no warnings 'once'; \$CWF::TaskPath::TRAP_BROKEN_TREE = 1 }\n";
    my %hook = (
        'pod-closed' => $head . "exit 0;\n\n=pod\n\n$trap\n=cut\n",
        'pod-open'   => $head . "exit 0;\n\n=head1 NOTES\n\n$trap",
        'after-end'  => $head . "exit 0;\n__END__\n$trap",
        'after-end2' => $head . "exit 0;\n  __END__ trailing\n$trap",
        'comment'    => $head . "# $trap" . "exit 0;\n",
        'in-sub'     => $head . "sub never {\n    $trap}\nexit 0;\n",
        'in-sub-col0' => $head . "sub never {\n$trap}\nexit 0;\n",
        'heredoc'    => $head . "my \$s = <<EOT;\n${trap}EOT\nexit 0;\n",
        'live'       => $head . $trap . "exit 0;\n\n=head1 NOTES\n\nx\n",
    );
    write_fixture($root, ".cwf/scripts/hooks/$_", $hook{$_}) for keys %hook;
    my @v = sort map { $_->{file} } grep { $_->{field} eq 'hook_trap' } validate($root);
    is_deeply(\@v, [ map { ".cwf/scripts/hooks/$_" } qw(after-end after-end2 comment heredoc in-sub in-sub-col0 pod-closed pod-open) ],
              'POD, a comment, a heredoc, a named sub and text after __END__ do not count; live code does');
    done_testing();
};

subtest 'Task 289.5 TC-6: an unreadable hook, hook directory or hook root is a violation' => sub {
    plan skip_all => 'modes do not bind root' if $> == 0;
    my $trap = "{ no warnings 'once'; \$CWF::TaskPath::TRAP_BROKEN_TREE = 1 }\n";
    my $ok = "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nuse utf8;\n$trap";
    my $unreadable = sub {
        my ($root) = @_;
        my @w;
        local $SIG{__WARN__} = sub { push @w, @_ };
        my @v = sort map { $_->{file} } grep { $_->{field} eq 'unreadable' } validate($root);
        return (\@v, \@w);
    };

    my $r1 = fresh_root();
    my $f = write_fixture($r1, ".cwf/scripts/hooks/locked", $ok);
    chmod 0000, $f or die $!;
    my ($v, $w) = $unreadable->($r1);
    chmod 0600, $f;
    is_deeply($v, ['.cwf/scripts/hooks/locked'], 'a mode-0000 hook file');

    # Under the githooks root, which only the hook walk visits: the source-rule
    # walk over .cwf/scripts has its own (unchanged) handling.
    my $r2 = fresh_root();
    my $sub = '.cwf/templates/install/githooks/post-checkout.d';
    write_fixture($r2, "$sub/inner", $ok);
    my $guard2 = mode_guard("$r2/$sub");
    chmod 0300, "$r2/$sub" or die $!;
    ($v, $w) = $unreadable->($r2);
    is_deeply($v, [$sub], 'a mode-0300 hook subdirectory, once');
    is_deeply($w, [], 'no warning escapes the hook walk') or diag explain $w;

    my $r3 = fresh_root();
    write_fixture($r3, ".cwf/templates/install/githooks/part", $ok);
    my $guard3 = mode_guard("$r3/.cwf/templates/install");
    chmod 0000, "$r3/.cwf/templates/install" or die $!;
    ($v, $w) = $unreadable->($r3);
    is_deeply($v, ['.cwf/templates/install/githooks'], 'a hook root behind a mode-0000 parent');

    # A crafted name cannot move the warning's split or carry a control byte out.
    my $r5 = fresh_root();
    my $gh = "$r5/.cwf/templates/install/githooks";
    write_fixture($r5, '.cwf/templates/install/githooks/part', $ok);
    my $evil = "$gh/x): \e[2J\ntail";
    if (eval { make_path($evil); 1 }) {
        my $guard5 = mode_guard($evil);
        chmod 0000, $evil or die $!;
        my @all;
        {
            local $SIG{__WARN__} = sub { push @$w, @_ };
            @all = grep { $_->{field} eq 'unreadable' } validate($r5);
        }
        ok(@all && !(grep { my $x = $_; grep { defined && /[\x00-\x1f\x7f]/ } @$x{qw(file actual fix)} } @all),
           'a crafted unreadable name: reported, and no control byte in any field') or diag explain \@all;
    } else { pass('filesystem rejects the crafted name') }

    my $r6 = fresh_root();
    my $real = fresh_root();
    write_fixture($real, 'hooks/inner', $ok);
    make_path("$r6/.cwf/scripts");
    symlink("$real/hooks", "$r6/.cwf/scripts/hooks") or die "symlink: $!";
    ($v) = $unreadable->($r6);
    is_deeply($v, ['.cwf/scripts/hooks'], 'a symlinked hook root');

    my $r4 = fresh_root();
    write_fixture($r4, ".cwf/scripts/hooks/fine", $ok);
    ($v) = $unreadable->($r4);
    is_deeply($v, [], 'a readable hook tree: none (regression)');
    my @repo = grep { $_->{field} eq 'unreadable' } validate_tree("$FindBin::Bin/..");
    is(scalar @repo, 0, 'this repository: none') or diag explain \@repo;
    done_testing();
};

subtest 'Task 289.5 TC-6: the source rules still see code after a heredoc __END__ line' => sub {
    plan tests => 1;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s289', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $doc = <<'TXT';
__END__
TXT
my $files = get_workflow_files('x');
PERL
    ok((grep { $_->{field} eq 'phase_set_contract' } validate($root)),
       'a rule still flags code after a heredoc holding __END__ (regression)');
};

#==============================================================================
# Task 303.1.3 — the shell and I/O rules, on the scanned text
#==============================================================================

my $HEAD = "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nuse utf8;\n";
my %KNOWN_FIELD = map { $_ => 1 } qw(
    use_strict use_warnings use_utf8 shebang git_z pod_wellformed hook_trap
    phase_set_contract phase_set_owner task_type_sniff state_metric_context
    line_model glob_enumeration task_tree_listing task_tree_second_listing
    no_shell_spawn io_boundary unreadable unparsed exemption_ambiguous
    exemption_unused init_script
);
my %emitted;

# One Perl file holding $body after the four-line head, at $rel.
sub seed {
    my ($body, $rel, $head) = @_;
    my $root = fresh_root();
    write_fixture($root, $rel // '.cwf/scripts/seed', ($head // $HEAD) . $body);
    my @v = validate($root);
    $emitted{ $_->{field} }++ for @v;
    return @v;
}

# The reported lines of $field's violations.
sub lines_of {
    my ($field, @v) = @_;
    return map { $_->{actual} =~ /\Aline (\d+):/ ? $1 : "?($_->{actual})" }
           grep { $_->{field} eq $field } @v;
}

my @SHELL_FAIL = (
    'system($x);', 'system $x;', 'exec(@cmd);', 'exec("$d/prog", @ARGV);',
    'exec "$d/prog", @ARGV;', "system('a|b', \@x);",
    "system('sh','-c',\$s);", "system { 'sh' } 'sh','-c',\$s;",
    "system('/bin/sh','-c',\$s);", "system('/usr/bin/env','sh');",
    'my $o = qx{id $x};', "my \$o = qx'id';", "my \$o = <<`EOT`;\nid\nEOT",
    'my $s = "@{[ `id` ]}";', '$s =~ s/x/system($c)/e;', '$s =~ s/x/@{[ `id` ]}/;',
    'open($fh,$x);', 'open($fh,"$x");', 'open($fh,$mode,@cmd);', 'open($fh,"$m",@cmd);',
    'open3($w,$r,$e,"cmd $x");', 'IPC::Cmd::run(command=>"cmd $x");',
    'IO::Pipe->new->reader("cmd $x");', 'my $o = readpipe($c);',
    # Round 1 security: any delimiter, a layered pipe mode, IO::File, a
    # wrapper program, and code after an escaped backslash.
    'my $o = qx=id $x=;', 'my $o = qx,id $x,;', "open(my \$fh, '-|:raw', \"id \$x\");",
    'my $fh = IO::File->new("id $x |");', "system('timeout', '5', 'sh', '-c', \$s);",
    'my $s = "\\\\@{[ `id` ]}";',
    # Round 2 security: IO::File forms that end past the `)`, the function
    # form, a bare new, and a word delimiter after whitespace.
    'my $fh = IO::File->new("id $x |") || die "no";', 'my @l = IO::File->new("id $x |")->getlines;',
    'IO::File::open($fh, "id $x |");', 'my $g = IO::File->new;', 'my $o = qx Xid $yX;',
    # Round 3: IO::File's subclass, a later ->open, POSIX::system, a far delimiter.
    'my $fh = FileHandle->new("id $x |");', '$fh->open("id $x |");', "POSIX::system('id');",
    'my $o = qx' . (' ' x 70) . '{id $x};',
    # Round 4: ->open split across lines, or package-qualified.
    '$fh->SUPER::open("id $x |");',
);

subtest 'TC-1 (AC5): each shell spawn is one no_shell_spawn, on its line' => sub {
    for my $s (@SHELL_FAIL) {
        my @l = lines_of('no_shell_spawn', seed("$s\n"));
        is_deeply(\@l, [5], "fires once: $s");
    }
    my %context = (
        'after a comment holding a quote'  => "foo(); # don't\nsystem \$x;\n",
        'after \$#a'                       => "for (0 .. \$#a) {\nsystem \$x;\n}\n",
        'after a pattern holding a quote'  => "next if /'/;\nsystem \$x;\n",
        'after local \$/'                  => "local \$/;\nsystem \$x;\n",
        'after a modifier control word'    => "return if length(\$s) / 2 > \$n;\nsystem \$x;\n",
        'after a bracketed modifier'       => "return 1 if (\$n) / 2 > \$m;\nsystem \$x;\nmy \$r = \$q / 3;\n",
        'after a modifier after a block'   => "return { ok => 0 } if (\$u) / \$t > \$x;\nsystem \$x;\nmy \$r = \$q / 3;\n",
        'after a do block divided'         => "my \$avg = do { sum(\@x) } / \$n;\nsystem \$x;\nmy \$r = \$q / 3;\n",
    );
    for my $label (sort keys %context) {
        my @l = lines_of('no_shell_spawn', seed($context{$label}));
        is_deeply(\@l, [6], "a raw system on the next line, $label");
    }
    my @l = lines_of('no_shell_spawn',
        seed("sub f { return 1 if \$x }\nmy \$avg = (\$a + \$b) / 2;\nsystem \$x;\nmy \$h = \$t / 2;\n"));
    is_deeply(\@l, [7], 'a modifier control word does not arm a later bracket');
    @l = lines_of('no_shell_spawn',
        seed("my \@k;\n# walk\nE: for my \$e (\@a) {\n    \$n++;\n}\n-s \$f && system \$x;\nmy \$y = \$f;\n"));
    is_deeply(\@l, [10], 'a labelled loop after a comment is a block');
    @l = lines_of('no_shell_spawn',
        seed("for my (\$k, \$v) (\%h) {\n    \$n++;\n}\n-s \$f && system \$x;\nmy \$y = \$f;\n"));
    is_deeply(\@l, [8], 'a multi-variable foreach is a block');
    @l = lines_of('no_shell_spawn', seed("my \$avg = do # n\n{ sum(\@x) } / \$n;\nsystem \$x;\nmy \$r = \$q / 3;\n"));
    is_deeply(\@l, [7], 'a do block after a comment is a value');
    @l = lines_of('no_shell_spawn',
        seed("for my # c\n(\$k, \$v) (\%h) {\n    \$n++;\n}\n-s \$f && system \$x;\nmy \$y = \$f;\n"));
    is_deeply(\@l, [9], 'a foreach with a comment before its variables is a block');
    for my $head ('for my$x (@a) {', 'for my($k, $v) (%h) {') {
        @l = lines_of('no_shell_spawn', seed("$head\n    \$n++;\n}\n/\"/ and next;\nsystem \$x;\nmy \$y = \"a\";\n"));
        is_deeply(\@l, [9], "no space after the declarator: $head");
    }
    @l = lines_of('no_shell_spawn',
        seed("if (\$x) # a long note\n{\n    \$n++;\n}\n-s \$f && system \$x;\nmy \$y = \$f;\n"));
    is_deeply(\@l, [9], 'a condition with its block after a comment and a newline');
    @l = lines_of('no_shell_spawn', seed("\$fh->\n        open(\"id \$x |\");\n"));
    is_deeply(\@l, [6], 'an ->open split across lines, on the line of open');
    done_testing();
};

subtest 'TC-2 (AC5): inside CWF::IO the shell rule still fires' => sub {
    my $head = "package CWF::IO;\nuse strict;\nuse warnings;\nuse utf8;\n";
    my @in_io = (
        'my $o = `id`;', 'my $o = qx(id);', 'my $o = qx{id};', 'my $o = readpipe($c);',
        "my \$o = <<`EOT`;\nid\nEOT", 'open(my $fh, "| $c");', "open(my \$fh, '-|', \"cmd \$x\");",
        'open($fh,$x);', 'open($fh,$mode,@cmd);', 'open3($w,$r,$e,"cmd $x");',
        'IPC::Cmd::run(command=>"cmd $x");', 'IO::Pipe->new->reader("cmd $x");',
        "open(my \$fh, '-|:raw', \"id \$x\");", 'my $fh = IO::File->new("id $x |");',
        'my $fh = IO::File->new("id $x |") || die "no";', 'IO::File::open($fh, "id $x |");',
    );
    for my $s (@in_io) {
        my @v = seed("$s\n1;\n", '.cwf/lib/CWF/IO.pm', $head);
        is_deeply([lines_of('no_shell_spawn', @v)], [5], "fires in IO.pm: $s");
        is((grep { $_->{field} eq 'io_boundary' } @v), 0, "and IO.pm stays exempt from io_boundary: $s");
    }
    done_testing();
};

subtest 'TC-3 (AC5): list-form spawns and words that are not calls pass' => sub {
    my @pass = (
        "system('git',\@a);", 'system("git",@a);', 'system { $p } @a;',
        "open(\$fh,'-|');", "open(my \$fh,'-|','git',\@a);",
        'my $m = "exec system";', "my \$shape='exec';", 'my @w = qw(system exec);',
        'my $v = $h{exec};', "no warnings 'exec';",
        '-s $f;', 'my %h = (y => 1);', 'my ($s) = /\A(.*)\.md\z/;', "my \@p = split /'/, \$s;",
        'my %o = (format => $x);', "if (\$x) {\n    system('git', \@a);\n}",
        # Round 1 robustness: block positions and the shift/heredoc split.
        "print STDERR <<EOT;\nhello\nEOT", 'my $n = $x << 2;', "if (\$x) { bar }\n-s \$f;",
        "else { bar }\nmy \$s = <<EOT;\nx\nEOT", "my \$fh = IO::File->new(\$f, '<');",
        # Round 2: IO::File with a fallback, a comma inside a literal, the use line.
        "my \$fh = IO::File->new(\$f, '<') || die;", 'my $fh = IO::File->new("a, b", "<");',
        'use IO::File;', "\$fh->open(\$f, '<');", "LOOP: for (\@a) {\n    \$x++;\n}\n-s \$f;",
        "do { \$i++ } while (\$i < 3);\nmy \$h = \$t / 2;",
    );
    for my $s (@pass) {
        my @v = seed("$s\n");
        is((grep { $_->{field} =~ /\A(?:no_shell_spawn|unparsed)\z/ } @v), 0, "passes: $s")
            or diag explain \@v;
    }
    my $root = fresh_root();
    write_fixture($root, '.cwf/templates/install/githooks/hook-stub', "#!/bin/sh\nexec \"\$0.d\" \"\$@\"\n");
    is((grep { $_->{field} eq 'no_shell_spawn' } validate($root)), 0, 'a shell hook stub is not Perl');
    my @tree = grep { $_->{field} =~ /\A(?:no_shell_spawn|unparsed)\z/ } validate_tree("$FindBin::Bin/..");
    is(scalar @tree, 0, 'the live tree, PerlConventions.pm included: none') or diag explain \@tree;
    done_testing();
};

# Task 303.1.4: a CwF runner execs its program with no shell, so only a shell or
# wrapper named as the program can parse a value, and a shell only through its
# script text.
subtest 'a shell named as a CwF runner\'s program runs only a literal script' => sub {
    my @fail = (
        "run_cmd({}, 'sh', '-c', \"echo \$x\");", "run_cmd_bytes({}, '/bin/sh', '-c', \$s);",
        "CWFTest::Fixtures::run_cmd({ chdir => \$d }, 'bash', '-c', 'x' . \$y);",
        "CWF::IO::capture_cmd({}, 'sh', '-c', \$s);", "CWF::IO::run_quiet('sh', '-c', \"id \$x\");",
        "run_cmd({}, 'sh', \$file);", "run_quiet('env', 'A=1', \$prog);",
        "capture_cmd(undef, 'timeout', '5', 'sh', '-c', 'id');",
        "run_cmd({}, qw(sh -c), \$s);", "run_cmd({}, q{sh}, '-c', \$s);",
        "run_cmd({}, \"\$bin/sh\", '-c', \$s);",
        "run_cmd({}, \$c ? 'sh' : 'git', '-c', \$s);", "run_cmd({}, \$bin . '/sh', '-c', \$s);",
        "run_quiet(\$x // 'sh', '-c', \$s);", "my \$o = \\&CWFTest::Fixtures::run_cmd({}, 'sh', '-c', \$s);",
        "my \$r = \\&CWFTest::Fixtures::run_cmd; run_cmd({}, 'sh', '-c', \$s);",
        "my \$o = \\&run_cmd({}, 'sh', '-c', \$s);", "&run_cmd({}, 'sh', '-c', \$s);",
        "my \$r = 2 * run_quiet 'sh', '-c', \$s;", "run_cmd({}, \$o{'script'}, \$x);",
        "my \$r = 2*CWF::IO::run_quiet('sh', '-c', \$s);", "&system(\"id \$x\");",
        "run_cmd({}, 'script', '-qec', \"\$p --write\", '/dev/null');",
        "run_cmd({}, 'script', '-c', 'true', \$f);",
        # open2/open3 with a literal program and more arguments take the same rule.
        "IPC::Open3::open3(\$w, \$r, undef, 'sh', '-c', \$s);",
        "open3(\$w, \$r, undef, 'script', '-qec', \"\$p --write\", '/dev/null');",
        "open3(\$w, \$r, undef, 'sh -c id');",
    );
    for my $s (@fail) {
        is_deeply([lines_of('no_shell_spawn', seed("$s\n"))], [5], "fires once: $s");
    }
    my @pass = (
        "run_cmd({}, 'sh', '-c', 'echo \$0', \$x);", "run_cmd({}, 'bash', '-c', \"echo hi\");",
        "run_cmd({}, \$HELPER, \@args);", "run_cmd({ chdir => \$d }, 'git', 'status');",
        "CWF::IO::capture_cmd({}, 'git', \@a);", "run_quiet('git', '--version');",
        "run_cmd(\\\%o, \@cmd);", "sub run_cmd { return }", "run_cmd({}, \$^X, '-e', \$code);",
        "run_cmd({}, \"\$repo/.cwf/scripts/helper\", \$x);",
        "my \$r = \\&CWFTest::Fixtures::run_cmd;", "run_cmd({}, \@{ \$a{cmd} });",
        "local *CWF::IO::run_quiet = sub { 0 };",
        "run_cmd({}, \$o{script}, \$x);",
        "my \$r = Other::run_cmd({}, 'sh', '-c', \$s);",
        "my \$r = \\&run_cmd;", "run_cmd({}, \$a[0], \$x);", "run_cmd({}, \$x->{k}, \$y);",
        "local *CORE::GLOBAL::system = sub { 0 };", "foreach my \$system (\@c) { }",
        "run_cmd({}, 'script', '-c', '\"\$P\" --write', '-qe', '/dev/null');",
        "IPC::Open3::open3(my \$to, my \$from, undef, 'script', '-c', '\"\$P\" --write', '-qe', '/dev/null');",
        "open3(\$w, \$r, undef, 'sh', '-c', 'echo \$0', \$x);",
    );
    for my $s (@pass) {
        is((grep { $_->{field} =~ /\A(?:no_shell_spawn|unparsed)\z/ } seed("$s\n")), 0, "passes: $s");
    }
    done_testing();
};

subtest 'TC-4 (AC4): each raw I/O form is one io_boundary, on its line' => sub {
    my @fail = (
        "open(my \$fh, '<', \$f);", "open my \$fh, '<', \$f;", 'sysopen(my $fh, $f, 0);',
        'sysread($fh, $b, 10);', 'syswrite($fh, $b);', 'binmode($fh);', "binmode STDOUT, ':utf8';",
        "my \$t = Encode::decode('UTF-8', \$b);", 'utf8::encode($s);', 'utf8::decode($s);',
        'utf8::upgrade($s);', 'utf8::downgrade($s);', 'my $j = decode_json($t);',
        'my $t = encode_json($h);', 'my $h = JSON::PP->new->utf8->decode($t);',
        "my \$fh = IO::File->new(\$f, '<');", 'use IPC::Open3;', 'use IPC::Cmd;', 'use IO::Pipe;',
        'my $t = File::Temp->new;', 'my ($fh, $n) = tempfile();', 'pipe(my $r, my $w);',
        'my ($b) = read_bytes($p, follow => 1);', "&open(my \$fh, '<', \$f);",
        "my \$r = \\&CORE::open(my \$fh, '<', \$f);",
    );
    for my $s (@fail) {
        is_deeply([lines_of('io_boundary', seed("$s\n"))], [5], "fires once: $s");
    }
    my @after_pod = lines_of('io_boundary', seed("\n=head1 X\n\nopen\n\n=cut\n\nopen(my \$fh, '<', \$f);\n"));
    is_deeply(\@after_pod, [12], 'a seed after a POD block reports its own line');
    my $trap = "{ no warnings 'once'; \$CWF::TaskPath::TRAP_BROKEN_TREE = 1 }\n";
    for my $rel ('.cwf/templates/install/githooks/post-checkout.d/30-x', '.cwf/scripts/hooks/x') {
        is_deeply([lines_of('io_boundary', seed("${trap}open(my \$fh, '<', \$f);\n", $rel))], [6],
                  "a hook seed is reported exactly once: $rel");
    }
    done_testing();
};

subtest 'TC-5 (AC4): names that are not raw I/O pass' => sub {
    my @pass = (
        'utf8::is_utf8($s);', 'my $d = tempdir();', 'my $d = File::Temp->newdir;', '$j->utf8(0);',
        'my $t = read_text($p);', 'write_bytes($p, $b);', 'my $h = JSON::PP->new->decode($t);',
        'my $t = JSON::PP->new->canonical->encode($h);', "my \$w = 'open';",
        'die "cannot open $f";', 'my @open = ();', 'my %h = (open => 1);', 'my $v = $h{open};',
        'my $r = \&CORE::open;', 'local *CORE::GLOBAL::open = sub { 0 };',
        'for my $pipe (@p) { }', 'foreach my $open (@x) { }',
    );
    for my $s (@pass) {
        is((grep { $_->{field} eq 'io_boundary' } seed("$s\n")), 0, "passes: $s");
    }
    done_testing();
};

subtest 'TC-6 (AC4, NFR4): exemptions are per call, counted' => sub {
    local %FIXTURE_IO = (
        '.cwf/scripts/seed' => [
            { sub => 'a', call => qr/\Aopen\(my \$fh, '<', 'f1'\)\z/ },
            { sub => 'b', call => qr/\Abinmode\(\$x\)\z/, count => 2 },
            { sub => 'c', call => qr/\Asysread/ },
            { call => qr/\Anothing\z/ },
        ],
        '.cwf/scripts/absent' => [ { call => qr/x/ } ],
    );
    my @v = seed(<<'PERL');
sub a { open(my $fh, '<', 'f1'); open(my $fh2, '<', 'f2'); }
sub b { binmode($x); binmode($x); }
sub c { sysread($a, $b, 1); sysread($a, $b, 1); }
PERL
    my @io = grep { $_->{field} eq 'io_boundary' } @v;
    is(scalar @io, 1, 'only the variant of the exempt call is reported');
    like($io[0]{actual}, qr/'f2'/, 'and it is the variant');
    is((grep { $_->{field} eq 'exemption_ambiguous' } @v), 1, 'an entry over its count is ambiguous');
    is_deeply([sort map { $_->{file} } grep { $_->{field} eq 'exemption_unused' } @v],
              ['.cwf/scripts/absent', '.cwf/scripts/seed'],
              'an entry matching nothing, and one for a file not walked, are unused');
};

subtest 'TC-7 (AC7): what cannot be read is a violation, in every root' => sub {
    plan skip_all => 'modes do not bind root' if $> == 0;
    my $ok = "package CWF::X;\nuse strict;\nuse warnings;\nuse utf8;\n1;\n";
    my $unreadable = sub {
        my ($root) = @_;
        local $SIG{__WARN__} = sub {};
        return [sort map { $_->{file} } grep { $_->{field} eq 'unreadable' } validate($root)];
    };

    my $r1 = fresh_root();
    my $f = write_fixture($r1, '.cwf/lib/CWF/X.pm', $ok);
    my $g1 = mode_guard($f);
    chmod 0000, $f or die $!;
    is_deeply($unreadable->($r1), ['.cwf/lib/CWF/X.pm'], 'a mode-0000 module');

    my $r2 = fresh_root();
    write_fixture($r2, '.cwf/lib/CWF/D/Y.pm', $ok);
    my $g2 = mode_guard("$r2/.cwf/lib/CWF/D");
    chmod 0000, "$r2/.cwf/lib/CWF/D" or die $!;
    is_deeply($unreadable->($r2), ['.cwf/lib/CWF/D'], 'a mode-0000 directory, once');

    my $r3 = fresh_root();
    my $real = fresh_root();
    write_fixture($real, 'Z.pm', $ok);
    make_path("$r3/.cwf/lib/CWF");
    symlink("$real/Z.pm", "$r3/.cwf/lib/CWF/Z.pm") or die "symlink: $!";
    is_deeply($unreadable->($r3), ['.cwf/lib/CWF/Z.pm'], 'a symlinked file');

    my $r4 = fresh_root();
    make_path("$r4/.cwf");
    symlink("$real", "$r4/.cwf/lib") or die "symlink: $!";
    is_deeply($unreadable->($r4), ['.cwf/lib'], 'a symlinked root');
};

subtest 'TC-8: what the scanner cannot read is unparsed, never a pass' => sub {
    my %bad = (
        'an unterminated string at EOF' => "my \$s = 'abc\n",
        'unbalanced brackets at EOF'    => "foo(\n",
        'an indented heredoc'           => "my \$s = <<~EOT;\n  x\n  EOT\n",
        'a format'                      => "format STDOUT =\n.\n",
        'a code block in a pattern'     => "m/(?{ system \$x })/;\n",
        'a call reaching EOF'           => "open my \$fh, '<', \$f",
        'a << after a term, WORD line'  => "my \$y = \$x <<EOT;\nEOT\n",
        'a <<~ after a filehandle'      => "print \$fh <<~EOT;\n  don't\n  EOT\n",
        'a comment before a delimiter'  => "my \$o = qx # c\n(id);\n",
    );
    for my $label (sort keys %bad) {
        my @u = grep { $_->{field} eq 'unparsed' } seed($bad{$label});
        is(scalar @u, 1, "unparsed: $label");
        like($u[0]{actual} // '', qr/\Aline \d+: /, "names the line: $label");
    }
    done_testing();
};

subtest 'TC-8: an unparsed file does not report its exemptions as unused' => sub {
    local %FIXTURE_IO = ('.cwf/scripts/seed' => [ { call => qr/\Aopen/ } ]);
    my @v = seed("open(my \$fh, '<', \$f);\nmy \$s = 'abc\n");
    is((grep { $_->{field} eq 'unparsed' } @v), 1, 'the file is unparsed');
    is((grep { $_->{field} =~ /\Aexemption_/ } @v), 0, 'and its exemption is not called stale');
};

subtest 'TC-9: an exempt call inside a condition covers only the condition' => sub {
    local %FIXTURE_IO = (
        '.cwf/scripts/seed' => [ { call => qr/\Aopen my \$s, '>', \\\$r\z/ } ],
    );
    my @v = seed("if (open my \$s, '>', \\\$r) {\n    open(my \$t, '<', \$f);\n}\n");
    is_deeply([lines_of('io_boundary', @v)], [6], 'the raw open in the block is reported');
    is((grep { $_->{field} =~ /\Aexemption_/ } @v), 0, 'and the entry matched exactly once');
};

subtest 'every Perl script calls init_script; a module need not' => sub {
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/without', $HEAD . "print 1;\n");
    write_fixture($root, '.cwf/scripts/with', $HEAD . "use CWF::IO qw(init_script);\ninit_script();\n");
    write_fixture($root, '.cwf/scripts/qualified', $HEAD . "CWF::IO::init_script();\n");
    write_fixture($root, '.cwf/scripts/in-comment', $HEAD . "# init_script();\n");
    write_fixture($root, '.cwf/templates/install/githooks/post-checkout.d/20-x', $HEAD . "exit 0;\n");
    write_fixture($root, '.cwf/lib/CWF/M.pm', "package CWF::M;\nuse strict;\nuse warnings;\nuse utf8;\n1;\n");
    my @v = sort map { $_->{file} } grep { $_->{field} eq 'init_script' } validate($root);
    is_deeply(\@v, [ '.cwf/scripts/in-comment', '.cwf/scripts/without',
                     '.cwf/templates/install/githooks/post-checkout.d/20-x' ],
              'a script without the call, or with it only in a comment, in any walked root');
    is((grep { $_->{field} eq 'init_script' } validate_tree("$FindBin::Bin/..")), 0,
       'the live tree: none');
};

subtest 'an exemption for a walked file that is not checked is still reported' => sub {
    local %FIXTURE_IO = ('.cwf/scripts/notes.txt' => [ { call => qr/x/ } ]);
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/notes.txt', "not perl\n");
    is_deeply([map { $_->{file} } grep { $_->{field} eq 'exemption_unused' } validate($root)],
              ['.cwf/scripts/notes.txt'], 'counted after the walk, not per checked file');
};

subtest 'TC-10 (AC6): row 7 is gone; its case is a shell spawn' => sub {
    my @v = seed("my \$o = `git log \$x`;\n");
    is_deeply([lines_of('no_shell_spawn', @v)], [5], 'an interpolated git capture is no_shell_spawn');
    my ($pm) = CWF::IO::read_bytes("$FindBin::Bin/../.cwf/lib/CWF/Validate/PerlConventions.pm");
    unlike($pm, qr/git_capture_interpolation/, 'the row and its field name are gone');
};

# Task 303.1.4 (owner decision 3): a module is checked by its `package` line,
# whatever its namespace, so a module outside CWF:: under a walked root is no
# longer skipped.
subtest 'a non-CWF package module is checked' => sub {
    my $root = fresh_root();
    my $mod = "package Foo::Bar;\nuse strict;\nuse warnings;\nuse utf8;\n";
    write_fixture($root, '.cwf/lib/Foo/Bar.pm', $mod . "sub f { open(my \$fh, '<', \$_[0]) }\n1;\n");
    is_deeply([lines_of('io_boundary', validate($root))], [5], 'a raw open reports io_boundary');
    write_fixture($root, '.cwf/lib/Foo/Bar.pm',
        $mod . "use CWF::IO qw(read_text);\nsub f { my (\$t) = read_text(\$_[0]); \$t }\n1;\n");
    is_deeply([validate($root)], [], 'the same module through read_text passes');
};

# The suite's own t/ is not under a product root: an install-shaped tree that
# carries one validates clean (AC2).
subtest 'an installed tree with its own t/ reports nothing on t/' => sub {
    my $repo = CWFTest::Fixtures::validate_repo();
    plan skip_all => 'git unavailable' unless $repo;
    CWFTest::Fixtures::write_file("$repo/t/x.t",
        "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nopen(my \$fh, '<', 'f');\n");
    my @t = grep { $_->{file} =~ m{\At/} } validate_tree($repo);
    is_deeply(\@t, [], 'no violation on any t/ path') or diag explain \@t;
};

subtest 'every field the checker reported is one it is known to emit' => sub {
    $emitted{ $_->{field} }++ for validate_tree("$FindBin::Bin/..");
    my @unknown = grep { !$KNOWN_FIELD{$_} } sort keys %emitted;
    is_deeply(\@unknown, [], 'no unknown field');
    my @live = grep { $_->{field} =~ /\A(?:no_shell_spawn|io_boundary|unreadable|unparsed|exemption_\w+)\z/ }
               validate_tree("$FindBin::Bin/..");
    is(scalar @live, 0, 'the live tree passes the 303.1.3 rules') or diag explain \@live;
};

done_testing();
