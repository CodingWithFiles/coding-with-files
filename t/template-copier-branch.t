#!/usr/bin/env perl
#
# template-copier-branch.t - Task 282: the copier's one branch producer, its
# destination refusals, and the renamed tracker field, driven through the live
# `task-workflow create` in a fixture repo.
#
#   TC-12  every generated wf file carries **Tracker ID**, never Task ID or {{
#   TC-13  Branch == format_branch(num, type, slug) at any depth, with no
#          --destination and no source-management block; printed and in JSON
#   TC-14  refusals write nothing and echo no received input
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use FindBin;
use Cwd qw(abs_path);
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo);
use CWF::TaskPath qw(format_branch);
use JSON::PP ();

my $LIVE = abs_path("$FindBin::Bin/..");

sub make_repo {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    system('cp', '-a', "$LIVE/.cwf", "$repo/.cwf") == 0 or die "cp .cwf: $?";
    system('chmod', '-R', 'u+w', "$repo/.cwf") == 0 or die "chmod: $?";
    # Not this checkout's task stack: creation checks it (Task 283.2).
    unlink "$repo/.cwf/task-stack", "$repo/.cwf/task-stack.lock";
    make_path("$repo/implementation-guide/7-chore-parent");
    open my $fh, '>', "$repo/implementation-guide/7-chore-parent/a-task-plan.md" or die $!;
    # At the pool's version: a subtask is refused under any other (Task 302.6).
    require CWF::WorkflowFiles;
    print $fh "# parent\n\n## Task Reference\n- **Template Version**: "
            . CWF::WorkflowFiles::pool_version() . "\n";
    close $fh;
    system('cp', "$LIVE/implementation-guide/cwf-project.json",
           "$repo/implementation-guide/cwf-project.json") == 0 or die "cp config: $?";
    return $repo;
}

sub slurp {
    my ($p) = @_;
    open my $fh, '<:encoding(UTF-8)', $p or return '';
    local $/;
    return scalar <$fh>;
}

# Run a fixture helper with cwd = $repo. Returns (stdout, stderr, rc).
our $CWD;   # optional working directory override (default: the repo root)
sub run_in {
    my ($repo, $helper, @args) = @_;
    # The objects stay alive until return, so the child reopens files that still
    # exist and are ours rather than a freed name in a shared tmp.
    my $out = File::Temp->new(UNLINK => 1);
    my $err = File::Temp->new(UNLINK => 1);
    my $pid = fork // die "fork: $!";
    if (!$pid) {
        chdir($CWD // $repo) or POSIX::_exit(127);
        open STDOUT, '>', $out->filename or POSIX::_exit(127);
        open STDERR, '>', $err->filename or POSIX::_exit(127);
        exec("$repo/.cwf/scripts/command-helpers/$helper", @args) or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $rc = $? >> 8;
    return (slurp($out->filename), slurp($err->filename), $rc);
}

# Everything under implementation-guide/, plus the repo's top level (where a
# `--task-num=../x` escape would land).
sub ls_ig {
    my ($repo) = @_;
    opendir my $top, $repo or die $!;
    my @all = map { "$repo/$_" } grep { !/\A\.\.?\z/ } readdir $top;
    closedir $top;
    my @stack = ("$repo/implementation-guide");
    while (my $d = shift @stack) {
        opendir my $dh, $d or next;
        for (grep { !/\A\.\.?\z/ } readdir $dh) {
            push @all, "$d/$_";
            push @stack, "$d/$_" if -d "$d/$_";
        }
        closedir $dh;
    }
    return join "\n", sort @all;
}

my $repo = make_repo();
plan skip_all => 'git unavailable' unless $repo;

subtest 'TC-12/TC-13: Branch from format_branch at any depth; tracker field renamed' => sub {
    my @cases = (
        [ '8',   'feature', 'Add a thing', '8-feature-add-a-thing',               'feature/8-add-a-thing' ],
        [ '7.1', 'bugfix',  'Fix a thing', '7-chore-parent/7.1-bugfix-fix-a-thing', 'bugfix/7.1-fix-a-thing' ],
    );
    plan tests => 6 * @cases + 4;
    for my $c (@cases) {
        my ($num, $type, $desc, $rel, $branch) = @$c;
        is($branch, format_branch($num, $type, (split /-/, (split m{/}, $rel)[-1], 3)[2]),
           "$num: expected value is format_branch's");
        # A subtask is created onto its parent (Task 283.2); a top-level task
        # onto an empty stack.
        open my $sfh, '>', "$repo/.cwf/task-stack" or die $!;
        print $sfh $num =~ /\./ ? "7-chore-parent\n" : '';
        close $sfh;
        my ($out, $err, $rc) = run_in($repo, 'task-workflow', 'create',
            "--task-type=$type", "--task-num=$num", "--description=$desc");
        is($rc, 0, "$num: create succeeds") or diag $err;
        my $dir = "$repo/implementation-guide/$rel";
        like(slurp("$dir/a-task-plan.md"), qr/^- \*\*Branch\*\*: \Q$branch\E$/m,
             "$num: **Branch** is $branch");
        like($out, qr/\ABranch: \Q$branch\E$/m, "$num: stdout prints Branch: first");
        my @md = glob("$dir/*.md");
        my @bad = grep { my $t = slurp($_);
                         $t !~ /^- \*\*Tracker ID\*\*: internal-\Q$num\E$/m
                         || $t =~ /Task ID|\{\{/ } @md;
        ok(@md >= 5, "$num: wf files generated");
        is("@bad", '', "$num: every file has Tracker ID and no Task ID or {{");
    }
    unlink "$repo/.cwf/task-stack";
    my ($out) = run_in($repo, 'template-copier-v2.1', '--task-type=chore', '--task-num=9',
        '--description=json case', '--format=json');
    my $jd = eval { JSON::PP->new->decode($out) } || {};
    is($jd->{branch}, 'chore/9-json-case', 'JSON output carries branch');
    # A caller-supplied destination is encoded, not interpolated: a quote in its
    # directory part cannot break the document or add a key.
    my $qdest = "$repo/q\"x/10-chore-quote-case";
    my ($qout, $qerr, $qrc) = run_in($repo, 'template-copier-v2.1', '--task-type=chore',
        '--task-num=10', '--description=quote case', "--destination=$qdest", '--format=json');
    is($qrc, 0, 'JSON run with a quote in the destination succeeds') or diag $qerr;
    my $doc = eval { JSON::PP->new->decode($qout) };
    is($doc && $doc->{destination}, $qdest, 'destination round-trips through the JSON');
    is($doc && $doc->{branch}, 'chore/10-quote-case', 'branch is intact');
};

subtest 'TC-14: refusals write nothing and echo no received input' => sub {
    my $ig = "$repo/implementation-guide";
    my $long = join ' ', ('word') x 12;
    my @cases = (
        # [label, [args], echo-forbidden, expected-named-or-undef]
        [ 'task-num ../x',        [ '--task-num=../x', '--task-type=bugfix', '--description=Fix a thing' ], '../x', undef ],
        [ 'task-num metachars',   [ '--task-num=1;touch PWNED', '--task-type=bugfix', '--description=Fix a thing' ], 'touch', undef ],
        [ 'num mismatch',         [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.2-bugfix-fix-a-thing" ], '7.2-bugfix-fix-a-thing', '7.1-bugfix-fix-a-thing' ],
        [ 'type mismatch',        [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.1-feature-fix-a-thing" ], '7.1-feature-fix-a-thing', '7.1-bugfix-fix-a-thing' ],
        [ 'slug not generated',   [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.1-bugfix-a\$b" ], '7.1-bugfix-a$b', '7.1-bugfix-fix-a-thing' ],
        [ 'space in element',     [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.1-bugfix-fix a thing" ], 'fix a thing', '7.1-bugfix-fix-a-thing' ],
        [ 'double hyphen',        [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.1-bugfix--fix" ], '7.1-bugfix--fix', '7.1-bugfix-fix-a-thing' ],
        [ 'overlong slug',        [ '--task-num=7.3', '--task-type=bugfix', "--description=$long" ], '7.3-bugfix', undef ],
        # A line break in a value could forge an output line or a wf field. Each
        # row names its reason, so the row fails if a later check refuses it instead.
        [ 'newline in dest',      [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/7-chore-parent/7.1-bugfix-fix-a-thing\nBranch: main" ], 'Branch: main', undef,
                                  qr/--destination must not contain control characters/ ],
        [ 'escape in dest',       [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/x\x1b[31m/7.1-bugfix-fix-a-thing" ], "\x1b[31m", undef,
                                  qr/--destination must not contain control characters/ ],
        # UTF-8-encoded, as a real caller passes it; -CA decodes it to U+0085.
        [ 'C1 NEL in dest',       [ '--task-num=7.1', '--task-type=bugfix', '--description=Fix a thing',
                                    "--destination=$ig/x\xC2\x85y/7.1-bugfix-fix-a-thing" ], "x\x{85}y", undef,
                                  qr/--destination must not contain control characters/ ],
        [ 'newline in desc',      [ '--task-num=7.4', '--task-type=bugfix',
                                    "--description=Fix\n**Status**: Finished" ], '**Status**: Finished', undef,
                                  qr/--description must not contain control characters/ ],
        [ 'newline in baseline',  [ '--task-num=7.4', '--task-type=bugfix', '--description=Fix a thing',
                                    '--baseline-commit=' . ('0' x 40) . "\nX" ], "\nX", undef,
                                  qr/--baseline-commit must be a full hex commit id/ ],
        [ 'unknown argument',     [ '--task-num=7.4', '--task-type=bugfix', '--description=Fix a thing',
                                    "--bogus=a\nBranch: main" ], 'Branch: main', undef, qr/Unknown argument/ ],
        [ 'newline in task-type', [ '--task-num=7.4', "--task-type=bugfix\nBranch: main",
                                    '--description=Fix a thing' ], 'Branch: main', undef, qr/Invalid task type/ ],
    );
    plan tests => 5 * @cases + 1;
    my $before = ls_ig($repo);
    for my $c (@cases) {
        my ($label, $args, $forbid, $named, $why) = @$c;
        my ($out, $err, $rc) = run_in($repo, 'template-copier-v2.1', @$args);
        isnt($rc, 0, "$label: refused");
        is(ls_ig($repo), $before, "$label: nothing written");
        unlike($err, qr/\Q$forbid\E/, "$label: received input not echoed");
        if (defined $named) { like($err, qr/'\Q$named\E'/, "$label: names the expected element") }
        else                { pass("$label: no expected element to name") }
        if (defined $why)   { like($err, $why, "$label: refused for that reason") }
        else                { pass("$label: reason not pinned") }
    }
    ok(!-e "$repo/PWNED" && !-e "$repo/.cwf/scripts/command-helpers/PWNED", 'no PWNED file');
};

subtest 'the built destination is anchored at the task tree, and a missing parent is refused' => sub {
    plan tests => 9;
    my $ig = "$repo/implementation-guide";
    {
        # Run from inside a task directory: a cwd-relative base would nest it there.
        local $CWD = "$ig/7-chore-parent";
        my ($out, $err, $rc) = run_in($repo, 'task-workflow', 'create',
            '--task-type=chore', '--task-num=11', '--description=anchored here');
        is($rc, 0, 'create from a subdirectory succeeds') or diag $err;
        ok(-d "$ig/11-chore-anchored-here", 'lands under the task tree');
        ok(!-e "$ig/7-chore-parent/implementation-guide", 'not under the working directory');
    }
    {
        # From a linked worktree the task lands in the main tree, where every
        # task reader (find_base_dir) looks. Which tree is right is an open
        # BACKLOG question; until it is answered, writer and readers agree.
        my $wt = tempdir(CLEANUP => 1) . '/wt';
        system('git', '-C', $repo, 'worktree', 'add', '-q', '-b', 'wt-branch', $wt) == 0
            or die "worktree add: $?";
        local $CWD = $wt;
        my ($out, $err, $rc) = run_in($repo, 'task-workflow', 'create',
            '--task-type=chore', '--task-num=12', '--description=in the worktree');
        is($rc, 0, 'create from a linked worktree succeeds') or diag $err;
        ok(-d "$ig/12-chore-in-the-worktree", 'lands in the main tree');
        ok(!-e "$wt/implementation-guide/12-chore-in-the-worktree", 'not in the worktree');
        my ($h, $herr, $hrc) = run_in($repo, 'context-manager', 'hierarchy', '12');
        is($hrc, 0, 'and a reader run from the worktree finds it') or diag $herr;
    }
    my $before = ls_ig($repo);
    my ($out, $err, $rc) = run_in($repo, 'task-workflow', 'create',
        '--task-type=bugfix', '--task-num=42.1', '--description=orphan');
    isnt($rc, 0, 'a subtask whose parent does not exist is refused');
    is(ls_ig($repo), $before, 'and nothing is written (not placed at the top level)');
};

done_testing();
