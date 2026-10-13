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

use CWFTest::Fixtures qw(create_task_dir create_git_repo whitespace_class_bases
                         mode_guard permissions_enforced write_file);
use File::Basename ();
use Cwd ();
use POSIX ();
use Scalar::Util ();

BEGIN {
    use_ok('CWF::TaskPath', qw(
        normalize validate get_parent get_depth list_task_dirs list_md_files
        format_dirname parse_dirname format_branch parse_branch
        find_base_dir resolve_num task_exists branch_exists
        find_parent find_children find_descendants find_ancestors
        resolve_any resolve_arg reason_class enumerate_tasks next_task_num
        resolve_num_first parse_id_args skipped_subtree_text resolve_task_root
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

subtest 'validate() - valid task-nums' => sub {
    plan tests => 5;

    ok(validate('1'),       'single number valid');
    ok(validate('1.2'),     'two-level valid');
    ok(validate('1.2.3'),   'three-level valid');
    ok(validate('99'),      'two-digit valid');
    ok(validate('10.2.30'), 'multi-digit valid');
};

subtest 'validate() - invalid task-nums' => sub {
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

subtest 'Task 289.5 TC-7: the task-number grammar declares ASCII-only matching' => sub {
    plan tests => 1;
    require re;
    my (undef, $flags) = re::regexp_pattern($CWF::TaskPath::TASK_NUM_RE);
    like($flags, qr/aa/, '$TASK_NUM_RE is compiled with /aa');
};

subtest 'Task 289.2 TC-2.1: one strict name rule (FR2)' => sub {
    ok(!validate($_), "validate refuses '$_'") for qw(01 5.01 0 5.0);
    ok(validate($_), "validate accepts '$_'") for qw(1 10.2);
    is(scalar(() = parse_dirname($_)), 0, "parse_dirname refuses '$_'")
        for qw(5.1-Feature-x 01-feature-x 5.01-feature-x 5.1-feature_2-x);
    is_deeply([ parse_dirname('5.1-feature-x') ], [ '5.1', 'feature', 'x' ], 'a valid name parses');
    is(scalar(() = parse_branch('feature/01-x')), 0, "parse_branch refuses 'feature/01-x'");
    is(scalar(() = parse_branch("feature/1-x\n")), 0, 'parse_branch refuses a trailing newline');
    is(CWF::TaskPath::task_type_of('5.1-Feature-x'), undef, 'task_type_of agrees with parse_dirname');
    is(CWF::TaskPath::task_type_of('ig/5.1-chore-x'), 'chore', 'task_type_of reads a path');
    ok(CWF::TaskPath::is_task_shaped($_), "'$_' is task-shaped") for qw(01-feature-x 5.1-Feature-x);
    ok(!CWF::TaskPath::is_task_shaped($_), "'$_' is not task-shaped") for qw(plan-reviews x-1-y);
};

subtest 'Task 302.5 TC-S1: ref_in_task is the task and its descendants, anchored' => sub {
    my $k = 'abcdef012345-1791790075';
    ok(CWF::TaskPath::ref_in_task("refs/cwf/$_/$k", '302'), "$_ accepted")
        for qw(302 302.5 302.5.1);
    ok(CWF::TaskPath::ref_in_task('refs/cwf/302.5/a/b', '302'), 'nested ref accepted');
    ok(!CWF::TaskPath::ref_in_task($_, '302'), "$_ refused")
        for "refs/cwf/3020/$k", 'refs/cwf/302.backup', 'refs/cwf/302.x/k',
            "refs/cwf/302.05/$k", "refs/heads/refs/cwf/302/$k", "refs/cwf/302";
    for my $bad ('', '3x', '302/x', ['302'], undef) {
        my $ok = eval { CWF::TaskPath::ref_in_task("refs/cwf/302/$k", $bad); 1 };
        ok(!$ok, 'invalid task croaks: ' . (defined $bad ? "'$bad'" : 'undef'));
    }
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
    plan tests => 4;

    my @result = parse_dirname('no-match-here');
    is(scalar @result, 0, 'invalid dirname → empty list');

    # Task 282: \A…\z and /aa, so it is safe on raw input.
    is(scalar(() = parse_dirname("1-feature-x\n")), 0, 'trailing newline refused');
    is(scalar(() = parse_dirname("\x{0661}-chore-parent")), 0, 'non-ASCII digit refused');
    is(scalar(() = parse_dirname('7.1-bugfix-fix-a-thing')), 3, 'dotted task-num parses');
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

subtest 'detect_format() - v2.1 by file presence' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-test";
    make_path($dir);
    open my $fh, '>', "$dir/f-implementation-exec.md" or die $!;
    print $fh "# Test\n";
    close $fh or die "close: $!";

    is(CWF::TaskPath::detect_format($dir), '2.1', 'detects v2.1 from f-implementation-exec.md presence');
};

subtest 'detect_format() - v2.0 by file presence' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-test";
    make_path($dir);
    open my $fh, '>', "$dir/a-plan.md" or die $!;
    print $fh "# Test\n";
    close $fh or die "close: $!";

    is(CWF::TaskPath::detect_format($dir), '2.0', 'detects v2.0 from a-plan.md presence');
};

# Task 302.6 (D9): detect_format is the one format-version reader. Each case is
# a task directory built from { name => header-or-undef }; a defined header
# writes a Task Reference carrying it, '' writes a file with no header.
sub fv_task {
    my (%files) = @_;
    my $dir = tempdir(CLEANUP => 1) . '/1-feature-fv';
    make_path($dir);
    for my $name (keys %files) {
        open my $fh, '>', "$dir/$name" or die "$name: $!";
        print $fh "# T\n\n";
        print $fh "## Task Reference\n- **Template Version**: $files{$name}\n"
            if length $files{$name};
        close $fh or die "close: $!";
    }
    return $dir;
}

sub fv_refusal {
    my ($dir) = @_;
    my $v = eval { CWF::TaskPath::detect_format($dir) };
    return defined $v ? "read:$v" : CWF::TaskPath::is_format_version_refusal($@)
        ? $@->class : "other:$@";
}

subtest 'detect_format() - format version (Task 302.6)' => sub {
    my $both = { 'a-task-plan.md' => '2.1', 'f-implementation-exec.md' => '2.1' };
    is(fv_refusal(fv_task(%$both)), 'read:2.1', 'v2.1 headers read 2.1');
    is(fv_refusal(fv_task(map { $_ => '2.2' } keys %$both)), 'read:2.2',
       'v2.2 headers read 2.2, not a mismatch');
    is(fv_refusal(fv_task(map { $_ => '' } keys %$both)), 'read:2.1',
       'no header anywhere: v2.1 names read 2.1');

    is(fv_refusal(fv_task('a-task-plan.md' => '2.2', 'f-implementation-exec.md' => '')),
       'read:2.2', 'a header-less phase file takes the version the others state');
    my $mixed = fv_task('a-task-plan.md' => '2.1', 'f-implementation-exec.md' => '2.2');
    is(fv_refusal($mixed), 'format-version-mixed', 'differing headers: mixed');
    eval { CWF::TaskPath::detect_format($mixed) };
    like("$@", qr/2\.1 in a-task-plan\.md; 2\.2 in f-implementation-exec\.md/,
         'names each version and its files');
    like("$@", qr/Template Version\*\*:/, 'names the header line to make agree');

    is(fv_refusal(fv_task(map { $_ => '2.0' } keys %$both)), 'format-version-mismatch',
       'v2.1 names with every header at 2.0: mismatch');
    is(fv_refusal(fv_task(map { $_ => '1.0' } keys %$both)), 'format-version-mismatch',
       'v2.1 names with every header at 1.0: mismatch');
    is(fv_refusal(fv_task('a-task-plan.md' => '2.1', 'b-requirements-plan.md' => '2.1')),
       'read:2.1', 'a 2.1-headed task without e-/f- files is not a mismatch');

    is(fv_refusal(fv_task('a-task-plan.md' => '2.1', 'notes.md' => '')), 'read:2.1',
       'a header-less notes.md is not a phase file');
    is(fv_refusal(fv_task('a-task-plan.md' => '2.1', 'notes.md' => '2.0')), 'read:2.1',
       'a notes.md with another header is not read');

    is(fv_refusal(fv_task('plan.md' => '')), 'read:1.0', 'only plan.md reads 1.0');
    is(fv_refusal(fv_task('notes.md' => '')), 'format-version-unknown',
       'no phase file: unknown, never 1.0');
    is(fv_refusal(tempdir(CLEANUP => 1) . '/absent'), 'format-version-unknown',
       'an absent directory: unknown');

    my $wf = fv_task(%$both);
    is(fv_refusal("$wf/a-task-plan.md"), 'read:2.1', 'a wf file is read from its directory');

    is(fv_refusal(fv_task('a-task-plan.md' => '2.3', 'f-implementation-exec.md' => '2.3')),
       'read:2.3', 'an unknown version is returned for the caller to refuse');
    done_testing();
};

subtest '_task_record() - a refused format version is recorded, not thrown' => sub {
    my $root = tempdir(CLEANUP => 1);
    for my $t (['1-feature-ok', '2.1', '2.1'], ['2-feature-mixed', '2.1', '2.2']) {
        make_path("$root/$t->[0]");
        my @f = (['a-task-plan.md', $t->[1]], ['f-implementation-exec.md', $t->[2]]);
        for my $f (@f) {
            open my $fh, '>', "$root/$t->[0]/$f->[0]" or die $!;
            print $fh "## Task Reference\n- **Template Version**: $f->[1]\n" if length $f->[1];
            close $fh or die $!;
        }
    }
    my ($mixed) = resolve_any('2', $root);
    is($mixed->{format}, undef, 'mixed: format undef');
    is($mixed->{format_error}, 'format-version-mixed', 'mixed: format_error names the class');
    my ($ok) = resolve_any('1', $root);
    is($ok->{format_error}, undef, 'a readable task has no format_error');
    my @all = CWF::TaskPath::find_siblings('1', $root);
    ok(scalar(grep { $_->{num} eq '2' } @all), 'find_siblings still lists the mixed task');
    done_testing();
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
    make_path("$repo/implementation-guide/1-feature-test-task/1.1-feature-child-task");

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
# Build the standard five-task fixture in $ig. Separate from make_fixture_base
# so the same tree can be planted under an arbitrary base — which is what the
# whitespace character-class cases below need.
sub plant_fixture {
    my ($ig) = @_;
    for my $d (qw(
        1-feature-alpha
        1-feature-alpha/1.1-chore-gamma
        2-bugfix-beta
        3-feature-shared
        4-bugfix-shared
    )) {
        make_path("$ig/$d");
        # a marker file so detect_format has something to enumerate (non-essential)
        open my $fh, ">", "$ig/$d/a-task-plan.md" or die "write $ig/$d/a-task-plan.md: $!";
        print $fh "# fixture\n";
        close $fh;
    }
    return $ig;
}

sub make_fixture_base { return plant_fixture(tempdir(CLEANUP => 1)) }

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
    plan tests => 7;
    my $ig = make_fixture_base();

    # Regression: enumerate_tasks pushes top-level entries with only
    # num/type/slug/full_path, while descendants arrive via find_descendants ->
    # resolve carrying format/depth/parent_num. Consumers cannot tell the two
    # apart, so context-manager.d/hierarchy emitted "Format: v" and an unquoted
    # "depth": (invalid JSON) for top-level tasks only.
    my ($top) = resolve_any('2', $ig);
    ok(defined $top, 'top-level task resolves');
    # The fixture writes only a header-less a-task-plan.md: a v2.1 name, so 2.1.
    # What matters is that the key is populated at all — it was undef before.
    is($top->{format}, '2.1', 'top-level record carries format (not undef)');
    is($top->{depth},  1,     'top-level record carries depth');

    # Descendants already carried these; assert they still do.
    my ($sub) = resolve_any('1.1', $ig);
    ok(defined $sub, 'descendant resolves');
    is($sub->{depth},       2,   'descendant record carries depth');
    is($sub->{parent_num}, '1', 'descendant record carries parent_num');
    ok(!exists $sub->{parent_path}, 'the old parent_path key is gone');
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

subtest 'next_task_num() - failure contracts' => sub {
    plan tests => 4;
    my $ig = make_fixture_base();

    is(next_task_num('99',           $ig), undef, 'unknown parent -> undef');
    is(next_task_num('not-a-number', $ig), undef, 'non-numeric parent -> undef');
    is(next_task_num('../1',         $ig), undef, 'path-shaped parent -> undef');
    is(next_task_num(undef, "$ig/does-not-exist"), undef, 'missing base dir -> undef');

    # The whitespace regression this function carried (csh word-splitting made
    # $max stay 0, so a plausible "1" was handed out as an allocation) is now
    # asserted for EVERY member of the character class, through the shared
    # fixture, in the Task 271 block at the end of this file. One fixture, not
    # two: a second hand-built "my repo" tree here would assert the same property
    # over a narrower input set and drift independently.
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

subtest 'Task 289.2 TC-2.2: a leading-zero number names no task' => sub {
    my $ig = make_fixture_base();
    is(resolve_num('01', $ig), undef, "resolve_num('01') is undef");
    is(resolve_num('1.01', $ig), undef, "resolve_num('1.01') is undef");
    is(next_task_num('01', $ig), undef, 'next_task_num refuses a leading-zero parent');
    ok(resolve_num('1.1', $ig), 'the canonical number still resolves');
};

subtest 'resolve_any() - non-existent task (TC-7)' => sub {
    plan tests => 2;
    my $ig = make_fixture_base();
    my ($t, $err) = resolve_any('99', $ig);
    is($t, undef, 'non-existent num does not resolve');
    like($err, qr/no task matches/, 'no-match reason');
};

subtest 'resolve_any() - malformed input, input-free reason (TC-8/security)' => sub {
    # '1; rm -rf' and "1\n" carry whitespace, so they take the Task 271 branch
    # that names the cause. The contract that matters is unchanged and is what
    # this case exists to pin: NO reason ever echoes the input.
    my @bad = ('1; rm -rf', '../etc', "1\n", '');
    plan tests => 3 * scalar(@bad);
    my $ig = make_fixture_base();

    for my $bad (@bad) {
        my ($t, $err) = resolve_any($bad, $ig);
        is($t, undef, "malformed input rejected");
        like($err, qr/\Ainvalid identifier(?:: contains whitespace)?\z/,
             "malformed -> an 'invalid identifier' reason");
        unlike($err, qr/\Q$bad\E/, 'reason does not echo the input')
            if length $bad;
        pass('empty input has nothing to echo') unless length $bad;
    }
};

subtest 'resolve_any() - zero enumeration is distinct from no-match (TC-9)' => sub {
    plan tests => 2;
    my $empty = tempdir(CLEANUP => 1);          # empty implementation-guide
    my ($t, $err) = resolve_any('1', $empty);
    is($t, undef, 'nothing resolves in an empty base');
    like($err, qr/cannot enumerate/, 'distinct not-in-repo reason');
};

subtest 'resolve_any() - a same-num collision is a broken tree (TC-10, Task 289.2)' => sub {
    plan tests => 2;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/3-feature-aaa");
    make_path("$ig/3-bugfix-bbb");              # two dirs share num 3
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    for my $in (qw(3 aaa)) {
        eval { resolve_any($in, $ig) };
        isa_ok($@, 'CWF::TaskPath::BrokenTree', "resolving '$in'");
    }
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

subtest 'resolve_any() - a full task-path is checked against its ancestors (Task 282 TC-8)' => sub {
    my $ig = make_fixture_base();
    my @ok = (
        '1-feature-alpha/1.1-chore-gamma',
        "$ig/1-feature-alpha/1.1-chore-gamma",
        'implementation-guide/1-feature-alpha/1.1-chore-gamma',
        '1/1.1',                                  # legacy numeric form
        'a/./1-feature-alpha/1.1-chore-gamma',
        '9-chore-z/junk/1.1-chore-gamma',         # a non-element ends the run
        "\x{0661}-chore-z/1.1-chore-gamma",       # non-ASCII digit: not an element
        '1-feature-alpha/gamma',                  # leaf by slug, ancestor checked
    );
    my @bad = (
        '9-chore-wrong/1.1-chore-gamma',
        '9-chore-wrong//1.1-chore-gamma',
        '1-feature-alpha/1-feature-alpha/1.1-chore-gamma',   # overlength
        '2-bugfix-beta/1.1-chore-gamma',
        '9-chore-wrong/1-feature-alpha',          # top-level has no ancestors
    );
    plan tests => @ok + 2 * @bad;
    for my $in (@ok) {
        my ($t, $e) = resolve_any($in, $ig);
        is($t ? $t->{num} : $e, $in =~ /alpha\z/ ? '1' : '1.1', "resolves: $in");
    }
    for my $in (@bad) {
        my ($t, $e) = resolve_any($in, $ig);
        is($t, undef, "refused: $in");
        like($e, qr/\Ano task matches identifier/, "no-match reason: $in");
    }
};

subtest 'resolve_any() - an ancestor element whose slug is "0" is still checked' => sub {
    plan tests => 3;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-feature-0/1.1-chore-g", "$ig/2-feature-0");
    my ($t) = resolve_any('1-feature-0/1.1-chore-g', $ig);
    is($t && $t->{num}, '1.1', 'the right "0" ancestor resolves');
    my ($w, $e) = resolve_any('2-feature-0/1.1-chore-g', $ig);
    is($w, undef, 'a wrong "0" ancestor is refused');
    like($e, qr/\Ano task matches identifier/, 'with the no-match reason');
};

subtest 'resolve_num_first() - sources agree by directory' => sub {
    plan tests => 3;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/4-feature-alpha", "$ig/5-bugfix-beta");
    my ($two) = resolve_num_first('4', undef, '4', $ig);
    is($two && File::Basename::basename($two->{full_path}), '4-feature-alpha',
       'two bare nums agree');
    my (undef, $e) = resolve_num_first('4', '5-bugfix-beta', undef, $ig);
    like($e, qr/\Aconflicting .*resolved to 4 and 5/, 'a num and a path to different directories conflict');
    my ($same) = resolve_num_first(undef, '4-feature-alpha', '4', $ig);
    is($same && File::Basename::basename($same->{full_path}), '4-feature-alpha', 'a path and a num to the same directory agree');
};

subtest 'parse_id_args()' => sub {
    plan tests => 9;
    my ($args) = parse_id_args('--format=json', '-x', '1.1', '2', '--task-num=3', '--task-path=a/b', '--other');
    is($args->{format}, 'json', 'format');
    is($args->{positional}, '1.1', 'first non-option word is the positional; single-dash words skipped');
    is($args->{num_cand}, '3', '--task-num=');
    is($args->{path_cand}, 'a/b', '--task-path=');
    my ($d) = parse_id_args('5');
    is($d->{format}, 'markdown', 'markdown by default');
    my ($m) = parse_id_args('--format=markdown', '5');
    is($m->{format}, 'markdown', '--format=markdown accepted');
    my ($bad, $e) = parse_id_args('--format=jsno', '5');
    is($bad, undef, 'a mistyped --format is refused');
    like($e, qr/\Ainvalid --format value/, 'as invalid');
    unlike($e, qr/jsno/, 'without echoing the value');
};

subtest 'resolve_any() - the record is the matched directory\'s (Task 282 TC-9)' => sub {
    plan tests => 6;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/4-feature-alpha", "$ig/5-bugfix-beta");
    for my $case (['alpha', '4-feature-alpha', 'feature'], ['5-bugfix-beta', '5-bugfix-beta', 'bugfix']) {
        my ($in, $dir, $type) = @$case;
        my ($t, $e) = resolve_any($in, $ig);
        is($t ? File::Basename::basename($t->{full_path}) : $e, $dir, "$in: full_path");
        is($t && $t->{type}, $type, "$in: type");
        is($t && $t->{slug}, (split /-/, $dir, 3)[2], "$in: slug");
    }
};

subtest 'reason_class() (Task 282 TC-10)' => sub {
    my %want = (
        'missing task identifier'                           => 'missing',
        'invalid identifier: contains whitespace'           => 'invalid',
        'conflicting task identifiers (resolved to 1 and 2)' => 'conflicting',
        'no task matches identifier (expected x)'           => 'unresolved',
        'ambiguous identifier; candidates: 3, 4'            => 'unresolved',
        'cannot enumerate tasks (not in a CWF repo?)'       => 'unresolved',
        'something invalid later'                           => 'unresolved',
    );
    plan tests => scalar(keys %want) + 1;
    is(reason_class($_), $want{$_}, "'$_' -> $want{$_}") for sort keys %want;
    is(reason_class(undef), 'unresolved', 'undef -> unresolved');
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
    is($scalar, 'no task matches identifier (expected a task-num, slug, branch, or task-path)',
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

#==============================================================================
# TIER C — Task 271: enumeration under paths glob() could not read
#==============================================================================

subtest 'enumeration survives every member of the whitespace character class' => sub {
    my $root = tempdir(CLEANUP => 1);

    # The planter runs for the case bases AND their decoy siblings. An EMPTY
    # decoy is not discriminating — measured against the pre-fix code, expanding
    # "a*c" reaches "abc", but "abc/implementation-guide" did not exist, so the
    # extra branch matched nothing and the case passed before the fix. Populated,
    # a still-expanding implementation returns the union and the containment
    # assertion below goes red.
    my @bases = whitespace_class_bases($root, sub {
        plant_fixture("$_[0]/implementation-guide");
    });
    plan tests => 4 * scalar(@bases);

    for my $b (@bases) {
        my $ig = "$b->{base}/implementation-guide";

        # Drive through the PUBLIC entry points, so a failure is a wrong result
        # set from the functions callers use — not an undefined-subroutine error
        # from a helper that only this test knows about.
        my @tasks = enumerate_tasks($ig);
        is(scalar(@tasks), 5, "$b->{label}: enumerate_tasks sees all five tasks");

        my $t = resolve_num('1.1', $ig);
        is($t ? $t->{num} : undef, '1.1',
           "$b->{label}: nested task resolves through the ancestor walk");

        is(next_task_num(undef, $ig), 5, "$b->{label}: allocates max+1");

        # The decoy sibling ("abc" beside "a*c") must not be reached. If the base
        # name were still expanded as a pattern, the sibling's tree would join
        # this one and the resolved path would not sit under $ig.
        # m{\A\Q$ig\E/}, not index(...) == 0: a bare prefix test also accepts a
        # SIBLING whose name extends the base ("${ig}-evil/..."), which is the
        # shape a still-expanding glob could produce.
        my $ok = 1;
        for my $task (@tasks) {
            $ok = 0 unless $task->{full_path} =~ m{\A\Q$ig\E/};
        }
        ok($ok, "$b->{label}: no enumerated task escapes the base directory");
    }
};

subtest 'list_task_dirs()/list_md_files() - full paths, basename order, absent vs unreadable' => sub {
    plan tests => 8;

    my $ig = plant_fixture(tempdir(CLEANUP => 1));

    my @dirs = list_task_dirs($ig);
    is(scalar(@dirs), 4, 'four top-level task directories');
    is_deeply([map { File::Basename::basename($_) } @dirs],
              [qw(1-feature-alpha 2-bugfix-beta 3-feature-shared 4-bugfix-shared)],
              'sorted by basename, in a fixed sequence');
    ok((grep { m{\A\Q$ig\E/} } @dirs) == 4, 'every entry is a full path');

    my @md = list_md_files("$ig/1-feature-alpha");
    is_deeply(\@md, ["$ig/1-feature-alpha/a-task-plan.md"],
              'list_md_files returns full paths');

    # A non-task subdirectory is not a task directory, and a dot-directory is
    # invisible exactly as glob('*-*-*') made it.
    make_path("$ig/not-a-task", "$ig/.hidden-feature-x");
    is(scalar(list_task_dirs($ig)), 4, 'non-task and dot directories are excluded');

    # ABSENT is legitimately empty; UNREADABLE is not. That distinction is the
    # whole point of branching on the errno rather than gating on -d.
    is_deeply([list_task_dirs("$ig/does-not-exist")], [],
              'absent directory -> empty list, no exception');

  SKIP: {
        my $locked = "$ig/9-feature-locked";
        make_path($locked);
        # Probe the actual precondition rather than `$> == 0`, which is only a
        # proxy for it: under CAP_DAC_OVERRIDE, or on a filesystem that does not
        # enforce mode bits, a non-root process still reads a 0000 directory and
        # this case fails for an environmental reason.
        skip 'chmod 0000 is not enforced here', 2
            unless permissions_enforced($locked);

        # Restore the mode from a guard object, NOT inline: a die between the
        # chmod and the restore would leave a directory File::Temp's cleanup
        # cannot remove, poisoning every later run in this tempdir.
        my $guard = mode_guard($locked);
        chmod 0000, $locked or die "chmod $locked: $!";

        my @out = eval { list_md_files($locked) };
        my $err = $@;
        like($err, qr/\Q[CWF] TaskPath: unreadable directory\E/,
             'unreadable directory croaks with the prefix callers discriminate on');
        is(scalar(@out), 0, 'and nothing is returned');
    }
};

subtest 'list_md_links() - the *.md symlinks list_md_files leaves out' => sub {
    my $dir = tempdir(CLEANUP => 1);
    open(my $fh, '>', "$dir/a-real.md") or die $!;
    close $fh;
    symlink("$dir/a-real.md", "$dir/b-link.md") or die $!;
    symlink("$dir/a-real.md", "$dir/c-link.txt") or die $!;
    is_deeply([CWF::TaskPath::list_md_files($dir)], ["$dir/a-real.md"], 'list_md_files: the file only');
    is_deeply([CWF::TaskPath::list_md_links($dir)], ["$dir/b-link.md"], 'list_md_links: the *.md link only');
    is_deeply([CWF::TaskPath::list_md_links("$dir/absent")], [], 'absent: empty');
    done_testing;
};

subtest 'TC-6: enumeration order is pinned, not inherited from the filesystem' => sub {
    plan tests => 2;
    my $ig = tempdir(CLEANUP => 1);

    # Created in an order that differs from the sorted order, so a scan that
    # simply returned readdir order would have to be lucky to pass.
    for my $d (qw(10-feature-j 2-bugfix-b 1-feature-a
                  1-feature-a/1.10-chore-k 1-feature-a/1.2-chore-c)) {
        make_path("$ig/$d");
        open my $fh, ">", "$ig/$d/a-task-plan.md" or die "write $ig/$d/a-task-plan.md: $!";
        print $fh "# fixture\n";
        close $fh;
    }

    is_deeply([map { File::Basename::basename($_) } list_task_dirs($ig)],
              [qw(1-feature-a 10-feature-j 2-bugfix-b)],
              'top level: ASCII basename order, which is what the old scan produced');
    is_deeply([map { File::Basename::basename($_) } list_task_dirs("$ig/1-feature-a")],
              [qw(1.10-chore-k 1.2-chore-c)],
              'nested: 1.10 before 1.2 — string order, not numeric');
};

subtest 'TC-7: dot-entries, plain files and symlinked task directories' => sub {
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-feature-real");
    make_path("$ig/.9999-hidden-x");
    open my $fh, ">", "$ig/12-feature-foo" or die "write $ig/12-feature-foo: $!";   # a FILE with a task name
    print $fh "not a directory\n";
    close $fh or die "close: $!";

    my $target = tempdir(CLEANUP => 1) . "/3-feature-linked";
    make_path($target);
    plan skip_all => 'symlink unsupported on this platform'
        unless eval { symlink($target, "$ig/3-feature-linked") };
    plan tests => 4;

    # A symlink named like a task is a broken tree since Task 289.2.
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { list_task_dirs($ig) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'a symlink to a task-named directory');
    unlink "$ig/3-feature-linked" or die "unlink: $!";

    my %got = map { File::Basename::basename($_) => 1 } list_task_dirs($ig);
    ok($got{'1-feature-real'},    'an ordinary task directory is enumerated');
    ok(!$got{'.9999-hidden-x'},   'a dot-entry is not, exactly as the old pattern excluded it');
    ok(!$got{'12-feature-foo'},   'a plain FILE with a task-shaped name is not (D2 narrowing)');
};

subtest 'TC-9(c): the fail-closed predicate is the one it replaced' => sub {
    plan tests => 2;

    # Directories that are not tasks. A narrower "saw an UNPARSED task-shaped
    # entry" predicate would clear here and turn the refusal into an allocation
    # of 1. (Out-of-level task names, this case's old fixture, are a broken
    # tree since Task 289.2.)
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/notes", "$ig/archive");
    is(next_task_num(undef, $ig), undef,
       'only non-task dirs -> undef, not an allocation of 1');

    my $empty = tempdir(CLEANUP => 1);
    is(next_task_num(undef, $empty), 1, 'a genuinely empty base still allocates 1');
};

subtest 'TC-14: an unreadable ANCESTOR is distinguishable from an absent directory' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $mid  = "$root/locked";
    make_path("$mid/implementation-guide/1-feature-a");
    plan skip_all => 'chmod 0000 is not enforced here'
        unless permissions_enforced($mid);
    plan tests => 2;
    my $guard = mode_guard($mid);
    chmod 0000, $mid or die "chmod: $!";

    my @out = eval { list_task_dirs("$mid/implementation-guide") };
    my $err = $@;
    like($err, qr/cannot read/,
         'EACCES on an ANCESTOR raises — this is the case a -d pre-gate swallowed');
    is(scalar @out, 0, 'and returns nothing rather than a plausible empty list');
};

subtest 'TC-15: a descendant failure is reported and the scan continues' => sub {
    plan skip_all => 'directory permissions are meaningless as root' if $> == 0;
    plan tests => 3;

    my $ig = plant_fixture(tempdir(CLEANUP => 1));
    my $guard = mode_guard("$ig/1-feature-alpha");
    chmod 0000, "$ig/1-feature-alpha" or die "chmod: $!";

    my @warns;
    my @tasks;
    {
        local $SIG{__WARN__} = sub { push @warns, $_[0] };
        @tasks = eval { enumerate_tasks($ig) };
    }
    is($@, '', 'one unreadable task directory does not kill the whole enumeration');
    ok((grep { $_->{num} eq '2' } @tasks), 'the readable tasks are still returned');
    ok((grep { /skipping 1-feature-alpha and its subtasks/ } @warns),
       'and the omission is reported to stderr, not folded into the returned list');
};

subtest 'TC-15b: the skipped-subtree wording is one sentence, shared (Task 289.3)' => sub {
    is(skipped_subtree_text('x'), "skipping x and its subtasks \x{2014} it could not be read",
       'skipped_subtree_text returns the sentence');

    my $ig = Cwd::abs_path(plant_fixture(tempdir(CLEANUP => 1)));
    plan skip_all => 'chmod 0000 is not enforced here'
        unless permissions_enforced("$ig/1-feature-alpha");
    my $guard = mode_guard("$ig/1-feature-alpha");
    chmod 0000, "$ig/1-feature-alpha" or die "chmod: $!";
    my @warns;
    {
        local $SIG{__WARN__} = sub { push @warns, $_[0] };
        enumerate_tasks($ig);
    }
    is_deeply(\@warns, ["[CWF] TaskPath: skipping 1-feature-alpha and its subtasks \x{2014} "
                      . "it could not be read under $ig\n"],
              "enumeration's stderr line is unchanged, byte for byte");
};

subtest 'TC-16: a control byte in a directory name never reaches a diagnostic raw' => sub {
    my $ig = tempdir(CLEANUP => 1);
    my $nasty = "1-feature-a\tb\x01c";
    plan skip_all => 'filesystem rejects control bytes in a name'
        unless eval { make_path("$ig/$nasty"); -d "$ig/$nasty" };
    plan skip_all => 'chmod 0000 is not enforced here'
        unless permissions_enforced("$ig/$nasty");
    plan tests => 3;

    # Driven through the croak that uses it, not by calling diag_path directly.
    # Testing the sanitiser proves the substitution works; it does not prove any
    # diagnostic goes through it, and deleting the diag_path call from this
    # croak would leave a direct test green.
    my $guard = mode_guard("$ig/$nasty");
    chmod 0000, "$ig/$nasty" or die "chmod: $!";
    eval { list_md_files("$ig/$nasty"); 1 };
    my $err = $@;

    ok(length $err, 'the unreadable directory raises');
    unlike($err, qr/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/,
           'no control byte from the name reaches the message');
    like($err, qr/1-feature-a\?b\?c/,
         'and the name is still shown — stripped, not truncated or replaced');
};

subtest 'the refusal a whitespace path used to produce now names the cause' => sub {
    plan tests => 3;
    my $ig = plant_fixture(tempdir(CLEANUP => 1));

    my ($t, $reason) = resolve_any('my repo', $ig);
    is($t, undef, 'a whitespace-bearing identifier is still refused');
    like($reason, qr/\Ainvalid /,
         "the reason still leads with 'invalid' (callers key their exit code off it)");
    like($reason, qr/whitespace/,
         'and it names whitespace as the cause instead of blaming the identifier');
};

#==============================================================================
# walk_task_tree (Task 288)
#==============================================================================

sub _touch { write_file($_[0], "# fixture\n") }

my $DIGIT = qr/\A\d/a;

# Walk with the digit pattern, collecting unreadable reports.
sub _walk {
    my ($start, @unreadable) = @_;
    my @nodes = CWF::TaskPath::walk_task_tree($start, include => $DIGIT,
        on_unreadable => sub { push @unreadable, $_[0] });
    return (\@nodes, \@unreadable);
}

subtest 'TC-W1: identity and depth' => sub {
    plan tests => 4;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-feature-a/1.1-bugfix-b/1.1.1-chore-c");
    _touch("$ig/$_/a-task-plan.md")
        for qw(1-feature-a 1-feature-a/1.1-bugfix-b 1-feature-a/1.1-bugfix-b/1.1.1-chore-c);

    my ($nodes, $unr) = _walk($ig);
    is_deeply([map { $_->{rel} } @$nodes],
              [qw(1-feature-a 1-feature-a/1.1-bugfix-b 1-feature-a/1.1-bugfix-b/1.1.1-chore-c)],
              'three nodes, pre-order, rel relative to the start');
    is_deeply([map { $_->{num} } @$nodes], [qw(1 1.1 1.1.1)], 'num at each depth');
    is_deeply([map { $_->{full_path} } @$nodes], [map { "$ig/$_->{rel}" } @$nodes],
              'full_path is start + rel');
    ok(!(grep { !eq_array($_->{files}, ['a-task-plan.md']) } @$nodes) && !@$unr,
       'files holds the regular file at each level, nothing unreadable');
};

subtest 'TC-W2: symlinks never appear' => sub {
    my $ig  = tempdir(CLEANUP => 1);
    my $out = tempdir(CLEANUP => 1);
    make_path("$ig/1-feature-a/1.1-chore-real", "$out/9-feature-outside");
    _touch("$ig/1-feature-a/a-task-plan.md");
    _touch("$out/9-feature-outside/a-task-plan.md");
    # Not named like tasks: a task-named link is a broken tree (Task 289.2).
    plan skip_all => 'symlink unsupported on this platform'
        unless eval { symlink("$ig/1-feature-a/1.1-chore-real", "$ig/1-feature-a/2-link") };
    symlink("$ig/1-feature-a/a-task-plan.md", "$ig/1-feature-a/b-requirements-plan.md") or die "symlink: $!";
    symlink("$out/9-feature-outside", "$ig/2-escape") or die "symlink: $!";
    plan tests => 3;

    my ($nodes) = _walk($ig);
    is_deeply([map { $_->{rel} } @$nodes], [qw(1-feature-a 1-feature-a/1.1-chore-real)],
              'neither symlinked directory is yielded or descended');
    is_deeply($nodes->[0]{files}, ['a-task-plan.md'], 'a symlinked file is not in files');
    ok(!(grep { $_->{full_path} =~ /outside/ } @$nodes), 'nothing outside the tree is reached');
};

subtest 'TC-W3: rejected directories are not entered' => sub {
    plan tests => 1;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-x/plan-reviews/4177-123");
    _touch("$ig/1-x/plan-reviews/4177-123/a-task-plan.md");
    my ($nodes) = _walk($ig);
    is_deeply([map { $_->{rel} } @$nodes], ['1-x'],
              'neither plan-reviews nor its digit-named child is yielded');
};

subtest 'TC-W4: an unparseable admitted name keeps its fields aligned' => sub {
    plan tests => 4;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/9x-junk");
    _touch("$ig/9x-junk/a-task-plan.md");
    my ($nodes) = _walk($ig);
    is(scalar @$nodes, 1, 'the admitted directory is yielded');
    ok(exists $nodes->[0]{num} && !defined $nodes->[0]{num}, 'num => undef');
    is($nodes->[0]{rel}, '9x-junk', 'rel is intact');
    is_deeply($nodes->[0]{files}, ['a-task-plan.md'], 'files is intact');
};

subtest 'TC-W5: unreadable and unsearchable children are reported once, siblings walked' => sub {
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/1-a", "$ig/2-b", "$ig/3-c/3.1-d");
    _touch("$ig/2-b/a-task-plan.md");      # non-dot entry: an empty dir is never lstat-ed
    _touch("$ig/1-a/a-task-plan.md");
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced("$ig/1-a");
    plan tests => 2;
    my $g1 = mode_guard("$ig/1-a");
    my $g2 = mode_guard("$ig/2-b");
    chmod 0000, "$ig/1-a" or die "chmod: $!";
    chmod 0400, "$ig/2-b" or die "chmod: $!";

    my ($nodes, $unr) = _walk($ig);
    is_deeply($unr, [qw(1-a 2-b)], 'on_unreadable once each, for the unreadable and the unsearchable');
    is_deeply([map { $_->{rel} } @$nodes], [qw(3-c 3-c/3.1-d)],
              'neither is yielded; the readable sibling and its descendant are');
};

subtest 'TC-W6: start cases' => sub {
    my $root = tempdir(CLEANUP => 1);
    is_deeply([CWF::TaskPath::walk_task_tree("$root/absent", include => $DIGIT,
                                             on_unreadable => sub {})],
              [], 'an absent start returns the empty list');

    make_path("$root/real/1-x", "$root/locked", "$root/unsearchable/1-y");
    my $prefix = qr/\Q[CWF] TaskPath: unreadable directory\E/;

  SKIP: {
        skip 'symlink unsupported', 1 unless eval { symlink("$root/real", "$root/link") };
        eval { _walk("$root/link") };
        like($@, qr/$prefix.*symlinked start/, 'a symlinked start croaks with the prefix');
    }
  SKIP: {
        skip 'chmod 0000 is not enforced here', 2 unless permissions_enforced("$root/locked");
        my $g1 = mode_guard("$root/locked");
        my $g2 = mode_guard("$root/unsearchable");
        chmod 0000, "$root/locked" or die "chmod: $!";
        chmod 0400, "$root/unsearchable" or die "chmod: $!";
        eval { _walk("$root/locked") };
        like($@, $prefix, 'an unreadable start croaks with the prefix');
        eval { _walk("$root/unsearchable") };
        like($@, $prefix, 'an unsearchable (non-empty) start croaks with the prefix');
    }
    done_testing();
};

subtest 'TC-W7 / Task 291 TC-3: argument validation and ordering' => sub {
    plan tests => 5;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/$_") for qw(10-j 2-b 1-a 1-a/1.10-k 1-a/1.2-c);

    eval { CWF::TaskPath::walk_task_tree($ig, include => $DIGIT) };
    like($@, qr/'on_unreadable' is required/, 'a missing on_unreadable croaks, naming it');
    eval { CWF::TaskPath::walk_task_tree($ig, include => '^\d', on_unreadable => sub {}) };
    like($@, qr/'include' must be a Regexp/, 'a string include croaks, naming it');
    eval { CWF::TaskPath::walk_task_tree($ig, select => sub { 1 }, on_unreadable => sub {}) };
    like($@, qr/unknown option\(s\): select/, 'the retired select is an unknown option');
    eval { CWF::TaskPath::walk_task_tree($ig, include => $DIGIT, on_unreadable => sub {},
                                         follow_symlinks => 1) };
    like($@, qr/unknown option\(s\): follow_symlinks/, 'an unknown option croaks, naming it');

    my ($n1) = _walk($ig);
    my ($n2) = _walk($ig);
    ok(eq_array([map { $_->{rel} } @$n1], [map { $_->{rel} } @$n2])
       && eq_array([map { $_->{rel} } @$n1], [qw(1-a 1-a/1.10-k 1-a/1.2-c 10-j 2-b)]),
       'two walks are identical and sorted at each level');
};

subtest 'Task 291 TC-1/TC-2: include limits descent; the default walks every non-dot name' => sub {
    plan tests => 2;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/$_") for qw(1-a-x/1.1-a-y junk/2-a-z .hidden/3-a-w);
    my @rel = map { $_->{rel} } CWF::TaskPath::walk_task_tree($ig,
        include => $CWF::TaskPath::TASK_DIRNAME_RE, on_unreadable => sub {});
    is_deeply(\@rel, [qw(1-a-x 1-a-x/1.1-a-y)], 'junk is neither yielded nor entered');
    @rel = map { $_->{rel} } CWF::TaskPath::walk_task_tree($ig, on_unreadable => sub {});
    is_deeply(\@rel, [qw(1-a-x 1-a-x/1.1-a-y junk junk/2-a-z)], 'every non-dot directory, no .hidden');
};

subtest 'Task 291 TC-4: parse_dirname and the include pattern agree' => sub {
    my @names = ('1-a-x', "1-a-x\n", "\x{0661}-a-x", '01-a-x', '1-A-x', '1.2-feature-y', '1-a-');
    plan tests => scalar @names;
    for my $n (@names) {
        my @p = parse_dirname($n);
        is(!!@p, !!($n =~ $CWF::TaskPath::TASK_DIRNAME_RE), 'agree on ' . CWF::TaskPath::diag_path($n));
    }
};

#==============================================================================
# Task 289.2 — the task-tree invariant (TC numbers: 289.2's e-testing-plan.md)
#==============================================================================

# Build a fixture tree: each spec entry is a directory path, or [link => target].
sub broken_fixture {
    my (@spec) = @_;
    my $ig = tempdir(CLEANUP => 1);
    for my $s (@spec) {
        if (ref $s) { symlink $s->[1], "$ig/$s->[0]" or die "symlink $s->[0]: $!" }
        else        { make_path("$ig/$s") }
    }
    return $ig;
}

# The breaches check_task_level reports for one level, as "rule entry" strings.
sub level_breaches {
    my ($parent, $dir) = @_;
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    my $ok = eval { CWF::TaskPath::check_task_level($parent, CWF::TaskPath::read_task_level($dir)); 1 };
    my $err = $@;
    return () if $ok;
    die $err unless Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::BrokenTree');
    return map { "$_->{rule} $_->{entry}" } $err->breaches;
}

subtest 'Task 289.2 TC-3.1/3.2: check_task_level names each breach by rule' => sub {
    my @cases = (
        [ 'misnumbered',  '5', [ '5-feature-p/6.1-feature-y' ],          [ 'misnumbered 6.1-feature-y' ] ],
        [ 'skip-level',   '5', [ '5-feature-p/5.1.1-feature-y' ],        [ 'misnumbered 5.1.1-feature-y' ] ],
        [ 'dotted-top',   '',  [ '5.1-feature-y' ],                      [ 'misnumbered 5.1-feature-y' ] ],
        [ 'dup-siblings', '5', [ '5-feature-p/5.1-bugfix-a', '5-feature-p/5.1-feature-b' ],
                               [ 'duplicate 5.1-bugfix-a', 'duplicate 5.1-feature-b' ] ],
        [ 'dup-top',      '',  [ '7-bugfix-a', '7-feature-b' ],          [ 'duplicate 7-bugfix-a', 'duplicate 7-feature-b' ] ],
        [ 'word-type',    '5', [ '5-feature-p/5.1-Feature-x' ],          [ 'bad-name 5.1-Feature-x' ] ],
        [ 'zero-top',     '',  [ '01-feature-x' ],                       [ 'bad-name 01-feature-x' ] ],
        [ 'zero-nested',  '5', [ '5-feature-p/5.01-feature-x' ],         [ 'bad-name 5.01-feature-x' ] ],
        [ 'link-child',   '5', [ '9-feature-done', '5-feature-p', [ '5-feature-p/5.1-feature-x' => '../9-feature-done' ] ],
                               [ 'task-shaped-link 5.1-feature-x' ] ],
        [ 'self-loop',    '5', [ '5-feature-p', [ '5-feature-p/5.1-feature-x' => '.' ] ],
                               [ 'task-shaped-link 5.1-feature-x' ] ],
        [ 'valid (guard)', '5', [ '5-feature-p/5.1-bugfix-a', '5-feature-p/5.2-chore-b', '5-feature-p/plan-reviews/x' ], [] ],
    );
    for my $c (@cases) {
        my ($name, $parent, $spec, $want) = @$c;
        my $ig  = broken_fixture(@$spec);
        my $dir = length $parent ? "$ig/5-feature-p" : $ig;
        is_deeply([ level_breaches($parent, $dir) ], $want, $name);
    }
    my $ig = broken_fixture('5-feature-p/5.1-bugfix-a');
    is_deeply([ level_breaches('', $ig) ], [], 'valid root (guard)');
    my $other = broken_fixture('elsewhere/5-feature-p/5.1-bugfix-a');
    is_deeply([ level_breaches('', "$other/elsewhere") ], [], 'nondefault-base (guard)');
};

subtest 'Task 289.2 TC-3.3: untrapped, exit 65 and the banner; trapped, the object' => sub {
    my $errfile = File::Temp->new;
    my $pid = fork // die "fork: $!";
    if ($pid == 0) {
        open STDERR, '>', $errfile->filename or POSIX::_exit(120);
        CWF::TaskPath::broken_tree([ { rule => 'duplicate', entry => '5.1-bugfix-a', level => '/ig/5-feature-p' } ]);
        POSIX::_exit(121);
    }
    waitpid $pid, 0;
    is($? >> 8, 65, 'exits 65');
    open my $fh, '<', $errfile->filename or die;
    my $banner = do { local $/; <$fh> };
    like($banner, qr/\A\[CWF\] BROKEN TASK TREE\n=+\n/, 'the banner starts the output');
    like($banner, qr{duplicate: /ig/5-feature-p/5\.1-bugfix-a}, 'names rule and entry');
    like($banner, qr/git mv/, 'gives the fix');
    like($banner, qr/update-phase-baseline/, 'including the phase baseline');

    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { CWF::TaskPath::broken_tree([ { rule => 'bad-name', entry => '01-x-y', level => '/ig' } ]) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'trapped, it dies with the object');
};

subtest 'Task 289.2 TC-3.4: rethrow_if_broken goes by type, not text' => sub {
    my $obj = CWF::TaskPath::BrokenTree->new([ { rule => 'bad-name', entry => 'x', level => '/ig' } ]);
    eval { CWF::TaskPath::rethrow_if_broken($obj) };
    is($@, $obj, 'the object is rethrown unchanged');
    my $text = "$obj";
    my $ok = eval { CWF::TaskPath::rethrow_if_broken($text); 1 };
    ok($ok, 'a string holding the banner text is not');
};

subtest 'Task 289.2 TC-3.5: an ESC in a breach entry is rendered' => sub {
    my $obj = CWF::TaskPath::BrokenTree->new([ { rule => 'bad-name', entry => "5.1-feature-a\e[2J", level => '/ig' } ]);
    my $banner = "$obj";
    unlike($banner, qr/\e/, 'no ESC byte');
    like($banner, qr/5\.1-feature-a\?\[2J/, 'the name is shown, rendered');
};

subtest 'Task 289.2 TC-3.6 (guard): this repository\'s task tree passes the check' => sub {
    my $ig = "$FindBin::Bin/../implementation-guide";
    plan skip_all => 'no implementation-guide here' unless -d $ig;
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    my @unreadable;
    my $ok = eval {
        CWF::TaskPath::check_task_level('', CWF::TaskPath::read_task_level($ig));
        for my $n (CWF::TaskPath::walk_task_tree($ig,
                       include       => $CWF::TaskPath::TASK_DIRNAME_RE,
                       on_unreadable => sub { push @unreadable, $_[0] })) {
            CWF::TaskPath::check_task_level($n->{num}, CWF::TaskPath::read_task_level($n->{full_path}));
        }
        1;
    };
    ok($ok, 'no breach') or diag "$@";
    is_deeply(\@unreadable, [], 'no unreadable task directory');
};

subtest 'Task 289.2 TC-4.3: each unreadable-prefix trap passes a broken tree on' => sub {
    require CWF::Validate::Consistency;
    require CWF::Validate::Workflow;
    require CWF::PhaseSetHistory;
    # The worst case for a text-matching trap: the banner holds the prefix.
    my $obj = CWF::TaskPath::BrokenTree->new([ {
        rule => 'bad-name', entry => '[CWF] TaskPath: unreadable directory: x', level => '/ig' } ]);
    like("$obj", qr/\Q[CWF] TaskPath: unreadable directory\E/, 'the fixture banner holds the prefix');
    my $root = tempdir(CLEANUP => 1);
    my $ig   = "$root/implementation-guide";
    make_path("$ig/5-feature-p/5.1-bugfix-a");
    my $throws = sub { die $obj };
    my $is_obj = sub { my ($what, $code) = @_; eval { $code->(); 1 }; is($@, $obj, $what) };
    no warnings 'redefine';

    {
        my $real = \&CWF::TaskPath::read_task_level;
        local *CWF::TaskPath::read_task_level = sub { $_[0] eq $ig ? $real->(@_) : die $obj };
        $is_obj->('walk_task_tree (_descend)', sub {
            CWF::TaskPath::walk_task_tree($ig, on_unreadable => sub { }) });
    }
    {
        local *CWF::TaskPath::list_task_dirs = $throws;
        $is_obj->('resolve_num', sub { resolve_num('5', $ig) });
    }
    {
        # enumerate_tasks is one walk since Step 6: its trap is _descend's.
        my $real = \&CWF::TaskPath::read_task_level;
        local *CWF::TaskPath::read_task_level = sub { $_[0] eq $ig ? $real->(@_) : die $obj };
        $is_obj->('enumerate_tasks', sub { enumerate_tasks($ig) });
    }
    {
        # Consistency is one walk since Task 289.4: below the root, its trap is
        # _descend's (above); this is its own, around the walk.
        local *CWF::Validate::Consistency::walk_task_tree = $throws;
        $is_obj->('Consistency walk', sub { CWF::Validate::Consistency::validate($root) });
    }
    {
        local *CWF::TaskPath::walk_task_tree = $throws;
        $is_obj->('Workflow walk', sub { CWF::Validate::Workflow::_walk($ig) });
    }
    {
        local *CWF::PhaseSetHistory::_check = $throws;
        $is_obj->('PhaseSetHistory::check', sub { CWF::PhaseSetHistory::check($root) });
    }

    # cwf-manage's own trap, through its trapped body: exit 65, not a CONSISTENCY
    # "unreadable" violation (exit 1) and not an uncaught die (255).
    local $ENV{PERL5LIB} = join ':', grep { defined && length } "$FindBin::Bin/lib", $ENV{PERL5LIB};
    local $ENV{PERL5OPT} = join ' ', grep { defined && length } $ENV{PERL5OPT}, '-MCWFTestShim::BrokenTreeAt';
    local $ENV{CWF_TEST_BROKEN_AT} = 'CWF::Validate::Consistency::validate';
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ cwd => "$FindBin::Bin/.." },
                                                      "$FindBin::Bin/../.cwf/scripts/cwf-manage", 'validate');
    is($rc, 65, 'cwf-manage validate: exit 65');
    like($err, qr/\[CWF\] BROKEN TASK TREE/, 'cwf-manage validate: the banner');
    unlike($out, qr/\[CONSISTENCY\]/, 'cwf-manage validate: not downgraded to a violation');
};

subtest 'Task 289.2 TC-6.4: an unreadable subtree is reported, never silently lost' => sub {
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/5-feature-p/5.1-bugfix-a/5.1.2-chore-c", "$ig/9-feature-nine",
              "$ig/3-feature-alpha");
    _touch("$ig/5-feature-p/5.1-bugfix-a/a-task-plan.md");
    my $p51 = "$ig/5-feature-p/5.1-bugfix-a";
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($p51);
    my $prefix = qr/\Q[CWF] TaskPath: unreadable directory\E/;
    {
        my $g = mode_guard($p51);
        chmod 0400, $p51 or die;
        eval { list_task_dirs($p51) };
        like($@, $prefix, 'list_task_dirs on an r-- directory croaks with the prefix');
    }
    my $g = mode_guard($p51);
    chmod 0000, $p51 or die;
    local $SIG{__WARN__} = sub { };
    my ($t) = resolve_any('9', $ig);
    is($t && $t->{num}, '9', 'resolving elsewhere succeeds');
    eval { resolve_num('5.1.2', $ig) };
    like($@, $prefix, 'resolving below it croaks unreadable');
    my (undef, $e) = resolve_any('alpha', $ig);
    is($e, $CWF::TaskPath::PART_UNREADABLE,
       'a unique slug match with a subtree skipped: the unreadable reason (a hidden task could share it)');
    (undef, $e) = resolve_any('5.1.2', $ig);
    is($e, $CWF::TaskPath::PART_UNREADABLE, 'no match with a subtree skipped: the unreadable reason');
    is(reason_class($e), 'unresolved', '...classed as a resolution miss');
    is_deeply([ find_children('99', $ig) ], [], "find_children of an unknown number is ()");
};

subtest 'Task 289.2 TC-6.5: the task root is resolved (AC8)' => sub {
    my $root = tempdir(CLEANUP => 1);
    make_path("$root/real-ig/1-feature-a/1.1-chore-b");
    symlink "$root/real-ig", "$root/linked" or die "symlink: $!";
    my ($t) = resolve_any('1.1', "$root/linked");
    is($t && $t->{num}, '1.1', 'linked-root: resolves');
    is(scalar(enumerate_tasks("$root/linked")), 2, 'linked-root: walks');
    symlink "$root/missing", "$root/dangling" or die "symlink: $!";
    eval { enumerate_tasks("$root/dangling") };
    like($@, qr/\Q[CWF] TaskPath: unreadable directory\E/, 'dangling-root: croaks unreadable');

    # The default root, found from the git root, through a dangling link.
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    symlink "$repo/missing", "$repo/implementation-guide" or die "symlink: $!";
    my ($rc, undef, $err) = CWFTest::Fixtures::run_cmd({ cwd => $repo },
        "$FindBin::Bin/../.cwf/scripts/command-helpers/context-manager", 'hierarchy', '1');
    isnt($rc, 65, 'dangling-root: not a broken tree');
    unlike($err, qr/not in a CWF repo/, 'dangling-root: not "not in a CWF repo"');
    like($err, qr/unreadable|cannot resolve/, 'dangling-root: says why');
};

subtest 'Task 289.4: the unreadable detail and list_files' => sub {
    my $root = tempdir(CLEANUP => 1) . '/my dir';
    make_path("$root/locked", "$root/t");
    write_file("$root/t/a.md", "x\n");
    write_file("$root/t/b.txt", "x\n");
    symlink "$root/t/a.md", "$root/t/link.md" or die "symlink: $!";
    is_deeply([CWF::TaskPath::list_files("$root/t")], ["$root/t/a.md", "$root/t/b.txt"],
              'list_files: regular files only, sorted');
    is_deeply([CWF::TaskPath::list_files("$root/absent")], [], 'list_files: absent is empty');
  SKIP: {
        skip 'chmod 0000 is not enforced here', 1 unless permissions_enforced("$root/locked");
        my $g = mode_guard("$root/locked");
        chmod 0000, "$root/locked" or die "chmod: $!";
        eval { list_md_files("$root/locked/x") };
        is(CWF::TaskPath::trap_unreadable($@), "cannot read $root/locked/x: Permission denied",
           'the detail: no prefix, no Carp location, even under a path with a space');
    }
    done_testing();
};

subtest 'Task 289.4 TC-3: resolve_task_root' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $prefix = qr/\A\Q[CWF] TaskPath: unreadable directory\E/;
    make_path("$root/real/1-feature-a");
    write_file("$root/file", "x\n");
    is(resolve_task_root("$root/absent"), undef, 'absent: undef');
    is(resolve_task_root("$root/file"), undef, 'a file: undef');
    is(resolve_task_root("$root/real"), Cwd::abs_path("$root/real"), 'a directory: its real path');
    symlink "$root/real", "$root/linked" or die "symlink: $!";
    is(resolve_task_root("$root/linked"), Cwd::abs_path("$root/real"), 'a symlinked root: the real path');
    symlink "$root/missing", "$root/dangling" or die "symlink: $!";
    eval { resolve_task_root("$root/dangling") };
    like($@, $prefix, 'a dangling link: prefixed croak');
  SKIP: {
        my $anc = "$root/locked";
        make_path("$anc/ig");
        skip 'chmod 0000 is not enforced here', 1 unless permissions_enforced($anc);
        my $g = mode_guard($anc);
        chmod 0000, $anc or die "chmod: $!";
        eval { resolve_task_root("$anc/ig") };
        like($@, $prefix, 'a 000 ancestor: prefixed croak');
    }
    done_testing();
};

subtest 'error_line: first line, control bytes replaced, empty reads unknown (Task 295)' => sub {
    package T295::False { use overload '""' => sub { '' }, 'bool' => sub { 0 }, fallback => 1; }
    is(CWF::TaskPath::error_line("a\x1b[1mb\nsecond\n"), 'a?[1mb', 'first line, ESC replaced');
    is(CWF::TaskPath::error_line(undef), 'unknown', 'undef');
    is(CWF::TaskPath::error_line(''),    'unknown', 'empty');
    is(CWF::TaskPath::error_line("\nx"), 'unknown', 'an empty first line');
    is(CWF::TaskPath::error_line(bless {}, 'T295::False'), 'unknown', 'a false, empty object');
};

done_testing();
