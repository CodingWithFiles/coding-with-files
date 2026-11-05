#!/usr/bin/env perl
#
# t/task-workflow-delete-merged.t - Task 284: the already-merged check (Check 8)
# deletes a task with no commits, and still refuses a merged task or one it cannot
# judge. TC numbers are e-testing-plan.md's.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Copy qw(move);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd);

CWFTest::Fixtures::tap_utf8();

my $DELETE = "$FindBin::Bin/../.cwf/scripts/command-helpers/task-workflow.d/delete";
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $TASK   = '7-chore-thing';
my $BRANCH = 'chore/7-thing';

sub git { my ($repo, @a) = @_; my ($x, $o, $e) = run_cmd({ chdir => $repo }, 'git', @a); die "git @a: $e" if $x; chomp $o; return $o }

# A repo on main with one commit, checked out on the task's branch, the task
# directory untracked (as task-workflow create leaves it) and on the task stack.
# Returns ($repo, $task_dir, $base_sha).
sub fixture {
    my (%o) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    git($repo, 'branch', '-M', 'main');
    write_file("$repo/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
    make_path("$repo/.cwf");
    # The task tree is on main from the start, as /cwf-init commits it.
    write_file("$repo/implementation-guide/cwf-project.json", "{}\n")
        unless $o{outside_guide} || $o{no_tree_commit};
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'base');
    my $base = git($repo, 'rev-parse', 'HEAD');
    git($repo, 'checkout', '-q', '-b', $BRANCH);
    my $guide = "$repo/implementation-guide";
    if ($o{outside_guide}) {
        $guide = tempdir(CLEANUP => 1);
        symlink($guide, "$repo/implementation-guide") or die "symlink: $!";
    }
    my ($dir) = create_task_chain($guide, $TASK);
    write_file("$dir/a-task-plan.md",
               read_file("$dir/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    write_file("$repo/.cwf/task-stack", "$TASK\n");
    return ($repo, $dir, $base);
}

# Commit the task directory on its branch and fast-forward main to it.
sub merge_task {
    my ($repo) = @_;
    git($repo, 'add', 'implementation-guide');
    git($repo, 'commit', '-q', '-m', 'Task 7: Complete task plan phase');
    my $sha = git($repo, 'rev-parse', 'HEAD');
    git($repo, 'branch', '-f', 'main', $sha);
    return $sha;
}

# A non-checkpoint commit on the task branch that does not touch the task dir.
sub work_commit {
    my ($repo) = @_;
    write_file("$repo/work.txt", "work\n");
    git($repo, 'add', 'work.txt');
    git($repo, 'commit', '-q', '-m', 'real work');
    return git($repo, 'rev-parse', 'HEAD');
}

# A further commit on main, leaving HEAD on the task branch.
sub advance_main {
    my ($repo) = @_;
    git($repo, 'checkout', '-q', 'main');
    write_file("$repo/later.txt", "later\n");
    git($repo, 'add', 'later.txt');
    git($repo, 'commit', '-q', '-m', 'later');
    my $tip = git($repo, 'rev-parse', 'HEAD');
    git($repo, 'checkout', '-q', $BRANCH);
    return $tip;
}

sub delete_task { my ($cwd, @a) = @_; return run_cmd({ chdir => $cwd }, $DELETE, '7', @a) }

sub branch_there {
    my ($repo, $b) = @_;
    my ($x) = run_cmd({ chdir => $repo }, 'git', 'show-ref', '--verify', '--quiet', "refs/heads/$b");
    return $x == 0;
}

sub refused_intact {
    my ($what, $repo, $dir, $rc, $err, $like) = @_;
    is($rc, 1, "$what: refused") or diag $err;
    like($err, $like, "$what: saying why");
    ok(-d $dir, "$what: directory kept");
    ok(branch_there($repo, $BRANCH), "$what: branch kept");
}

# --- FR1: a task with no commits is deletable ------------------------------

subtest 'TC-1: no commits, branch on main\'s tip: deleted' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my ($rc, undef, $err) = delete_task($repo);
    is($rc, 0, 'deleted') or diag $err;
    ok(!-d $dir, 'directory gone');
    ok(!branch_there($repo, $BRANCH), 'branch gone');
    unlike(read_file("$repo/.cwf/task-stack") // '', qr/\Q$TASK\E/, 'stack entry gone');
};

subtest 'TC-2: no commits, main moved past the branch point: deleted' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    advance_main($repo);
    my ($rc, undef, $err) = delete_task($repo);
    is($rc, 0, 'deleted') or diag $err;
    ok(!-d $dir, 'directory gone');
    ok(!branch_there($repo, $BRANCH), 'branch gone');
};

# --- FR2 / FR4: a merged task is refused, naming its own commit -------------

subtest 'TC-3: fast-forwarded merge: refused, with and without --force' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $sha = merge_task($repo);
    for my $args ([], ['--force']) {
        my ($rc, undef, $err) = delete_task($repo, @$args);
        refused_intact("@$args" || 'plain', $repo, $dir, $rc, $err,
                       qr/already merged to main \(commit \Q$sha\E\)/);
    }
};

subtest 'TC-4: main moved on past the merged task: its own commit is cited' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $sha = merge_task($repo);
    my $tip = advance_main($repo);
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('moved on', $repo, $dir, $rc, $err, qr/already merged to main \(commit \Q$sha\E\)/);
    unlike($err, qr/\Q$tip\E/, 'main\'s tip is not cited');
};

# --- FR3: editable content cannot unlock a merged task -----------------------

subtest 'TC-5: baseline edited to the branch tip: still refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $sha = merge_task($repo);
    my $plan = read_file("$dir/a-task-plan.md");
    $plan =~ s/(\*\*Baseline Commit\*\*: )[0-9a-f]{40}/$1$sha/;
    write_file("$dir/a-task-plan.md", $plan);
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('forged baseline', $repo, $dir, $rc, $err, qr/already merged to main/);
};

# --- FR5: cannot tell refuses ------------------------------------------------

sub set_baseline {
    my ($dir, $value) = @_;
    my $plan = read_file("$dir/a-task-plan.md");
    $plan =~ s/^- \*\*Baseline Commit\*\*: .*\n//m;
    $plan .= "- **Baseline Commit**: $value\n" if defined $value;
    write_file("$dir/a-task-plan.md", $plan);
}

subtest 'TC-6: baseline missing or malformed: refused' => sub {
    for my $case ([ 'missing', undef ], [ 'malformed', 'xyz' ]) {
        my ($what, $value) = @$case;
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        work_commit($repo);
        set_baseline($dir, $value);
        my ($rc, undef, $err) = delete_task($repo);
        refused_intact($what, $repo, $dir, $rc, $err, qr/baseline commit not recorded or malformed/);
    }
};

subtest 'TC-7: baseline well-formed but unreachable: refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    work_commit($repo);
    set_baseline($dir, 'deadbeef' x 5);
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('unreachable', $repo, $dir, $rc, $err, qr/not reachable in this repo/);
};

subtest 'TC-8: no refs/heads/main: refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    git($repo, 'branch', '-m', 'main', 'trunk');
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('no main', $repo, $dir, $rc, $err,
                   qr/there is no branch 'main'; the trunk is versioning\.main_branch/);
};

subtest 'TC-9: Check 9\'s read fails: refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $tip = work_commit($repo);
    my $obj = "$repo/.git/objects/" . substr($tip, 0, 2) . '/' . substr($tip, 2);
    ok(-f $obj, 'the tip is a loose object') or return;
    move($obj, "$obj.gone") or die "move: $!";
    my ($rc, undef, $err) = delete_task($repo);
    is($rc, 1, 'refused') or diag $err;
    like($err, qr/cannot list the task branch's commits since its baseline \(git log exited \d+\)/,
         'as Check 9\'s cannot-tell refusal');
    ok(-d $dir, 'directory kept');
    # The ref file, not show-ref: show-ref rejects a ref whose object is gone,
    # which is the state this case builds on purpose.
    ok(-f "$repo/.git/refs/heads/$BRANCH", 'branch kept');
};

# --- Reference and path hardening --------------------------------------------

subtest 'TC-10: a tag named main on an older commit: still refused' => sub {
    my ($repo, $dir, $base) = fixture() or plan skip_all => 'git unavailable';
    merge_task($repo);
    git($repo, 'tag', 'main', $base);
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('tag main', $repo, $dir, $rc, $err, qr/already merged to main/);
};

subtest 'TC-11: a tag named after the task branch at its baseline: work still protected' => sub {
    my ($repo, $dir, $base) = fixture() or plan skip_all => 'git unavailable';
    work_commit($repo);
    git($repo, 'tag', $BRANCH, $base);
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('tag branch', $repo, $dir, $rc, $err, qr/non-checkpoint commit\(s\) that would be lost/);
};

subtest 'TC-12: cwd reached through a symlink: merged task still refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    merge_task($repo);
    my $link = tempdir(CLEANUP => 1) . '/via';
    symlink($repo, $link) or die "symlink: $!";
    my ($rc, undef, $err) = delete_task($link);
    refused_intact('via symlink', $repo, $dir, $rc, $err, qr/already merged to main/);
};

subtest 'TC-13: task directory outside the repository top: refused' => sub {
    my ($repo, $dir) = fixture(outside_guide => 1) or plan skip_all => 'git unavailable';
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('outside', $repo, $dir, $rc, $err,
                   qr/cannot determine whether task 7 is merged to the trunk \(task directory is not inside the repository\)/);
};

subtest 'TC-14: GIT_DIR exported, run from a subdirectory: merged task still refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    merge_task($repo);
    git($repo, 'checkout', '-q', 'main');   # so Check 7 cannot be what refuses
    my ($rc, undef, $err) = do { local $ENV{GIT_DIR} = "$repo/.git";
                                 delete_task("$repo/implementation-guide") };
    refused_intact('GIT_DIR', $repo, $dir, $rc, $err, qr/cannot delete with GIT_DIR set/);
};

subtest 'TC-17: GIT_WORK_TREE redirected, stack at the redirected top: still refused' => sub {
    for my $case ([ 'at the task tree', 'implementation-guide' ], [ 'above the top', '..' ]) {
        my ($what, $sub) = @$case;
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        merge_task($repo);
        git($repo, 'checkout', '-q', 'main');
        my $top = "$repo/$sub";
        make_path("$top/.cwf");
        write_file("$top/.cwf/task-stack", "$TASK\n");   # so Check 10 cannot be what refuses
        my ($rc, undef, $err) = do { local $ENV{GIT_WORK_TREE} = $top; delete_task($repo) };
        refused_intact($what, $repo, $dir, $rc, $err, qr/cannot delete with GIT_WORK_TREE set/);
    }
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my ($rc, undef, $err) = do { local $ENV{GIT_COMMON_DIR} = "$repo/.git"; delete_task($repo) };
    refused_intact('GIT_COMMON_DIR', $repo, $dir, $rc, $err, qr/cannot delete with GIT_COMMON_DIR set/);
};

# --- The positive control, config shape, and layouts --------------------------

subtest 'TC-19: core.worktree below the repository, set before the merge: refused' => sub {
    my $p = tempdir(CLEANUP => 1);
    my ($x) = run_cmd({ chdir => $p }, 'git', 'init', '-q', '-b', 'main');
    plan skip_all => 'git unavailable' if $x;
    git($p, 'config', 'user.email', 't@example.com');
    git($p, 'config', 'user.name', 'T');
    git($p, 'config', 'core.worktree', "$p/sub");
    my $sub = "$p/sub";
    write_file("$sub/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
    write_file("$sub/implementation-guide/cwf-project.json", "{}\n");
    git($sub, 'add', '-A');
    git($sub, 'commit', '-q', '-m', 'base');
    my $base = git($sub, 'rev-parse', 'HEAD');
    git($sub, 'checkout', '-q', '-b', $BRANCH);
    my ($dir) = create_task_chain("$sub/implementation-guide", $TASK);
    write_file("$dir/a-task-plan.md", read_file("$dir/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    write_file("$sub/.cwf/task-stack", "$TASK\n");
    git($sub, 'add', 'implementation-guide');
    git($sub, 'commit', '-q', '-m', 'Task 7: Complete task plan phase');
    git($sub, 'branch', '-f', 'main', git($sub, 'rev-parse', 'HEAD'));
    git($sub, 'checkout', '-q', 'main');
    my ($rc, undef, $err) = delete_task($sub);
    refused_intact('core.worktree below', $p, $dir, $rc, $err,
                   qr/git does not see the task tree 'sub\/implementation-guide' on main/);
};

subtest 'TC-20: the task tree was never committed to the trunk: refused' => sub {
    my ($repo, $dir) = fixture(no_tree_commit => 1) or plan skip_all => 'git unavailable';
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('no tree on main', $repo, $dir, $rc, $err,
                   qr/git does not see the task tree 'implementation-guide' on main; commit it there/);
};

subtest 'TC-21: a malformed project config refuses' => sub {
    for my $case (
        [ 'not JSON',          "{nope\n",                          qr/cannot parse \S+cwf-project\.json: / ],
        [ 'null',              "null\n",                           qr/is not a JSON object/ ],
        [ 'not an object',     "[1]\n",                            qr/is not a JSON object/ ],
        [ 'versioning scalar', qq({"versioning":"x"}\n),           qr/versioning is not an object/ ],
        [ 'main_branch array', qq({"versioning":{"main_branch":[1]}}\n), qr/versioning\.main_branch is not a string/ ],
        [ 'invalid name',      qq({"versioning":{"main_branch":"a..b"}}\n),
                               qr/versioning\.main_branch 'a\.\.b' is not a valid branch name/ ],
    ) {
        my ($what, $json, $like) = @$case;
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        write_file("$repo/implementation-guide/cwf-project.json", $json);
        my ($rc, undef, $err) = delete_task($repo);
        refused_intact($what, $repo, $dir, $rc, $err, $like);
    }
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    unlink "$repo/implementation-guide/cwf-project.json";
    symlink "$repo/nowhere.json", "$repo/implementation-guide/cwf-project.json" or die "symlink: $!";
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('dangling config link', $repo, $dir, $rc, $err, qr/cannot open \S+cwf-project\.json/);
};

subtest 'TC-23: a merged task whose directory is a symlink: refused' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $store = "$repo/implementation-guide/zz-store";
    move($dir, $store) or die "move: $!";
    symlink('zz-store', $dir) or die "symlink: $!";
    write_file("$repo/.gitignore", read_file("$repo/.gitignore") . "implementation-guide/zz-store/\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'Task 7: Complete task plan phase');
    git($repo, 'branch', '-f', 'main', git($repo, 'rev-parse', 'HEAD'));
    git($repo, 'checkout', '-q', 'main');
    my ($rc, undef, $err) = delete_task($repo);
    # A symlink named like a task is a broken tree since Task 289.2.
    is($rc, 65, 'refused, as a broken tree') or diag $err;
    like($err, qr/task-shaped-link: [^\n]*7-chore-thing/, 'saying why');
    ok(-l $dir && -d $store, 'link and target kept');
    ok(branch_there($repo, $BRANCH), 'branch kept');
};

subtest 'TC-24: a nested task tree names its own trunk' => sub {
    my $p = tempdir(CLEANUP => 1);
    my ($x) = run_cmd({ chdir => $p }, 'git', 'init', '-q', '-b', 'main');
    plan skip_all => 'git unavailable' if $x;
    git($p, 'config', 'user.email', 't@example.com');
    git($p, 'config', 'user.name', 'T');
    my $sub = "$p/sub";
    write_file("$p/.gitignore", "sub/.cwf/\n");
    write_file("$sub/implementation-guide/cwf-project.json",
               qq({"versioning":{"major_minor":"v1.0","main_branch":"trunk"}}\n));
    git($p, 'add', '-A');
    git($p, 'commit', '-q', '-m', 'base');                 # stale main: tree, no task
    my $base = git($p, 'rev-parse', 'HEAD');
    git($p, 'branch', 'trunk');
    git($p, 'checkout', '-q', '-b', $BRANCH);
    my ($dir) = create_task_chain("$sub/implementation-guide", $TASK);
    write_file("$dir/a-task-plan.md", read_file("$dir/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    git($p, 'add', 'sub/implementation-guide');
    git($p, 'commit', '-q', '-m', 'Task 7: Complete task plan phase');
    my $sha = git($p, 'rev-parse', 'HEAD');
    git($p, 'branch', '-f', 'trunk', $sha);
    git($p, 'checkout', '-q', 'trunk');
    write_file("$sub/.cwf/task-stack", "$TASK\n");
    my ($rc, undef, $err) = delete_task($sub);
    is($rc, 1, 'refused') or diag $err;
    like($err, qr/already merged to trunk \(commit \Q$sha\E\)/, 'against the tree\'s own trunk');
    ok(-d $dir, 'directory kept');
};

subtest 'TC-25: a valid but hostile trunk name is escaped in messages' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({"versioning":{"main_branch":"main\\u202eevil"}}\n));
    my ($rc, undef, $err) = delete_task($repo);
    refused_intact('bidi', $repo, $dir, $rc, $err, qr/no branch 'main\\x\{202e\}evil'/);
};

subtest 'TC-22: a separate git dir (common dir not named .git)' => sub {
    for my $merged (0, 1) {
        my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
        my $sha = $merged ? merge_task($repo) : undef;
        git($repo, 'init', '-q', '--separate-git-dir=' . tempdir(CLEANUP => 1) . '/gd');
        # Off the task branch: Check 7 (unchanged here) mistakes the git dir for a
        # second worktree holding it in this layout — BACKLOG.
        git($repo, 'checkout', '-q', 'main');
        my ($rc, undef, $err) = delete_task($repo);
        if ($merged) {
            refused_intact('merged', $repo, $dir, $rc, $err, qr/already merged to main \(commit \Q$sha\E\)/);
        } else {
            is($rc, 0, 'no commits: deleted') or diag $err;
            ok(!-d $dir, 'directory gone');
        }
    }
};

subtest 'TC-18: core.worktree redirected: the merged task is still found' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    my $sha = merge_task($repo);
    git($repo, 'checkout', '-q', 'main');
    git($repo, 'config', 'core.worktree', "$repo/implementation-guide");
    my ($rc, undef, $err) = delete_task($repo);
    git($repo, 'config', '--unset', 'core.worktree');
    refused_intact('core.worktree', $repo, $dir, $rc, $err, qr/already merged to main \(commit \Q$sha\E\)/);
};

subtest 'TC-15: run from a linked worktree: Check 8 judges the main tree\'s task' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    git($repo, 'checkout', '-q', 'main');
    my $wt = tempdir(CLEANUP => 1) . '/wt';
    git($repo, 'worktree', 'add', '-q', $wt, $BRANCH);
    write_file("$wt/.cwf/task-stack", "$TASK\n");
    my ($rc, undef, $err) = delete_task($wt);
    is($rc, 0, 'no commits, from a worktree: deleted') or diag $err;
    ok(!-d $dir, 'the main tree\'s task directory is gone');
    ok(!branch_there($repo, $BRANCH), 'branch gone');

    ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    merge_task($repo);
    git($repo, 'checkout', '-q', 'main');
    $wt = tempdir(CLEANUP => 1) . '/wt';
    git($repo, 'worktree', 'add', '-q', $wt, $BRANCH);
    ($rc, undef, $err) = delete_task($wt);
    refused_intact('merged, from a worktree', $repo, $dir, $rc, $err, qr/already merged to main/);
};

subtest 'TC-16: versioning.main_branch names the trunk' => sub {
    my ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({"versioning":{"major_minor":"v1.0","main_branch":"trunk"}}\n));
    git($repo, 'branch', '-m', 'main', 'trunk');
    my ($rc, undef, $err) = delete_task($repo);
    is($rc, 0, 'no commits, trunk named trunk: deleted') or diag $err;

    ($repo, $dir) = fixture() or plan skip_all => 'git unavailable';
    write_file("$repo/implementation-guide/cwf-project.json",
               qq({"versioning":{"major_minor":"v1.0","main_branch":"trunk"}}\n));
    my $sha = merge_task($repo);
    git($repo, 'branch', '-m', 'main', 'trunk');
    ($rc, undef, $err) = delete_task($repo);
    refused_intact('merged to trunk', $repo, $dir, $rc, $err,
                   qr/already merged to trunk \(commit \Q$sha\E\)/);
};

done_testing();
