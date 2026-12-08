#!/usr/bin/env perl
#
# t/taskstack.t - CWF::TaskStack: the stack rule, its verdicts and its writes
# (Task 283.2, TC-A, A7, TC-F at the module level, and the NFR4/NFR5 cases).
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Cwd qw(getcwd);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd permissions_enforced mode_guard);
use CWF::TaskStack qw(check read_stack push_task pop_task clear_stack sync_head
                      create_allowed end_guard with_lock expected_for_head STACK_FILE LOCK_FILE);

CWFTest::Fixtures::tap_utf8();

my $ORIG = getcwd();
local %ENV = %ENV;
my $TMP = tempdir(CLEANUP => 1);
isolate_git("$TMP/home");

# One repo for the file: a chain 1 > 1.1 > 1.1.1, a second top-level task, a
# task that has ended, and a parent whose only subtask has ended.
my $REPO = create_git_repo($TMP) or plan skip_all => 'git unavailable';
write_file("$REPO/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
my $BASE = "$REPO/implementation-guide";
create_task_chain($BASE, '1-feature-alpha', '1.1-feature-beta', '1.1.1-chore-gamma');
create_task_chain($BASE, '2-bugfix-delta');
create_task_chain($BASE, ['3-feature-done', 'Finished']);
create_task_chain($BASE, '4-feature-parent', ['4.1-chore-over', 'Finished']);
make_path("$REPO/.cwf");
git('add', '-A');
git('commit', '-q', '-m', 'tasks');
chdir $REPO or die "chdir $REPO: $!";
END { chdir $ORIG }

sub git {
    my ($rc, $out, $err) = run_cmd({ chdir => $REPO }, 'git', @_);
    die "git @_: $err" if $rc != 0;
    return $out;
}
sub on_branch { git('checkout', '-q', '-B', $_[0]) }
sub stack     { write_file("$REPO/" . STACK_FILE, $_[0]) }
sub stack_now { read_file("$REPO/" . STACK_FILE) }
sub lines     { join '', map { "$_\n" } @_ }

my @CHAIN = qw(1-feature-alpha 1.1-feature-beta 1.1.1-chore-gamma);

subtest 'A1: every corruption class, named by line and class, never echoed' => sub {
    on_branch('master');
    my @cases = (
        [ lines('1-feature-alpha', '9-feature-nope'),        2, qr/does not name a task/ ],
        [ lines('1-feature-alpha', "x\e[31mred"),            2, qr/does not name a task/ ],
        [ lines('3-feature-done'),                           1, qr/has ended/ ],
        [ lines('1-feature-alpha', '1.1.1-chore-gamma'),     2, qr/missing ancestor/ ],
        [ lines('2-bugfix-delta', @CHAIN[0, 1]),             1, qr/extra line/ ],
        [ lines('1-feature-alpha', @CHAIN[0, 1]),            2, qr/duplicate/ ],
        [ "1-feature-alpha\n\n1.1-feature-beta\n",           2, qr/blank line/ ],
        [ "1-feature-alpha \n",                              1, qr/whitespace/ ],
        [ "1-feature-alpha\r\n",                             1, qr/CRLF/ ],
        [ lines('DETACHED', '1-feature-alpha'),              1, qr/DETACHED below the top/ ],
    );
    for my $c (@cases) {
        my ($content, $n, $class) = @$c;
        stack($content);
        my $v = check();
        is($v->{verdict}, 'corrupt', "corrupt: $class");
        is($v->{line_no}, $n, "...at line $n");
        like($v->{class}, $class, '...with its class');
        like($v->{message}, qr/task-stack sync/, '...naming the repair');
        unlike($v->{message}, qr/\e|nope|red/, '...and no line content');
    }
};

subtest 'A2: the empty forms' => sub {
    on_branch('master');
    unlink STACK_FILE;
    is(check()->{verdict}, 'empty', 'missing file');
    stack('');
    is(check()->{verdict}, 'empty', 'zero bytes');
    stack("\n");
    is(check()->{verdict}, 'empty', 'a lone newline');
};

subtest 'A3: valid chains on their own branches' => sub {
    my @br = ('feature/1-alpha', 'feature/1.1-beta', 'chore/1.1.1-gamma');
    for my $i (0 .. 2) {
        on_branch($br[$i]);
        stack(lines(@CHAIN[0 .. $i]));
        is(check()->{verdict}, 'valid', "chain of depth " . ($i + 1));
    }
};

subtest 'A4: out of step, and an ended subtask\'s branch in step' => sub {
    on_branch('bugfix/2-delta');
    stack(lines('1-feature-alpha'));
    my $v = check();
    is($v->{verdict}, 'out_of_step', 'top 1, branch 2');
    like($v->{message}, qr/1-feature-alpha.*2-bugfix-delta/, 'names both, canonically');

    on_branch('chore/4.1-over');
    stack(lines('4-feature-parent'));
    is(check()->{verdict}, 'valid', 'the ended subtask\'s branch expects its parent');
};

subtest 'A5: clean return, dropped by the next checking operation' => sub {
    on_branch('feature/1-alpha');
    stack(lines('1-feature-alpha', 'DETACHED'));
    is(check()->{verdict}, 'clean_return', 'DETACHED over the frame HEAD expects');
    ok(create_allowed('1.2'), 'a checking operation proceeds');
    is(stack_now(), lines('1-feature-alpha'), '...and dropped the sentinel');

    on_branch('master');
    stack(lines('DETACHED'));
    is(check()->{verdict}, 'clean_return', 'DETACHED over an empty frame on master');

    my $sha = git('rev-parse', 'HEAD');
    chomp $sha;
    git('checkout', '-q', '--detach', $sha);
    stack(lines('1-feature-alpha', 'DETACHED'));
    is(check()->{verdict}, 'valid', 'DETACHED on top with HEAD detached is in step');
    on_branch('master');
};

subtest 'A7 and NFR4: links are refused, never followed' => sub {
    on_branch('master');
    unlink STACK_FILE, LOCK_FILE;
    my $target = "$TMP/nowhere-lock";
    symlink $target, LOCK_FILE or die "symlink: $!";
    eval { push_task('2') };
    like($@, qr/symlink/, 'a symlinked lock refuses the push');
    ok(!-e $target, '...and its target is never created');
    unlink LOCK_FILE;

    write_file("$TMP/elsewhere", lines('2-bugfix-delta'));
    symlink "$TMP/elsewhere", STACK_FILE or die "symlink: $!";
    eval { check() };
    like($@, qr/symlink or not a regular file/, 'a symlinked stack is refused');
    eval { clear_stack() };
    ok($@, 'even clear refuses to write through it');
    is(read_file("$TMP/elsewhere"), lines('2-bugfix-delta'), 'the link\'s target is untouched');
    unlink STACK_FILE;
};

subtest 'F1 and NFR4: push obeys the rule and writes the canonical dirname' => sub {
    on_branch('master');
    clear_stack();
    is(push_task('2'), '2-bugfix-delta', 'a top-level task onto an empty stack, by number');
    is(stack_now(), lines('2-bugfix-delta'), 'the dirname is written, not the argument');
    eval { push_task('1') };
    like($@, qr/top-level task starts on an empty stack/, 'an unrelated task is refused');
    is(stack_now(), lines('2-bugfix-delta'), '...and nothing changed');
    eval { push_task('1.1') };
    like($@, qr/parent task 1 is not the top/, 'a subtask of a non-top task is refused');
    clear_stack();
    eval { push_task('3') };
    like($@, qr/has ended/, 'an ended task is refused');
};

subtest 'B1/B2 at the module: create_allowed' => sub {
    on_branch('master');
    clear_stack();
    ok(eval { create_allowed('5') }, 'top-level onto empty');
    push_task('1');
    eval { create_allowed('5') };
    like($@, qr/cannot create task 5/, 'top-level onto non-empty refused');
    ok(eval { create_allowed('1.2') }, 'a subtask of the top');
    eval { create_allowed('1.1.2') };
    like($@, qr/parent task 1\.1 is not the top/, 'a grandchild without its child refused');
    eval { create_allowed('2.1') };
    like($@, qr/parent task 2 is not the top/, 'a subtask of a non-top task refused');
};

subtest 'F2: pop and clear repair a corrupt stack; nothing is echoed' => sub {
    on_branch('master');
    stack(lines('1-feature-alpha', "\e]0;evil\a"));
    my $shown = pop_task();
    is($shown, 'line 2 (does not name a task)', 'pop names an unresolved line by number');
    is(stack_now(), lines('1-feature-alpha'), 'and removes it');
    stack(lines('x' x 300));
    is(pop_task(), 'line 1 (does not name a task)', 'an overlong line is not echoed');
    stack(lines('3-feature-done'));
    is(clear_stack(), 1, 'clear on a corrupt stack');
    is(stack_now(), '', '...empties it');
    eval { pop_task() };
    like($@, qr/empty/, 'pop on empty refuses');
};

subtest 'NFR5: a failed write leaves the old stack and no temp file' => sub {
    on_branch('master');
    clear_stack();
    push_task('2');
    SKIP: {
        skip 'permission bits not enforced here', 3 unless permissions_enforced("$REPO/.cwf");
        my $guard = mode_guard("$REPO/.cwf");
        chmod 0500, "$REPO/.cwf" or die "chmod: $!";
        eval { clear_stack() };
        ok($@, 'the write fails');
        undef $guard;
        is(stack_now(), lines('2-bugfix-delta'), 'the old stack is intact');
        opendir my $dh, "$REPO/.cwf" or die;
        is_deeply([ grep { /\A\.task-stack\./ } readdir $dh ], [], 'no temp file left');
    }
    clear_stack();
};

subtest 'NFR5: hook context never waits on a held lock' => sub {
    on_branch('master');
    my $pid = fork // die "fork: $!";
    if ($pid == 0) {
        with_lock(sub { sleep 6 });
        POSIX::_exit(0);
    }
    select undef, undef, undef, 0.5;
    my $t0 = time;
    eval { sync_head('0' x 40, '0' x 40, '1') };
    my $took = time - $t0;
    like($@, qr/lock is held.*task-stack sync/, 'a named failure naming the repair');
    cmp_ok($took, '<', 5, "within the retry bound (${took}s)");
    kill 'TERM', $pid;
    waitpid $pid, 0;
};

subtest 'with_lock: blocking waits, a nested call runs, context is kept' => sub {
    on_branch('master');
    my $pid = CWFTest::Fixtures::held_by_child(sub {
        my ($held) = @_;
        with_lock(sub { $held->(); select undef, undef, undef, 0.5 });
    });
    my $ran = with_lock(sub { 'outer:' . with_lock(sub { 'inner' }) });
    is($ran, 'outer:inner', 'waited for the holder, then nested');
    waitpid $pid, 0;
    is_deeply([ with_lock(sub { (1, 2, 3) }) ], [1, 2, 3], 'list context passed through');
};

subtest 'end_guard: refusal, rollback and the on-disk re-check' => sub {
    on_branch('bugfix/2-delta');
    clear_stack();
    push_task('2');
    my ($dir) = glob("$BASE/2-bugfix-delta");
    my @files = sort glob("$dir/*.md");
    # Every phase Finished but the last, so a Finished write to it ends the task.
    for my $f (@files[0 .. $#files - 1]) {
        CWF::TaskState::status_set($f, 'Finished');
    }
    my $last = $files[-1];

    eval { end_guard($last, 'Finished', sub { die "write failed\n" }) };
    like($@, qr/write failed/, 'a write that dies propagates');
    is(stack_now(), lines('2-bugfix-delta'), '...and the stack is untouched');

    end_guard($last, 'Finished', sub { 1 });
    is(stack_now(), lines('2-bugfix-delta'), 'a write that did not land does not pop');

    clear_stack();
    eval { end_guard($last, 'Finished', sub { CWF::TaskState::status_set($last, 'Finished') }) };
    like($@, qr/not the top of the task stack/, 'ending an absent task is refused');
    is(CWF::TaskState::status_get($last), 'In Progress', '...with the status unchanged');

    push_task('2');
    end_guard($last, 'Finished', sub { CWF::TaskState::status_set($last, 'Finished') });
    is(stack_now(), '', 'ending the top pops it');

    CWF::TaskState::status_set($last, 'In Progress');
    on_branch('master');
};

# --- The task-stack helper (FR6, TC-F, B3) -----------------------------------

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/task-stack";
sub helper { return run_cmd({ chdir => $REPO }, $HELPER, @_) }

subtest 'F1 (helper): push obeys the rule' => sub {
    on_branch('master');
    stack('');
    my ($x) = helper('push', '2');
    is($x, 0, 'top-level onto empty');
    my ($x2, undef, $err) = helper('push', '1');
    is($x2, 1, 'an unrelated task onto a non-empty stack is refused');
    like($err, qr/top-level task starts on an empty stack/, '...saying why');
    is(stack_now(), lines('2-bugfix-delta'), '...and nothing changed');
};

subtest 'F2/F3 (helper): the subcommands on a corrupt stack, and the repair' => sub {
    on_branch('master');
    stack(lines('1-feature-alpha', '1.1.1-chore-gamma'));
    my ($x, $out, $err) = helper('list');
    is($x, 0, 'list succeeds');
    like($out, qr/1-feature-alpha.*1\.1\.1-chore-gamma/s, 'list shows the stack');
    like($out . $err, qr/corrupt at line 2/, 'list reports what is wrong');
    for my $sub (qw(peek size)) {
        my ($sx, undef, $serr) = helper($sub);
        is($sx, 1, "$sub refuses a corrupt stack");
        like($serr, qr/corrupt at line 2.*task-stack sync/s, "$sub names the line and the repair");
    }
    ($x) = helper('pop');
    is($x, 0, 'pop succeeds');
    stack(lines('3-feature-done'));
    ($x) = helper('clear');
    is($x, 0, 'clear succeeds');
    ($x) = helper('push', '2');
    is($x, 0, 'push after clear');
    is(check()->{verdict}, 'out_of_step', 'valid (out of step only because HEAD is master)');
    ($x, $out) = helper('peek');
    is($out, "2-bugfix-delta\n", 'peek prints the top');
    ($x, $out) = helper('size');
    is($out, "1\n", 'size prints the count');
};

subtest 'B3: sync with no hook, and again with nothing to do' => sub {
    stack('');
    on_branch('feature/1.1-beta');
    my ($x, $out, $err) = helper('sync');
    is($x, 0, 'sync succeeds') or diag $err;
    is(stack_now(), lines(@CHAIN[0, 1]), 'the branch\'s chain is on the stack');
    ($x, $out, $err) = helper('sync');
    is($x, 0, 'a second sync succeeds');
    like($out, qr/already/, '...and says there was nothing to do');
    is(stack_now(), lines(@CHAIN[0, 1]), '...changing nothing');
    on_branch('master');
};

subtest 'B4: a manual sync ignores CWF_STACK_OP; the hook call honours it' => sub {
    local $ENV{CWF_STACK_OP} = 1;
    stack('');
    on_branch('feature/1-alpha');
    is(sync_head('x', 'y', '1'), 0, 'the hook call stands aside');
    is(stack_now(), '', '...changing nothing');
    my ($x, undef, $err) = helper('sync');
    is($x, 0, 'a manual sync succeeds') or diag $err;
    is(stack_now(), lines('1-feature-alpha'), '...and follows HEAD');
    on_branch('master');
};

subtest 'A8: two tasks sharing a branch\'s number are a broken tree (Task 289.2)' => sub {
    create_task_chain($BASE, $_) for '7-chore-one', '7-feature-two';
    on_branch('feature/7-two');
    {
        local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
        eval { expected_for_head([]) };
        isa_ok($@, 'CWF::TaskPath::BrokenTree', 'the branch does not pick one of them');
    }
    on_branch('master');
    File::Path::remove_tree("$BASE/7-chore-one", "$BASE/7-feature-two");
};

# Task 308: a v2.0 task on the stack is corrupt (not exit 66), pop repairs it,
# and its branch syncs to an empty stack.
subtest 'Task 308: a v2.0 task on the stack' => sub {
    my $old = CWFTest::Fixtures::create_v20_task("$BASE/8-feature-old", 'In Progress');
    on_branch('master');
    stack(lines('8-feature-old'));
    my $v = check();
    is($v->{verdict}, 'corrupt', 'check: corrupt');
    like($v->{class}, qr/old v2\.0 phase-file names/, '...with the v2.0 class');
    like($v->{message}, qr/task-stack sync/, '...and the shared repair message');
    eval { create_allowed('9') };
    like($@, qr/the task stack is corrupt/, 'creating a task refuses with the corrupt message');
    ok(eval { pop_task(); 1 }, 'pop works') or diag $@;
    is(stack_now(), '', '...and empties it');

    on_branch('feature/8-old');
    my ($x, undef, $err) = helper('sync');
    is($x, 0, 'sync on the v2.0 branch succeeds') or diag $err;
    is(stack_now(), '', '...and leaves an empty stack');
    is((expected_for_head([]))[1]{head}, 'unresolved', 'the branch is unresolved');
    on_branch('master');
    File::Path::remove_tree($old);
};

done_testing();
