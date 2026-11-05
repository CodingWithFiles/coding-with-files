#!/usr/bin/env perl
#
# t/task-workflow-delete-stack.t - Task 283.2, TC-E (FR5): deleting a task needs
# it on top of the task stack and pops it; delete's own detach leaves the stack
# to delete; an interrupted delete completes when rerun.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd);

CWFTest::Fixtures::tap_utf8();

my $DELETE = "$FindBin::Bin/../.cwf/scripts/command-helpers/task-workflow.d/delete";
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

sub git { my ($repo, @a) = @_; my ($x, $o, $e) = run_cmd({ chdir => $repo }, 'git', @a); die "git @a: $e" if $x; chomp $o; return $o }
sub lines { join '', map { "$_\n" } @_ }

# A repo on main with task 6 and its subtask 6.1, checked out on 6.1's branch,
# and a post-checkout hook that records the CWF_STACK_OP it was run with.
sub fixture {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    git($repo, 'branch', '-M', 'main');
    write_file("$repo/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\nhook.log\n");
    make_path("$repo/.cwf");
    # The task tree is on main, as /cwf-init commits it (delete checks it, Task 284).
    write_file("$repo/implementation-guide/cwf-project.json", "{}\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'ignore');
    my $base = git($repo, 'rev-parse', 'HEAD');
    git($repo, 'checkout', '-q', '-b', 'chore/6.1-child');
    my (undef, $child) = create_task_chain("$repo/implementation-guide",
                                           '6-chore-parent', '6.1-chore-child');
    write_file("$child/a-task-plan.md",
               read_file("$child/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'Task 6.1: Complete task plan phase');
    write_file("$repo/.git/hooks/post-checkout",
               qq{#!/bin/sh\necho "op=\$CWF_STACK_OP" >> "$repo/hook.log"\n}, 0700);
    return ($repo, $child);
}
sub stack     { write_file("$_[0]/.cwf/task-stack", lines(@_[1 .. $#_])) }
sub stack_now { read_file("$_[0]/.cwf/task-stack") // '' }
sub delete_task { my ($repo, @a) = @_; return run_cmd({ chdir => $repo }, $DELETE, @a) }

my @CHAIN = qw(6-chore-parent 6.1-chore-child);

subtest 'E1: deleting the top from its own branch pops it' => sub {
    my ($repo, $child) = fixture() or plan skip_all => 'git unavailable';
    stack($repo, @CHAIN);
    my ($rc, undef, $err) = delete_task($repo, '6.1');
    is($rc, 0, 'deleted') or diag $err;
    ok(!-d $child, 'nothing left of the task');
    is(stack_now($repo), lines('6-chore-parent', 'DETACHED'),
       'the parent, then DETACHED, since delete leaves HEAD detached');
    is(read_file("$repo/hook.log"), "op=1\n", 'the detach ran with CWF_STACK_OP set');
};

subtest 'E2: a task not on top, or absent, is refused and nothing deleted' => sub {
    for my $case ([ 'not the top', ['6-chore-parent'] ], [ 'absent', [] ]) {
        my ($what, $content) = @$case;
        my ($repo, $child) = fixture() or plan skip_all => 'git unavailable';
        stack($repo, @$content);
        my ($rc, undef, $err) = delete_task($repo, '6.1');
        is($rc, 1, "$what: refused");
        like($err, qr/6\.1 is not the top of the task stack/, "$what: saying why");
        ok(-d $child, "$what: nothing deleted");
        my (undef, $head) = run_cmd({ chdir => $repo }, 'git', 'symbolic-ref', '-q', '--short', 'HEAD');
        is($head, "chore/6.1-child\n", "$what: HEAD not moved");
    }
};

subtest 'E3: interrupted after the directory went, before the pop: the rerun completes' => sub {
    my ($repo, $child) = fixture() or plan skip_all => 'git unavailable';
    stack($repo, @CHAIN);
    git($repo, 'checkout', '-q', '--detach');
    git($repo, 'branch', '-D', 'chore/6.1-child');
    remove_tree($child);
    my ($rc, undef, $err) = delete_task($repo, '6.1-chore-child');
    is($rc, 0, 'the rerun completes') or diag $err;
    is(stack_now($repo), lines('6-chore-parent', 'DETACHED'), 'popped, HEAD detached');
};

subtest 'E4: an unreadable stack on the rerun path: the resolve error, not a crash' => sub {
    my ($repo) = fixture() or plan skip_all => 'git unavailable';
    unlink "$repo/.cwf/task-stack";
    symlink "$repo/elsewhere", "$repo/.cwf/task-stack" or die;
    my ($rc, undef, $err) = delete_task($repo, '6.9');
    is($rc, 1, 'refused as an unknown task');
    like($err, qr/no task matches/, '...saying so');
};

subtest 'E5: a failed pop is one line with one prefix' => sub {
    my ($repo, $child) = fixture() or plan skip_all => 'git unavailable';
    stack($repo, @CHAIN);
    git($repo, 'checkout', '-q', '--detach');
    git($repo, 'branch', '-D', 'chore/6.1-child');
    remove_tree($child);
    symlink "$repo/elsewhere", "$repo/.cwf/task-stack.lock" or die;
    my ($rc, undef, $err) = delete_task($repo, '6.1-chore-child');
    is($rc, 2, 'partial');
    like($err, qr/\A\[CWF\] WARNING: task stack: cannot open the lock [^\n]*; rerun to complete cleanup\n\z/,
         'one line, one prefix');
};

done_testing();
