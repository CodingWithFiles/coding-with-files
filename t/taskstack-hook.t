#!/usr/bin/env perl
#
# t/taskstack-hook.t - Task 283.2, TC-G (FR3) and TC-K (FR3a, D15): the
# post-checkout part keeps the task stack in step with real git operations,
# through the dispatcher, and fails in the ways D15 names.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Copy qw(copy);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd repo_root);
use CWFTest::GitHooks qw(install_dispatcher write_hashes);
use CWF::TaskStack ();

CWFTest::Fixtures::tap_utf8();

my $LIVE = repo_root();
my $TMPL = '.cwf/templates/install/githooks';
my $PART = '.githooks/post-checkout.d/10-cwf-task-stack';
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

sub git {
    my ($repo, @a) = @_;
    my ($x, $o, $e) = run_cmd({ chdir => $repo }, 'git', @a);
    return wantarray ? ($x, $o, $e) : $o;
}
sub lines     { join '', map { "$_\n" } @_ }
sub stack     { write_file("$_[0]/.cwf/task-stack", lines(@_[1 .. $#_])) }
sub stack_now { read_file("$_[0]/.cwf/task-stack") // '' }

# A repo with the dispatcher, the stub and CwF's real part installed and
# recorded, the task tree committed, and a branch per task.
sub fixture {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    git($repo, 'branch', '-M', 'main');
    install_dispatcher($repo);
    # The part's library reads the phase sets from the repo's own templates.
    system('cp', '-a', "$LIVE/.cwf/templates", "$repo/.cwf/") == 0 or die "cp templates: $?";
    system('chmod', '-R', 'u+w', "$repo/.cwf/templates") == 0 or die "chmod: $?";
    for my $rel ("$TMPL/hook-stub", "$TMPL/post-checkout.d/10-cwf-task-stack") {
        make_path(File::Basename::dirname("$repo/$rel"));
        copy("$LIVE/$rel", "$repo/$rel") or die "copy $rel: $!";
    }
    write_hashes($repo);
    write_file("$repo/.githooks/post-checkout", read_file("$LIVE/$TMPL/hook-stub"), 0500);
    write_file("$repo/$PART", read_file("$LIVE/$TMPL/post-checkout.d/10-cwf-task-stack"), 0500);
    write_file("$repo/.gitignore", ".cwf/task-stack\n.cwf/task-stack.lock\n");
    my $ig = "$repo/implementation-guide";
    create_task_chain($ig, '1-feature-alpha', '1.1-feature-beta');
    create_task_chain($ig, '2-bugfix-delta');
    create_task_chain($ig, '3-feature-parent', ['3.1-chore-over', 'Finished']);
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'tasks and hooks');
    git($repo, 'config', 'core.hooksPath', '.githooks');
    git($repo, 'branch', $_) for qw(feature/1-alpha feature/1.1-beta bugfix/2-delta chore/3.1-over);
    return $repo;
}

my $R = fixture() or plan skip_all => 'git unavailable';

subtest 'K1: the part is installed, recorded, and runs on checkout' => sub {
    require CWF::GitHooks;
    require CWF::ArtefactHelpers;
    my ($hashes) = CWF::GitHooks::load_template_hashes($R);
    is(CWF::ArtefactHelpers::compute_file_sha256("$R/$PART"),
       $hashes->{"$TMPL/post-checkout.d/10-cwf-task-stack"}, 'matches its template hash');
    my ($x, undef, $err) = git($R, 'checkout', '-q', 'feature/1-alpha');
    is($x, 0, 'checkout succeeds') or diag $err;
    is(stack_now($R), lines('1-feature-alpha'), 'and the part ran');
};

subtest 'G1: a branch switch sets the stack for the new HEAD' => sub {
    my @cases = (
        [ 'feature/1.1-beta', lines('1-feature-alpha', '1.1-feature-beta'), 'a subtask branch' ],
        [ 'chore/3.1-over',   lines('3-feature-parent'),                   'an ended subtask\'s branch' ],
        [ 'bugfix/2-delta',   lines('2-bugfix-delta'),                     'a task branch' ],
        [ 'main',             '',                                          'main' ],
    );
    for my $c (@cases) {
        my ($branch, $want, $what) = @$c;
        my ($x, undef, $err) = git($R, 'checkout', '-q', $branch);
        is($x, 0, "$what: checkout") or diag $err;
        is(stack_now($R), $want, "$what: the stack follows");
    }
};

subtest 'G2/G6/G10: detach pushes DETACHED; file checkout and CWF_STACK_OP change nothing' => sub {
    git($R, 'checkout', '-q', 'feature/1-alpha');
    git($R, 'checkout', '-q', '--detach');
    is(stack_now($R), lines('1-feature-alpha', 'DETACHED'), 'detach: DETACHED over the stack');
    git($R, 'checkout', '-q', '--detach');
    is(stack_now($R), lines('1-feature-alpha', 'DETACHED'), '...once');
    git($R, 'checkout', '-q', 'feature/1-alpha');
    write_file("$R/README.md", "changed\n");
    git($R, 'checkout', '-q', '--', 'README.md');
    is(stack_now($R), lines('1-feature-alpha'), 'a file checkout changes nothing');
    {
        local $ENV{CWF_STACK_OP} = 1;
        git($R, 'checkout', '-q', 'bugfix/2-delta');
    }
    is(stack_now($R), lines('1-feature-alpha'), 'CWF_STACK_OP: no change');
    git($R, 'checkout', '-q', 'feature/1-alpha');
};

subtest 'G3: git worktree add builds that worktree\'s own stack' => sub {
    git($R, 'checkout', '-q', 'main');
    my $wt = tempdir(CLEANUP => 1) . '/wt';
    my ($x, undef, $err) = git($R, 'worktree', 'add', '-q', $wt, 'feature/1.1-beta');
    is($x, 0, 'worktree added') or diag $err;
    is(stack_now($wt), lines('1-feature-alpha', '1.1-feature-beta'), 'its own stack is built');
    is(stack_now($R), '', 'the main worktree\'s is unchanged');
    git($R, 'worktree', 'remove', '--force', $wt);
};

subtest 'G4/G5: rebase, a conflicted stop, abort and bisect' => sub {
    git($R, 'checkout', '-q', 'feature/1-alpha');
    write_file("$R/a.txt", "alpha\n");
    git($R, 'add', 'a.txt');
    git($R, 'commit', '-q', '-m', 'alpha');
    git($R, 'checkout', '-q', 'main');
    write_file("$R/m.txt", "main\n");
    git($R, 'add', 'm.txt');
    git($R, 'commit', '-q', '-m', 'main');
    git($R, 'checkout', '-q', 'feature/1-alpha');

    my ($x, undef, $err) = git($R, 'rebase', '-q', 'main');
    is($x, 0, 'rebase finished') or diag $err;
    is(stack_now($R), lines('1-feature-alpha', 'DETACHED'), 'DETACHED left over the branch\'s frame');
    my ($cx, $cout) = run_cmd({ chdir => $R }, "$LIVE/.cwf/scripts/command-helpers/task-stack", 'peek');
    is($cout, "1-feature-alpha\n", 'the next checking operation is a clean return');
    is(stack_now($R), lines('1-feature-alpha'), '...which dropped the sentinel');

    # A conflict stops the rebase with HEAD detached.
    git($R, 'checkout', '-q', 'main');
    write_file("$R/a.txt", "main side\n");
    git($R, 'add', 'a.txt');
    git($R, 'commit', '-q', '-m', 'conflict');
    git($R, 'checkout', '-q', 'feature/1-alpha');
    ($x) = git($R, 'rebase', '-q', 'main');
    isnt($x, 0, 'the rebase stops on the conflict');
    is(stack_now($R), lines('1-feature-alpha', 'DETACHED'), 'DETACHED on top mid-rebase');
    git($R, 'rebase', '--abort');
    ($cx, $cout) = run_cmd({ chdir => $R }, "$LIVE/.cwf/scripts/command-helpers/task-stack", 'peek');
    is($cout, "1-feature-alpha\n", '--abort: a clean return');

    git($R, 'bisect', 'start', 'HEAD', 'HEAD~2');
    git($R, 'bisect', 'reset');
    is(stack_now($R), lines('1-feature-alpha'), 'bisect start then reset: as before');
};

subtest 'G7: a changed stack with a dirty tree warns, naming the files' => sub {
    git($R, 'checkout', '-q', 'feature/1-alpha');
    write_file("$R/README.md", "dirty\n");
    my ($x, undef, $err) = git($R, 'checkout', '-q', 'bugfix/2-delta');
    like($err, qr/from 1-feature-alpha to 2-bugfix-delta with uncommitted changes: README\.md/,
         'old top, new top and the file');
    ($x, undef, $err) = git($R, 'checkout', '-q', 'bugfix/2-delta');
    unlike($err, qr/uncommitted/, 'no change: no warning');
    git($R, 'checkout', '-q', '--', 'README.md');
    (undef, undef, $err) = git($R, 'checkout', '-q', 'feature/1-alpha');
    unlike($err, qr/uncommitted/, 'a clean tree: no warning');

    my $odd = "odd\e[31mname";
    write_file("$R/$odd", "x\n");
    git($R, 'add', $odd);
    git($R, 'commit', '-q', '-m', 'odd');
    write_file("$R/$odd", "y\n");
    (undef, undef, $err) = git($R, 'checkout', '-q', '-B', 'bugfix/2-delta');
    like($err, qr/1 file\(s\) with unprintable names/, 'an unprintable name is counted');
    unlike($err, qr/\e\[31m/, '...never echoed');
    git($R, 'checkout', '-q', '-f', 'feature/1-alpha');
};

subtest 'G8/G9: an unresolved task branch and a corrupt stack' => sub {
    git($R, 'branch', 'feature/99-nothing-here');
    my (undef, undef, $err) = git($R, 'checkout', '-q', 'feature/99-nothing-here');
    is(stack_now($R), '', 'an unresolved task branch empties the stack');
    like($err, qr/no task in this checkout matches it/, '...with a warning');
    unlike($err, qr/nothing-here/, '...that does not echo the name');

    stack($R, '1.1-feature-beta');
    (undef, undef, $err) = git($R, 'checkout', '-q', 'feature/1-alpha');
    is(stack_now($R), lines('1-feature-alpha'), 'a corrupt stack is replaced');
    like($err, qr/replaced a corrupt task stack \(line 1: a missing ancestor\)/, '...naming what was replaced');
};

subtest 'K2/K3/K4: CWF_STACK_OP stands aside; failures are named and keep the checkout' => sub {
    git($R, 'checkout', '-q', 'feature/1-alpha');
    my $mod = "$R/.cwf/lib/CWF/TaskStack.pm";
    rename $mod, "$mod.away" or die "rename: $!";
    {
        local $ENV{CWF_STACK_OP} = 1;
        my ($x, $out, $err) = run_cmd({ chdir => $R }, "$R/$PART", '0' x 40, '0' x 40, '1');
        is($x, 0, 'CWF_STACK_OP with the module unloadable: exit 0');
        is($out . $err, '', '...and silent');
    }
    my ($x, undef, $err) = git($R, 'checkout', '-q', 'bugfix/2-delta');
    isnt($x, 0, 'a module that does not load fails the hook');
    my @errors = grep { /\[CWF\] ERROR:.*task-stack sync/ } split /\n/, $err;
    is(scalar @errors, 1, 'exactly one [CWF] ERROR: naming task-stack sync');
    is(scalar git($R, 'symbolic-ref', '--short', 'HEAD'), "bugfix/2-delta\n", 'the checkout is kept');
    rename "$mod.away", $mod or die "rename: $!";

    # The lock held elsewhere past the retry bound, during a creation's checkout.
    git($R, 'checkout', '-q', 'feature/1-alpha');
    my $pid = fork // die "fork: $!";
    if ($pid == 0) {
        chdir $R or POSIX::_exit(1);
        CWF::TaskStack::with_lock(sub { sleep 8 });
        POSIX::_exit(0);
    }
    select undef, undef, undef, 0.5;
    ($x, undef, $err) = git($R, 'checkout', '-q', '-b', 'feature/1.2-new');
    kill 'TERM', $pid;
    waitpid $pid, 0;
    isnt($x, 0, 'a held lock fails the hook');
    like($err, qr/\[CWF\] ERROR:.*lock is held.*task-stack sync/, '...naming the repair');
    is(scalar git($R, 'symbolic-ref', '--short', 'HEAD'), "feature/1.2-new\n",
       'the creation skill\'s check sees the branch');
    create_task_chain("$R/implementation-guide/1-feature-alpha", '1.2-feature-new');
    my ($sx, undef, $serr) = run_cmd({ chdir => $R },
        "$LIVE/.cwf/scripts/command-helpers/task-stack", 'sync');
    is($sx, 0, 'task-stack sync succeeds') or diag $serr;
    is(stack_now($R), lines('1-feature-alpha', '1.2-feature-new'), '...and puts the task on top');
};

subtest 'K5: a tampered part refused during delete\'s detach stops the delete' => sub {
    my $repo = fixture();
    my $base = git($repo, 'rev-parse', 'HEAD');
    chomp $base;
    git($repo, 'checkout', '-q', '-b', 'chore/4-gone');
    my ($dir) = create_task_chain("$repo/implementation-guide", '4-chore-gone');
    write_file("$dir/a-task-plan.md", read_file("$dir/a-task-plan.md") . "- **Baseline Commit**: $base\n");
    git($repo, 'add', '-A');
    git($repo, 'commit', '-q', '-m', 'Task 4: Complete task plan phase');
    stack($repo, '4-chore-gone');
    write_file("$repo/$PART", read_file("$repo/$PART") . "# tampered\n", 0500);
    my ($x, undef, $err) = run_cmd({ chdir => $repo },
        "$LIVE/.cwf/scripts/command-helpers/task-workflow.d/delete", '4');
    is($x, 2, 'delete stops as a partial delete');
    like($err, qr/failed to detach HEAD/, '...and names it');
    my ($bx) = git($repo, 'rev-parse', '--verify', '-q', 'refs/heads/chore/4-gone');
    is($bx, 0, 'nothing was deleted: the task branch is still there');
    is(stack_now($repo), lines('4-chore-gone'), '...and so is its stack entry');
};

done_testing();
