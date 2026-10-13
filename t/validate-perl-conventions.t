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
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(mode_guard);

BEGIN { use_ok('CWF::Validate::PerlConventions', qw(validate)) }

# Build a fixture file under $root at $rel with $content.
sub write_fixture {
    my ($root, $rel, $content) = @_;
    my $abs = "$root/$rel";
    my ($dir) = $abs =~ m{^(.*)/[^/]+$};
    make_path($dir) if $dir && !-d $dir;
    open my $fh, '>:encoding(UTF-8)', $abs or die "Cannot write $abs: $!";
    print $fh $content;
    close $fh;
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
    my @v = validate($root);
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
                validate("$FindBin::Bin/..");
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
    my @v = grep { $_->{field} eq 'glob_enumeration' } validate($repo);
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
    my @v = grep { $_->{field} eq 'task_tree_listing' } validate("$FindBin::Bin/..");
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
    my @v = grep { $_->{field} eq 'task_tree_second_listing' } validate("$FindBin::Bin/..");
    is(scalar @v, 0, 'the live tree: none') or diag(explain([map { $_->{file} } @v]));
};

#==============================================================================
# Row 7 (Task 272) — interpolating git capture
#==============================================================================

subtest 'TC-13: an interpolating backticked git capture fires' => sub {
    plan tests => 2;
    my $root = fresh_root();
    write_fixture($root, '.cwf/scripts/s13', <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my $branch = shift;
my $sha = `git rev-parse $branch 2>/dev/null`;
PERL
    my @v = grep { $_->{field} eq 'git_capture_interpolation' } validate($root);
    is(scalar @v, 1, 'exactly one violation');
    is($v[0]{file}, '.cwf/scripts/s13', 'named at the file that carries it');
};

subtest 'TC-13b: the three interpolating qx spellings fire' => sub {
    plan tests => 3;
    my %spelling = (
        brace  => 'my $out = qx{git tag -l $v};',
        paren  => 'my $out = qx(git tag -l $v);',
        square => 'my $out = qx[git tag -l $v];',
    );
    for my $name (sort keys %spelling) {
        my $root = fresh_root();
        write_fixture($root, '.cwf/scripts/s13b', <<"PERL");
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my \$v = shift;
$spelling{$name}
PERL
        my @v = grep { $_->{field} eq 'git_capture_interpolation' } validate($root);
        is(scalar @v, 1, "qx $name form fires");
    }
};

# The five shapes the rule must leave alone. Four are real code measured in the
# scan roots during design; the fifth is the form the rule exists to steer people
# towards, so firing on it would be worse than not firing at all.
subtest 'TC-13c: the five negatives do not fire' => sub {
    my %negative = (
        'escaped backtick in a string literal'
            => 'my $msg = "a lone \\` in prose";',
        'backticked prose with a sigil in a message string'
            => 'my $msg = "symbol `$sym` is declared for deletion";',
        'backticked prose with a sigil in a trailing comment'
            => 'my $n = 1;   # `$tok` is the symbol under scan',
        'non-interpolating qx'
            => "my \$out = qx'git tag -l v1.0';",
        'the argument-passing equivalent'
            => "my (\$out, \$code) = capture_git({}, 'tag', '-l', \$v);",
    );
    plan tests => scalar keys %negative;
    for my $label (sort keys %negative) {
        my $root = fresh_root();
        write_fixture($root, '.cwf/scripts/s13c', <<"PERL");
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my \$v = shift; my \$sym = shift; my \$tok = shift;
$negative{$label}
PERL
        my @v = grep { $_->{field} eq 'git_capture_interpolation' } validate($root);
        is(scalar @v, 0, "does not fire: $label");
    }
};

# The brace-delimited spelling of the same defect. It escaped the first cut of the
# row, which required a word character immediately after the sigil — so the tidier
# spelling of the banned construct was the one that got through.
subtest 'TC-13e: the ${name} spelling fires too' => sub {
    plan tests => 2;
    my %spelling = (
        'backtick'  => 'my $sha = `git rev-parse ${branch} 2>/dev/null`;',
        'qx brace'  => 'my $out = qx{git tag -l "${branch}"};',
    );
    for my $name (sort keys %spelling) {
        my $root = fresh_root();
        write_fixture($root, '.cwf/scripts/s13e', <<"PERL");
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my \$branch = shift;
$spelling{$name}
PERL
        my @v = grep { $_->{field} eq 'git_capture_interpolation' } validate($root);
        is(scalar @v, 1, "\${name} fires: $name");
    }
};

subtest 'TC-13d: the rule does not fire on its own definition' => sub {
    plan tests => 1;
    # PerlConventions.pm is inside its own scan roots and this row's exemption is
    # a flat 0, so its own regex literals and message strings must not match it.
    # They contain backticks, the token git and a sigil; what keeps them out is
    # that the character after the subcommand position is an escape rather than
    # a space. That is a fine distinction, so it is asserted rather than trusted.
    my $repo = "$FindBin::Bin/..";
    my @v = grep { $_->{field} eq 'git_capture_interpolation' } validate($repo);
    is(scalar @v, 0, 'the live tree has no git_capture_interpolation violation')
        or diag(explain([map { $_->{file} } @v]));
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
    my $root = fresh_root();
    my $rel  = '.cwf/scripts/command-helpers/security-review-changeset';
    write_fixture($root, $rel, <<'PERL');
#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
my ($anchor, $end) = @ARGV;
my $exclude = [];
my $body = capture_git('diff', '--no-color', '--no-renames', '--no-ext-diff',
                       '--no-textconv', $anchor, $end);
my $numstat = capture_git('diff', '--numstat', $anchor, '--', @$exclude);
my $names = capture_git('diff', '--no-color', '--no-renames', '--no-ext-diff',
                        '--no-textconv', '--name-only', $anchor, $end);
PERL
    my @v = grep { $_->{field} eq 'git_z' } validate($root);
    is(scalar @v, 2, 'the exempted body call is silent; numstat and the flag copy are not');
    like($v[0]{actual} . $v[1]{actual}, qr/numstat/, 'the numstat call, no longer exempt');
    like($v[0]{actual} . $v[1]{actual}, qr/name-only/,
         'and a call copying the body flags plus --name-only is not exempt');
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
    my @repo = grep { $_->{field} eq 'hook_trap' } validate("$FindBin::Bin/..");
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
        'live'       => $head . $trap . "exit 0;\n\n=head1 NOTES\n\nx\n",
    );
    write_fixture($root, ".cwf/scripts/hooks/$_", $hook{$_}) for keys %hook;
    my @v = sort map { $_->{file} } grep { $_->{field} eq 'hook_trap' } validate($root);
    is_deeply(\@v, [ map { ".cwf/scripts/hooks/$_" } qw(after-end after-end2 comment pod-closed pod-open) ],
              'POD (closed or open), a comment and text after __END__ do not count; live code does');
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
        my @v = sort map { $_->{file} } grep { $_->{field} eq 'hook_unreadable' } validate($root);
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
            @all = grep { $_->{field} eq 'hook_unreadable' } validate($r5);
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
    my @repo = grep { $_->{field} eq 'hook_unreadable' } validate("$FindBin::Bin/..");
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

done_testing();
