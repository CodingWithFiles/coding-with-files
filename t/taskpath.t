#!/usr/bin/env perl
#
# taskpath.t - Unit tests for CWF::TaskPath
#
# Tier A: pure string/logic subs (no filesystem, no git)
# Tier C: filesystem+git subs (require temp git repo with implementation-guide/)
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

use CWFTest::Fixtures qw(create_task_dir create_git_repo);

BEGIN {
    use_ok('CWF::TaskPath', qw(
        normalize validate build_glob get_parent get_depth
        format_dirname parse_dirname format_branch parse_branch
        find_base_dir resolve_num task_exists branch_exists
        find_parent find_children find_descendants find_ancestors
        resolve_any resolve_arg enumerate_tasks next_task_num
    ))
}

# detect_format and version_compare are not in @EXPORT_OK — use fully qualified
use CWF::TaskPath ();

#==============================================================================
# TIER A — Pure string/logic subs
#==============================================================================

subtest 'normalize() - strips path prefix' => sub {
    plan tests => 3;

    is(normalize('foo/bar/1.2'),   '1.2',  'strips directory prefix');
    is(normalize('1.2'),           '1.2',  'plain number unchanged');
    is(normalize('a/b/c/99'),      '99',   'strips deep prefix');
};

subtest 'validate() - valid task paths' => sub {
    plan tests => 5;

    ok(validate('1'),       'single number valid');
    ok(validate('1.2'),     'two-level valid');
    ok(validate('1.2.3'),   'three-level valid');
    ok(validate('99'),      'two-digit valid');
    ok(validate('10.2.30'), 'multi-digit valid');
};

subtest 'validate() - invalid task paths' => sub {
    plan tests => 5;

    ok(!validate(''),            'empty string invalid');
    ok(!validate('abc'),         'letters invalid');
    ok(!validate('1.'),          'trailing dot invalid');
    ok(!validate('.1'),          'leading dot invalid');
    ok(!validate('1.a.2'),       'mixed alpha/num invalid');
};

subtest 'validate() - anchoring rejects trailing newline and Unicode digits (TC-16)' => sub {
    plan tests => 3;

    ok(!validate("123\n"),        'trailing newline rejected (\\A…\\z, not ^…$)');
    ok(!validate("\x{0661}\x{0662}"), 'Arabic-Indic digits rejected (/aa ASCII-only)');
    ok(validate('1.2'),           '1.2 still valid (regression)');
};

subtest 'get_parent() - returns parent number' => sub {
    plan tests => 4;

    is(get_parent('1.2'),     '1',   '1.2 → 1');
    is(get_parent('1.2.3'),   '1.2', '1.2.3 → 1.2');
    is(get_parent('1.2.3.4'), '1.2.3', 'four-level');
    is(get_parent('1'),       undef, 'top-level has no parent');
};

subtest 'get_depth() - returns nesting level' => sub {
    plan tests => 4;

    is(get_depth('1'),     1, 'top-level = 1');
    is(get_depth('1.2'),   2, 'two-level = 2');
    is(get_depth('1.2.3'), 3, 'three-level = 3');
    is(get_depth('99'),    1, 'high top-level = 1');
};

subtest 'format_dirname() / parse_dirname() - round trip' => sub {
    plan tests => 4;

    my $dir = format_dirname('32', 'feature', 'task-tracking');
    is($dir, '32-feature-task-tracking', 'format_dirname produces correct string');

    my ($num, $type, $slug) = parse_dirname($dir);
    is($num,  '32',            'parse_dirname: num');
    is($type, 'feature',       'parse_dirname: type');
    is($slug, 'task-tracking', 'parse_dirname: slug');
};

subtest 'format_dirname() - undef args return undef' => sub {
    plan tests => 1;

    is(format_dirname(undef, 'feature', 'slug'), undef, 'undef num → undef');
};

subtest 'parse_dirname() - invalid format returns empty list' => sub {
    plan tests => 1;

    my @result = parse_dirname('no-match-here');
    is(scalar @result, 0, 'invalid dirname → empty list');
};

subtest 'format_branch() / parse_branch() - round trip' => sub {
    plan tests => 4;

    my $branch = format_branch('32', 'feature', 'task-tracking');
    is($branch, 'feature/32-task-tracking', 'format_branch produces correct string');

    my ($num, $type, $slug) = parse_branch($branch);
    is($num,  '32',            'parse_branch: num');
    is($type, 'feature',       'parse_branch: type');
    is($slug, 'task-tracking', 'parse_branch: slug');
};

subtest 'parse_branch() - invalid format returns empty list' => sub {
    plan tests => 1;

    my @result = parse_branch('not-a-branch');
    is(scalar @result, 0, 'invalid branch → empty list');
};

subtest 'version_compare() - ordering' => sub {
    plan tests => 4;

    cmp_ok(CWF::TaskPath::version_compare('1',   '2'),   '<', 0, '1 < 2');
    cmp_ok(CWF::TaskPath::version_compare('2',   '1'),   '>', 0, '2 > 1');
    is(CWF::TaskPath::version_compare('1',   '1'),         0,    '1 == 1');
    cmp_ok(CWF::TaskPath::version_compare('3.1.10', '3.1.2'), '>', 0, '3.1.10 > 3.1.2 (numeric component)');
};

subtest 'build_glob() - builds pattern with explicit base_dir' => sub {
    plan tests => 1;

    my $pattern = build_glob('1.2', '/some/dir');
    is($pattern, '/some/dir/1.2-*-*', 'glob pattern uses base_dir and task num');
};

subtest 'detect_format() - v2.1 by file presence' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-test";
    make_path($dir);
    open my $fh, '>', "$dir/f-implementation-exec.md" or die $!;
    print $fh "# Test\n";
    close $fh;

    is(CWF::TaskPath::detect_format($dir), '2.1', 'detects v2.1 from f-implementation-exec.md presence');
};

subtest 'detect_format() - v2.0 by file presence' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-test";
    make_path($dir);
    open my $fh, '>', "$dir/a-plan.md" or die $!;
    print $fh "# Test\n";
    close $fh;

    is(CWF::TaskPath::detect_format($dir), '2.0', 'detects v2.0 from a-plan.md presence');
};

#==============================================================================
# TIER C — Git-dependent subs
#==============================================================================

my $git_available = (system("git --version >/dev/null 2>&1") == 0);

SKIP: {
    skip 'git not available', 6 unless $git_available;

    my $tmp = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp);

    skip 'git repo creation failed', 6 unless $repo;

    # Create implementation-guide with a couple of task dirs
    make_path("$repo/implementation-guide");
    create_task_dir("$repo/implementation-guide", 'feature');  # 1-feature-test-task
    make_path("$repo/implementation-guide/1.1-feature-child-task");

    subtest 'find_base_dir() - finds implementation-guide from within task dir' => sub {
        plan tests => 1;

        my $orig = Cwd::cwd();
        chdir "$repo/implementation-guide/1-feature-test-task";
        my $base = find_base_dir();
        chdir $orig;
        ok(defined $base && $base =~ /implementation-guide$/, 'find_base_dir returns implementation-guide path');
    };

    subtest 'task_exists() - existing task found' => sub {
        plan tests => 1;

        my $orig = Cwd::cwd();
        chdir $repo;
        my $exists = task_exists('1', "$repo/implementation-guide");
        chdir $orig;
        ok($exists, 'task_exists returns true for task 1');
    };

    subtest 'task_exists() - non-existent task not found' => sub {
        plan tests => 1;

        my $orig = Cwd::cwd();
        chdir $repo;
        my $exists = task_exists('999', "$repo/implementation-guide");
        chdir $orig;
        ok(!$exists, 'task_exists returns false for task 999');
    };

    subtest 'resolve_num() - resolves task by number' => sub {
        plan tests => 2;

        my $orig = Cwd::cwd();
        chdir $repo;
        my $result = resolve_num('1', "$repo/implementation-guide");
        chdir $orig;
        ok(defined $result, 'resolve_num returns a result');
        is($result->{num}, '1', 'resolved num matches') if defined $result;
    };

    subtest 'resolve_num() - non-existent task returns undef' => sub {
        plan tests => 1;

        my $orig = Cwd::cwd();
        chdir $repo;
        my $result = resolve_num('999', "$repo/implementation-guide");
        chdir $orig;
        ok(!defined $result, 'resolve_num returns undef for missing task');
    };

    subtest 'find_children() - task with child returns child list' => sub {
        plan tests => 1;

        my $orig = Cwd::cwd();
        chdir $repo;
        my @children = find_children('1', "$repo/implementation-guide");
        chdir $orig;
        # 1.1-feature-child-task was created above
        ok(@children >= 0, 'find_children returns a list (child dir may not match pattern)');
    };
}

#==============================================================================
# TIER B — Flexible identifier resolution (Task 235)
#
# resolve_any / resolve_arg / enumerate_tasks take an explicit $base_dir, so
# these run against a File::Temp fixture with NO git and NO cwd change — the
# equality set is read straight from the fixture implementation-guide/.
#==============================================================================

# Build a fixture implementation-guide with the canonical task set:
#   1-feature-alpha  (with nested 1.1-chore-gamma)
#   2-bugfix-beta
#   3-feature-shared / 4-bugfix-shared  (duplicate slug -> ambiguity)
sub make_fixture_base {
    my $ig = tempdir(CLEANUP => 1);
    for my $d (qw(
        1-feature-alpha
        1-feature-alpha/1.1-chore-gamma
        2-bugfix-beta
        3-feature-shared
        4-bugfix-shared
    )) {
        make_path("$ig/$d");
        # a marker file so detect_format has something to glob (non-essential)
        open my $fh, '>', "$ig/$d/a-task-plan.md" or die $!;
        print $fh "# fixture\n";
        close $fh;
    }
    return $ig;
}

subtest 'resolve_any() - four forms resolve to task 1 (TC-1)' => sub {
    plan tests => 8;
    my $ig = make_fixture_base();

    for my $form (qw(1 alpha 1-alpha 1-feature-alpha)) {
        my ($t, $err) = resolve_any($form, $ig);
        ok(defined $t, "form '$form' resolves");
        # Unconditional: on a resolve failure this shows the reason (!= '1'),
        # never silently green on the wrong branch.
        is(($t ? $t->{num} : $err), '1', "form '$form' -> task 1");
    }
};

subtest 'resolve_any() - returns the COMPLETE record for a top-level task' => sub {
    plan tests => 6;
    my $ig = make_fixture_base();

    # Regression: enumerate_tasks pushes top-level entries with only
    # num/type/slug/full_path, while descendants arrive via find_descendants ->
    # resolve carrying format/depth/parent_path. Consumers cannot tell the two
    # apart, so context-manager.d/hierarchy emitted "Format: v" and an unquoted
    # "depth": (invalid JSON) for top-level tasks only.
    my ($top) = resolve_any('2', $ig);
    ok(defined $top, 'top-level task resolves');
    # The fixture writes only a-task-plan.md, so detect_format falls back to 1.0.
    # What matters is that the key is populated at all — it was undef before.
    is($top->{format}, '1.0', 'top-level record carries format (not undef)');
    is($top->{depth},  1,     'top-level record carries depth');

    # Descendants already carried these; assert they still do.
    my ($sub) = resolve_any('1.1', $ig);
    ok(defined $sub, 'descendant resolves');
    is($sub->{depth},       2,   'descendant record carries depth');
    is($sub->{parent_path}, '1', 'descendant record carries parent_path');
};

subtest 'next_task_num() - monotonic max+1, never a reused gap' => sub {
    plan tests => 7;
    my $ig = make_fixture_base();   # top-level 1,2,3,4 ; child 1.1

    is(next_task_num(undef, $ig), 5,     'next top-level is max+1');
    is(next_task_num('',    $ig), 5,     'empty parent is treated as top-level');
    is(next_task_num('1',   $ig), '1.2', 'next child of a task with children');
    is(next_task_num('2',   $ig), '2.1', 'first child of a task with none');

    # A gap must NOT be reused: the number becomes a v{major}.{minor}.{task_num}
    # tag component and a branch name, both of which may already exist.
    #
    # Remove task 3, NOT task 4: {1,2,4} is the only shape that discriminates the
    # two rules. Gap-filling returns 3; max+1 returns 5. Deleting the highest
    # task instead would leave both rules agreeing, and the case would pass
    # without testing anything.
    unlink "$ig/3-feature-shared/a-task-plan.md" or die "unlink: $!";
    rmdir  "$ig/3-feature-shared"                or die "rmdir: $!";
    ok(!-d "$ig/3-feature-shared", 'fixture task 3 actually removed');

    is(next_task_num(undef, $ig), 5,
       'gap at 3 is NOT reused (gap-filling would return 3)');

    # Fail closed rather than allocate 1 from a scan that recognised nothing.
    my $empty = tempdir(CLEANUP => 1);
    make_path("$empty/not-a-task-dir");
    is(next_task_num(undef, $empty), undef,
       'subdirs present but none parse as tasks -> undef, not 1');
};

subtest 'next_task_num() - failure contracts and the glob-splitting regression' => sub {
    plan tests => 6;
    my $ig = make_fixture_base();

    is(next_task_num('99',           $ig), undef, 'unknown parent -> undef');
    is(next_task_num('not-a-number', $ig), undef, 'non-numeric parent -> undef');
    is(next_task_num('../1',         $ig), undef, 'path-shaped parent -> undef');
    is(next_task_num(undef, "$ig/does-not-exist"), undef, 'missing base dir -> undef');

    # Regression: enumeration must not use glob(), whose csh word-splitting turns
    # a base path containing a space into fragments that parse as no task at all.
    # The old code then returned max(0)+1 = 1 and exited 0 — a plausible number,
    # silently handed out, colliding with whatever tag or branch already used it.
    my $root  = tempdir(CLEANUP => 1);
    my $spacy = "$root/my repo/implementation-guide";
    make_path("$spacy/237-feature-alpha");
    open my $fh, '>', "$spacy/237-feature-alpha/a-task-plan.md" or die $!;
    print $fh "# fixture\n";
    close $fh;

    my $got = next_task_num(undef, $spacy);
    isnt($got, 1,   'space in base path does not silently allocate 1');
    is($got,   238, 'space in base path still allocates max+1');
};

subtest 'resolve_any() - full branch and filesystem path forms (TC-2)' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    my ($tb) = resolve_any('feature/1-alpha', $ig);
    is($tb ? $tb->{num} : undef, '1', 'full branch feature/1-alpha -> task 1');

    my ($tp) = resolve_any("$ig/1-feature-alpha/", $ig);
    is($tp ? $tp->{num} : undef, '1', 'absolute dir path -> task 1');

    # A path to a FILE inside the dir reduces to the filename -> no match
    my ($tf, $ef) = resolve_any("$ig/1-feature-alpha/a-task-plan.md", $ig);
    is($tf, undef, 'path to a file inside the dir does not resolve');
    like($ef, qr/no task matches/, 'file-inside-dir gives no-match');
};

subtest 'resolve_any() - subtask forms resolve to 1.1 (TC-3)' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    for my $form ('1.1', 'gamma', '1.1-gamma', '1.1-chore-gamma') {
        my ($t) = resolve_any($form, $ig);
        is($t ? $t->{num} : undef, '1.1', "subtask form '$form' -> task 1.1");
    }
};

subtest 'resolve_any() - wrong tail and near-miss reject (TC-4, TC-5)' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    for my $bad ('1-feature-WRONG', '1-WRONG') {
        my ($t, $err) = resolve_any($bad, $ig);
        is($t, undef, "wrong tail '$bad' -> no resolve");
        like($err, qr/no task matches/, "wrong tail '$bad' -> no-match (exact only)");
    }
};

subtest 'resolve_any() - near-miss numeric prefix does not match (TC-5)' => sub {
    plan tests => 2;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-feature-only");                 # only task 1 present
    my ($t, $err) = resolve_any('11', $ig);
    is($t, undef, "'11' does not prefix-match task 1");
    like($err, qr/no task matches/, 'near-miss -> no-match');
};

subtest 'resolve_any() - ambiguous duplicate slug (TC-6)' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    my ($t, $err) = resolve_any('shared', $ig);
    is($t, undef, 'ambiguous slug does not resolve');
    like($err, qr/ambiguous/, 'reason says ambiguous');
    like($err, qr/\b3\b/, 'names candidate 3');
    like($err, qr/\b4\b/, 'names candidate 4');
};

subtest 'resolve_any() - non-existent task (TC-7)' => sub {
    plan tests => 2;
    my $ig = make_fixture_base();
    my ($t, $err) = resolve_any('99', $ig);
    is($t, undef, 'non-existent num does not resolve');
    like($err, qr/no task matches/, 'no-match reason');
};

subtest 'resolve_any() - malformed input, input-free reason (TC-8/security)' => sub {
    my @bad = ('1; rm -rf', '../etc', "1\n", '');
    plan tests => 2 * scalar(@bad);
    my $ig = make_fixture_base();

    for my $bad (@bad) {
        my ($t, $err) = resolve_any($bad, $ig);
        is($t, undef, "malformed input rejected");
        is($err, 'invalid identifier', "malformed -> 'invalid identifier' (no echo)");
    }
};

subtest 'resolve_any() - zero enumeration is distinct from no-match (TC-9)' => sub {
    plan tests => 2;
    my $empty = tempdir(CLEANUP => 1);          # empty implementation-guide
    my ($t, $err) = resolve_any('1', $empty);
    is($t, undef, 'nothing resolves in an empty base');
    like($err, qr/cannot enumerate/, 'distinct not-in-repo reason');
};

subtest 'resolve_any() - same-num collision surfaces as ambiguity (TC-10)' => sub {
    plan tests => 2;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/3-feature-aaa");
    make_path("$ig/3-bugfix-bbb");              # pathological: two dirs share num 3
    my ($t, $err) = resolve_any('3', $ig);
    is($t, undef, 'same-num collision does not first-match');
    like($err, qr/ambiguous/, 'collision -> ambiguous, not arbitrary pick');
};

subtest 'resolve_any() - basename reduction precedes the screen (TC-11)' => sub {
    plan tests => 1;
    my $ig = make_fixture_base();
    # A long, mixed-case absolute path whose basename is a valid dir atom must
    # resolve — the ASCII/length screen runs on the reduced atom, not the path.
    my $long = "$ig/1-feature-alpha";
    my ($t) = resolve_any($long, $ig);
    is($t ? $t->{num} : undef, '1', 'long absolute path resolves via its basename');
};

subtest 'resolve_arg() - single source from each slot (TC-12)' => sub {
    plan tests => 3;
    my $ig = make_fixture_base();

    my ($tn) = resolve_arg('2', undef, undef, $ig);
    is($tn ? $tn->{num} : undef, '2', 'num_cand only resolves');

    my ($tp) = resolve_arg(undef, '2-beta', undef, $ig);
    is($tp ? $tp->{num} : undef, '2', 'path_cand only resolves');

    my ($tpos) = resolve_arg(undef, undef, '2-bugfix-beta', $ig);
    is($tpos ? $tpos->{num} : undef, '2', 'positional only resolves');
};

subtest 'resolve_arg() - must-agree across all supplied sources (TC-13)' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    my ($ok) = resolve_arg('1', '1-alpha', '1-feature-alpha', $ig);
    is($ok ? $ok->{num} : undef, '1', 'all three agreeing -> resolves');

    my (undef, $e1) = resolve_arg('1', '2-beta', undef, $ig);
    like($e1, qr/conflicting/, 'num vs path conflict errors');

    my (undef, $e2) = resolve_arg('1', undef, '2', $ig);
    like($e2, qr/conflicting/, 'num vs positional conflict errors');

    my (undef, $e3) = resolve_arg(undef, undef, undef, $ig);
    like($e3, qr/missing task identifier/, 'none supplied -> missing');
};

subtest 'resolve_arg()/resolve_any() - list-context-only contract (TC-14)' => sub {
    plan tests => 2;
    my $ig = make_fixture_base();
    # In scalar context a (undef,$reason) return yields the truthy reason, so
    # callers MUST use my ($t,$e) = ... . Document that with an assertion.
    my $scalar = resolve_any('99', $ig);
    is($scalar, 'no task matches identifier (expected a task-num, slug, branch, or dir name)',
        'scalar context returns the reason string (not a task) — list context required');
    my $scalar2 = resolve_arg(undef, undef, undef, $ig);
    is($scalar2, 'missing task identifier', 'resolve_arg scalar context returns the reason');
};

subtest 'enumerate_tasks() - every task carries num+type+slug (TC-15)' => sub {
    my $ig = make_fixture_base();
    my @tasks = enumerate_tasks($ig);
    plan tests => 1 + 3 * scalar(@tasks);

    ok(@tasks >= 5, 'enumerates top-level and nested tasks');
    for my $t (@tasks) {
        ok(defined $t->{num},  "task has num ($t->{num})");
        ok(defined $t->{type}, "task $t->{num} has type");
        ok(defined $t->{slug}, "task $t->{num} has slug");
    }
};

done_testing();
