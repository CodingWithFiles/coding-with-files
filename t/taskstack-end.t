#!/usr/bin/env perl
#
# t/taskstack-end.t - Task 283.2, TC-C (FR4): the status write that ends a task
# pops it, through both writers, cwf-set-status and cwf-checkpoint-commit.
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
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd);
use CWF::TaskState qw(status_get status_set);

CWFTest::Fixtures::tap_utf8();

my $BIN = "$FindBin::Bin/../.cwf/scripts/command-helpers";
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $REPO = create_git_repo(tempdir(CLEANUP => 1)) or plan skip_all => 'git unavailable';
write_file("$REPO/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
make_path("$REPO/.cwf", "$REPO/implementation-guide");
write_file("$REPO/implementation-guide/cwf-project.json", "{}\n");
my ($PARENT, $CHILD) = create_task_chain("$REPO/implementation-guide",
                                         '5-chore-parent', '5.1-chore-child');
my @FILES = sort glob("$CHILD/*.md");
my $LAST  = $FILES[-1];
system('git', '-C', $REPO, 'add', '-A') == 0 or die;
system('git', '-C', $REPO, 'commit', '-q', '-m', 'tasks') == 0 or die;
system('git', '-C', $REPO, 'checkout', '-q', '-b', 'chore/5.1-child') == 0 or die;

my @CHAIN = qw(5-chore-parent 5.1-chore-child);
sub stack     { write_file("$REPO/.cwf/task-stack", join '', map { "$_\n" } @_) }
sub stack_now { read_file("$REPO/.cwf/task-stack") // '' }
sub lines     { join '', map { "$_\n" } @_ }
sub set_status { return run_cmd({ chdir => $REPO }, "$BIN/cwf-set-status", @_) }

# Every phase of the child Finished but the last, which is $last_status.
sub reset_child {
    my ($last_status) = @_;
    status_set($_, 'Finished') for @FILES[0 .. $#FILES - 1];
    status_set($LAST, $last_status // 'In Progress');
}

subtest 'C1: ending the top pops it, its parent on top' => sub {
    reset_child();
    stack(@CHAIN);
    my ($rc, undef, $err) = set_status($LAST, 'Finished');
    is($rc, 0, 'status written') or diag $err;
    is(stack_now(), lines('5-chore-parent'), 'popped');
};

subtest 'C2: ending a task that is not the top, or absent, is refused' => sub {
    for my $case ([ 'not the top', lines('5-chore-parent') ], [ 'absent', '' ]) {
        my ($what, $content) = @$case;
        reset_child();
        write_file("$REPO/.cwf/task-stack", $content);
        my ($rc, undef, $err) = set_status($LAST, 'Finished');
        isnt($rc, 0, "$what: refused");
        like($err, qr/5\.1 is not the top of the task stack/, "$what: saying why");
        is(status_get($LAST), 'In Progress', "$what: status unchanged");
        is(stack_now(), $content, "$what: stack unchanged");
    }
};

subtest 'C7: in a linked worktree, ending the top pops that worktree\'s stack' => sub {
    reset_child();
    stack(@CHAIN);
    my $wt = tempdir(CLEANUP => 1) . '/wt';
    system('git', '-C', $REPO, 'worktree', 'add', '-q', '--detach', $wt) == 0 or die;
    (my $child = $CHILD) =~ s/\A\Q$REPO\E/$wt/;
    my @files = sort glob("$child/*.md");
    status_set($_, 'Finished') for @files[0 .. $#files - 1];
    write_file("$wt/.cwf/task-stack", lines(@CHAIN, 'DETACHED'));
    my ($rc, undef, $err) = run_cmd({ chdir => $wt }, "$BIN/cwf-set-status", $files[-1], 'Finished');
    is($rc, 0, 'status written') or diag $err;
    is(read_file("$wt/.cwf/task-stack"), lines('5-chore-parent', 'DETACHED'), 'the worktree\'s stack popped');
    is(stack_now(), lines(@CHAIN), 'the main tree\'s stack untouched');
};

subtest 'C3: status written, pop interrupted: the rerun pops' => sub {
    reset_child('Finished');
    stack(@CHAIN);
    my ($rc, undef, $err) = set_status($LAST, 'Finished');
    is($rc, 0, 'rerun succeeds') or diag $err;
    is(stack_now(), lines('5-chore-parent'), 'popped');
};

subtest 'C4: ended and absent: no stack change, no error' => sub {
    reset_child('Finished');
    stack('5-chore-parent');
    my ($rc) = set_status($LAST, 'Finished');
    is($rc, 0, 'no error');
    is(stack_now(), lines('5-chore-parent'), 'no change');
};

subtest 'C5: a write that does not end the task changes nothing' => sub {
    reset_child();
    status_set($FILES[0], 'In Progress');
    stack(@CHAIN);
    my ($rc) = set_status($FILES[0], 'Finished');
    is($rc, 0, 'written');
    is(stack_now(), lines(@CHAIN), 'no change');
};

subtest 'C6: Cancelled ends the task the same way' => sub {
    reset_child();
    stack(@CHAIN);
    my ($rc, undef, $err) = set_status($LAST, 'Cancelled');
    is($rc, 0, 'written') or diag $err;
    is(stack_now(), lines('5-chore-parent'), 'popped');
};

subtest 'C1/C2 through cwf-checkpoint-commit' => sub {
    (my $letter = (split m{/}, $LAST)[-1]) =~ s/-.*//s;
    reset_child();
    stack('5-chore-parent');
    my ($rc, undef, $err) = run_cmd({ chdir => $REPO }, "$BIN/cwf-checkpoint-commit",
                                    '5.1', $letter, 'why', '--co-developed-by=Test Model test-model');
    isnt($rc, 0, 'not the top: refused');
    like($err, qr/not the top of the task stack/, '...saying why');
    is(status_get($LAST), 'In Progress', '...status unchanged');

    stack(@CHAIN);
    ($rc, undef, $err) = run_cmd({ chdir => $REPO }, "$BIN/cwf-checkpoint-commit",
                                 '5.1', $letter, 'why', '--co-developed-by=Test Model test-model');
    is($rc, 0, 'on top: closed') or diag $err;
    is(stack_now(), lines('5-chore-parent'), '...and popped');
    is(status_get($LAST), 'Finished', '...status written');
};

# Task 317 TC-2.8: a hook refusing the commit after the write that popped the
# task puts the status and the task back.
subtest 'C8: a refused checkpoint commit pushes the ended task back' => sub {
    (my $letter = (split m{/}, $LAST)[-1]) =~ s/-.*//s;
    reset_child();
    stack(@CHAIN);
    # C7 closed this phase; reword its checkpoint commit so this close is the first
    # (a second is refused as already closed, Task 327).
    system('git', '-C', $REPO, 'commit', '-q', '--amend', '--allow-empty', '-m', 'reopened for C8') == 0 or die;
    my $hooks = tempdir(CLEANUP => 1);
    write_file("$hooks/commit-msg", "#!/bin/sh\necho refused by policy >&2\nexit 1\n");
    chmod 0700, "$hooks/commit-msg";
    system('git', '-C', $REPO, 'config', 'core.hooksPath', $hooks) == 0 or die;
    my ($rc, undef, $err) = run_cmd({ chdir => $REPO }, "$BIN/cwf-checkpoint-commit",
                                    '5.1', $letter, 'why', '--co-developed-by=Test Model test-model');
    system('git', '-C', $REPO, 'config', '--unset', 'core.hooksPath') == 0 or die;
    is($rc, 1, 'refused: exit 1') or diag $err;
    is(status_get($LAST), 'In Progress', '...status restored');
    is(stack_now(), lines(@CHAIN), '...and the task is back on the stack');
};

# Task 327 c- D3: a phase already Finished on disk closes with an empty checkpoint
# commit; a second close is refused before anything is written.
subtest 'D3: an empty close, then a second close refused' => sub {
    reset_child();
    stack(@CHAIN);
    my ($file) = $FILES[0] =~ m{([^/]+)\z};
    my ($letter) = $file =~ /\A([a-j])-/;
    system('git', '-C', $REPO, 'add', '-A') == 0 or die;
    system('git', '-C', $REPO, 'commit', '-q', '-m', 'statuses') == 0 or die;
    my @close = ("$BIN/cwf-checkpoint-commit", '5.1', $letter, 'why', '--co-developed-by=Test Model test-model');
    my ($rc, undef, $err) = run_cmd({ chdir => $REPO }, @close);
    is($rc, 0, 'nothing to stage: closed') or diag $err;
    my (undef, $tree) = run_cmd({ chdir => $REPO }, 'git', 'diff', '--name-only', 'HEAD^', 'HEAD');
    is($tree, '', '...by an empty commit');
    my (undef, $head) = run_cmd({ chdir => $REPO }, 'git', 'rev-parse', 'HEAD');
    ($rc, undef, $err) = run_cmd({ chdir => $REPO }, @close);
    is($rc, 4, 'a second close: exit 4');
    like($err, qr/'\Q$letter\E' is already closed by [0-9a-f]{7}\n  route: commit any later edit/, '...naming the commit');
    my (undef, $after) = run_cmd({ chdir => $REPO }, 'git', 'rev-parse', 'HEAD');
    is($after, $head, '...and nothing written');

    # A hook rewriting the subject would leave the phase unclosed for ever: stop.
    system('git', '-C', $REPO, 'commit', '-q', '--amend', '--allow-empty', '-m', 'reopened') == 0 or die;
    my $hooks = tempdir(CLEANUP => 1);
    write_file("$hooks/commit-msg", "#!/bin/sh\nexec perl -pi -e 's/^/[ABC-1] / if \$. == 1' \"\$1\"\n");
    chmod 0700, "$hooks/commit-msg";
    system('git', '-C', $REPO, 'config', 'core.hooksPath', $hooks) == 0 or die;
    ($rc, undef, $err) = run_cmd({ chdir => $REPO }, @close);
    system('git', '-C', $REPO, 'config', '--unset', 'core.hooksPath') == 0 or die;
    is($rc, 1, 'a rewritten subject: exit 1');
    like($err, qr/not the checkpoint subject/, '...naming why');
};

done_testing();
