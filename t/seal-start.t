#!/usr/bin/env perl
# Task 326: a task's seal chain starts at a start derived from history (the
# previous task's verified squash, or the parent's seal), never the Baseline
# Commit line; the owner's start seal is the one way past a refusal.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use Cwd ();
use CWFTest::Fixtures qw(write_file run_cmd isolate_git);
use CWF::Seal ();
CWFTest::Fixtures::tap_utf8();

my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $T = 'implementation-guide/7-bugfix-x';
my $ROUTE = qr/cwf-seal waive 7 start --start=[0-9a-f]{40} --end=[0-9a-f]{40}/;

sub g {
    my ($repo, @a) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, 'git', @a);
    die "git @a: $rc " . ($err // '') if $rc;
    chomp $out;
    return $out;
}

sub plan_text { my ($line) = @_; "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
    . ($line // '') . "\n## Status\n**Status**: Finished\n" }

# A repo with a seed commit, the previous task's squash unless no_prior, and
# task 7 committed unless uncommitted. ($repo, $task, $start).
sub fresh {
    my (%o) = @_;
    my $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    g($repo, 'init', '-q', '-b', 'main');
    g($repo, 'config', 'user.email', 't@example.com');
    g($repo, 'config', 'user.name', 'T');
    g($repo, 'config', 'commit.gpgSign', 'false');
    write_file("$repo/lib/x.pm", "1\n");
    g($repo, 'add', '-A');
    g($repo, 'commit', '-qm', 'seed');
    my $line = $o{no_prior} ? CWFTest::Fixtures::no_prior_closure($repo) : CWFTest::Fixtures::baseline_line($repo);
    my $start = g($repo, 'rev-parse', 'HEAD');
    $o{before}->($repo) if $o{before};
    write_file("$repo/$T/a-task-plan.md", plan_text($line));
    write_file("$repo/$T/f-implementation-exec.md", "# F\n\n## Status\n**Status**: In Progress\n");
    unless ($o{uncommitted}) { g($repo, 'add', '-A'); g($repo, 'commit', '-qm', 'task') }
    return ($repo, { full_path => "$repo/$T", num => '7' }, $start);
}

# The refusal task_context dies with, or undef.
sub refusal_of { my ($t) = @_; my $e = eval { CWF::Seal::task_context($t); 1 } ? undef : $@; $e }

sub refuses {
    my ($task, $kind, $re, $name) = @_;
    my $e = refusal_of($task);
    ok(CWF::Seal::is_refusal($e), "$name: a Refusal") or return diag(defined $e ? "$e" : 'no error');
    is($e->kind, $kind, "$name: kind $kind");
    like($e->message, $re, "$name: names the condition");
    like($e->route // '', $ROUTE, "$name: route is the start confirmation") if $kind eq 'start';
}

# A seal commit on HEAD: ($repo, $letter, $kind, $start).
sub seal_on_head {
    my ($repo, $letter, $kind, $start) = @_;
    my $end = g($repo, 'rev-parse', 'HEAD');
    my $msg = CWF::Seal::_message({ num => 7 }, $letter, $kind, $start, $end);
    my $new = g($repo, 'commit-tree', '-p', $end, '-m', $msg, "$end^{tree}");
    g($repo, 'update-ref', 'HEAD', $new, $end);
    return $new;
}

subtest 'uncommitted task' => sub {
    my (undef, $task) = fresh(uncommitted => 1);
    my $e = refusal_of($task);
    ok(CWF::Seal::is_refusal($e) && $e->kind eq 'uncommitted', 'refuses kind uncommitted');
    is($e->route, 'commit a-task-plan.md first', 'its route');
    my $c = eval { CWF::Seal::seal_waiver($task, 'start', 'a' x 40, start => 'b' x 40); 1 } ? undef : $@;
    ok(CWF::Seal::is_refusal($c) && $c->kind eq 'uncommitted', 'a start confirmation refuses it too (TC-16)');
};

subtest 'TC-5: the previous squash verifies and is the start' => sub {
    my ($repo, $task, $start) = fresh();
    is(CWF::Seal::task_context($task)->{baseline}, $start, 'start is the squash');
    is(CWF::Seal::verify_squash($repo, $start), undef, 'verify_squash passes');
};

subtest 'TC-1: a moved Baseline Commit line moves nothing' => sub {
    my ($repo, $task, $start) = fresh();
    CWF::Seal::seal_waiver($task, 'f', g($repo, 'rev-parse', 'HEAD'));
    write_file("$repo/lib/x.pm", "2\n");
    g($repo, 'commit', '-qam', 'unreviewed work');
    my $head = g($repo, 'rev-parse', 'HEAD');
    write_file("$repo/$T/a-task-plan.md", plan_text("- **Baseline Commit**: $head\n"));
    like((CWF::Seal::closure($task, 'f'))[0], qr/work changed.*lib\/x\.pm/, 'uncommitted move: work still refused');
    is(CWF::Seal::task_context($task)->{baseline}, $start, '...start unchanged');
    g($repo, 'commit', '-qam', 'move the line');
    like((CWF::Seal::closure($task, 'f'))[0], qr/work changed.*lib\/x\.pm/, 'committed move: work still refused');
    is(CWF::Seal::task_context($task)->{baseline}, $start, '...start unchanged');
};

subtest 'TC-6: an unverifiable squash refuses, no older fallback' => sub {
    my ($repo, $task) = fresh();
    g($repo, 'branch', '-D', '-q', 'chore/900-fixture-checkpoints');
    refuses($task, 'start', qr/no local checkpoints branch/, 'no checkpoints branch');

    ($repo, $task) = fresh();
    my $tip = g($repo, 'rev-parse', 'chore/900-fixture-checkpoints');
    g($repo, 'update-ref', 'refs/heads/chore/900-fixture-checkpoints',
      g($repo, 'commit-tree', '-p', $tip, '-m', 'other', '4b825dc642cb6eb9a060e54bf8d69288fbee4904'));
    refuses($task, 'start', qr/tree differs/, 'tree differs');

    ($repo, $task) = fresh();
    my $a = g($repo, 'rev-parse', 'chore/900-fixture-checkpoints^');
    my $w = g($repo, 'commit-tree', '-p', $a, '-m', CWF::Seal::_message({ num => 900 }, 'j', 'waiver', $a, $a),
              "$a^{tree}");
    g($repo, 'update-ref', 'refs/heads/chore/900-fixture-checkpoints', $w);
    refuses($task, 'start', qr/starts at $a, not at the squash's parent/, 'recorded start not the parent');

    for my $subject ("Task 5: f waiver seal\n\nCwF-Seal: waiver", 'Task 1;x', 'Task ../1') {
        (undef, $task) = fresh(no_prior => 1,
                               before => sub { g($_[0], 'commit', '-q', '--allow-empty', '-m', $subject) });
        refuses($task, 'start', qr/looks like a squash commit but is not one/,
                'malformed candidate ' . (split /\n/, $subject)[0]);
    }
};

subtest 'TC-9: a subtask starts at its parent' => sub {
    my $sub = "$T/7.1-chore-y";
    my $mk = sub {
        my ($repo) = @_;
        write_file("$repo/$sub/a-task-plan.md", plan_text());
        g($repo, 'add', '-A');
        g($repo, 'commit', '-qm', 'subtask');
        return { full_path => "$repo/$sub", num => '7.1' };
    };
    my ($repo, $task, $start) = fresh();
    is(CWF::Seal::task_context($mk->($repo))->{baseline}, $start, 'no parent seal: the parent\'s start');
    ($repo, $task) = fresh();
    my $p = CWF::Seal::seal_waiver($task, 'f', g($repo, 'rev-parse', 'HEAD'));
    is(CWF::Seal::task_context($mk->($repo))->{baseline}, $p, 'the parent\'s newest passing seal');
};

subtest 'TC-11: recorded starts that do not hold' => sub {
    my ($repo, $task, $start) = fresh();
    seal_on_head($repo, 'f', 'waiver', g($repo, 'rev-parse', "$start^"));
    refuses($task, 'start', qr/not the previous task's squash commit/, 'recorded start is not the candidate');
    ($repo, $task, $start) = fresh();
    seal_on_head($repo, 'b', 'waiver', $start);
    seal_on_head($repo, 'f', 'waiver', g($repo, 'rev-parse', "$start^"));
    refuses($task, 'start', qr/different starts/, 'the chains disagree');
};

subtest 'TC-12: records reads only its own range' => sub {
    my ($repo, $task, $start) = fresh();
    my $before = g($repo, 'rev-parse', 'HEAD');
    CWF::Seal::seal_waiver($task, 'f', $before);
    is(scalar @{ CWF::Seal::records(CWF::Seal::task_context($task), 'exec', 'default') }, 1, 'HEAD sees the seal');
    is(scalar @{ CWF::Seal::records(CWF::Seal::task_context_at($repo, $T, $before, $start), 'exec', 'default') },
       0, 'a seal after end is not counted');
    ok(!eval { CWF::Seal::_read_seals({ root => $repo, end => 'HEAD' }); 1 }, 'no lower and not rootless dies');
    ok(!eval { CWF::Seal::closure($task, 'f', ctx => {}); 1 }, 'closure dies on ctx without end');
};

subtest 'TC-15, TC-16: the owner confirms a start' => sub {
    my ($repo, $task, $start) = fresh();
    my $head = g($repo, 'rev-parse', 'HEAD');
    ok(!eval { CWF::Seal::seal_waiver($task, 'start', $head, start => $start); 1 }, 'refused while derivable');
    like($@, qr/nothing to confirm/, '...saying so');

    ($repo, $task, $start) = fresh(no_prior => 1);
    my $e = refusal_of($task);
    refuses($task, 'start', qr/no previous task closed/, 'no squash in history');
    my ($proposal) = $e->route =~ /--start=([0-9a-f]{40})/;
    is($proposal, $start, 'the route proposes the first commit\'s parent');
    $head = g($repo, 'rev-parse', 'HEAD');
    ok(!eval { CWF::Seal::seal_waiver($task, 'start', $head, start => $head); 1 }, 'a start at HEAD refuses');
    like($@, qr/not an ancestor/, '...naming why');
    ok(!eval { CWF::Seal::seal_waiver($task, 'f', $head); 1 }, 'an ordinary waiver does not confirm a start');
    my $s = CWF::Seal::seal_waiver($task, 'start', $head, start => $proposal);
    is(CWF::Seal::task_context($task)->{baseline}, $proposal, 'the confirmed start holds');
    is_deeply([CWF::Seal::closure($task, 'b')], [], 'the plan chain closes from it');
    is((CWF::Seal::tip(CWF::Seal::task_context($task), 'exec'))[0], $s, 'the exec chain\'s tip is the start seal');
};

subtest 'ancestry: grafts cannot answer it, and a git that cannot run dies' => sub {
    my ($repo) = fresh();
    my $origin = g($repo, 'rev-parse', 'HEAD');
    write_file("$repo/lib/x.pm", "2\n");
    g($repo, 'commit', '-qam', 'later');
    my $later = g($repo, 'rev-parse', 'HEAD');
    write_file("$repo/.git/info/grafts", "$origin $later\n");
    ok(!CWF::Seal::_ancestor($repo, $later, $origin), 'grafts do not answer ancestry');
    unlink "$repo/.git/info/grafts";
    {
        local $ENV{PATH} = '/nonexistent';
        ok(!eval { CWF::Seal::_ancestor($repo, $origin, $later); 1 }, 'git that cannot run is not an answer');
        like($@, qr/merge-base failed/, '...it dies naming the call');
    }
};

subtest 'the start refusal names what the confirmation waives' => sub {
    my ($repo, $task, $start) = fresh();
    write_file("$repo/lib/x.pm", "2\n");
    g($repo, 'commit', '-qam', 'later');
    g($repo, 'branch', '-D', '-q', 'chore/900-fixture-checkpoints');
    my $e = refusal_of($task);
    like($e->message, qr/confirming $start waives $start\.\.HEAD on both chains \(2 commits, \d+ paths: /,
         'the waived range is named');
    like($e->message, qr/the proposed start is unverified, and its own change \(Task 900: fixture, 1 paths: /,
         'with the unverified candidate\'s own change');
};

subtest 'a checkpoints tip that cannot be read refuses with a route' => sub {
    my ($repo, $task) = fresh();
    no warnings 'redefine';
    local *CWF::Seal::task_context_at = sub { die "no a-task-plan.md at x\n" };
    refuses($task, 'start', qr/its checkpoints branch cannot be read: no a-task-plan\.md/, 'unreadable tip');
};

subtest 'locate: not a work tree, and a directory that cannot be read' => sub {
    my $plain = Cwd::abs_path(tempdir(CLEANUP => 1));
    is_deeply([CWF::Seal::locate({ full_path => $plain })], [], 'outside git: ()');
    ok(!eval { CWF::Seal::locate({ full_path => "$plain/missing" }); 1 }, 'a missing directory dies');
    like($@, qr/cannot be read/, '...saying so');
    {
        local $ENV{PATH} = '/nonexistent';
        ok(!eval { CWF::Seal::locate({ full_path => $plain }); 1 }, 'a git that cannot run dies');
        like($@, qr/rev-parse failed/, '...naming the call');
    }
    SKIP: {
        skip 'chmod 0000 is not enforced here', 2 unless CWFTest::Fixtures::permissions_enforced($plain);
        my $guard = CWFTest::Fixtures::mode_guard($plain);
        chmod 0000, $plain;
        ok(!eval { CWF::Seal::locate({ full_path => $plain }); 1 }, 'an unenterable directory dies');
        like($@, qr/cannot be read/, '...saying so');
    }
};

subtest 'a bogus .git file cannot make a 2.2 task read as 2.1' => sub {
    my ($repo, $task) = fresh();
    write_file("$repo/$T/a-task-plan.md", plan_text() =~ s/2\.2/2.1/r);
    my $e = eval { CWF::Seal::seals_judge($task); 1 } ? undef : $@;
    ok(CWF::Seal::is_refusal($e) && $e->kind eq 'format', 'edited headers refuse kind format');
    write_file("$repo/$T/.git", "gitdir: /nonexistent\n");
    my $r = eval { CWF::Seal::seals_judge($task) };
    ok(!defined $r, 'with a bogus .git file it is not judged 2.1');
    like($@, qr/rev-parse failed/, '...it dies: git could not answer');
    # The .git check resolves the path: a relative or symlinked spelling ends, and
    # still finds the entry.
    my $link = Cwd::abs_path(tempdir(CLEANUP => 1)) . '/link';
    symlink("$repo/$T", $link) or die "symlink: $!";
    ok(CWF::Seal::_git_entry_above($link), 'found through a symlink');
    {
        my $cwd = Cwd::getcwd();
        chdir $repo or die "chdir: $!";
        ok(CWF::Seal::_git_entry_above($T), 'a relative path ends and finds it');
        chdir $cwd or die "chdir: $!";
    }
    my $plain = Cwd::abs_path(tempdir(CLEANUP => 1));
    ok(!CWF::Seal::_git_entry_above($plain), 'no entry outside git');
    ok(CWF::Seal::_git_entry_above("$plain/missing/x"), 'an unresolvable path fails closed');
};

subtest 'the format judgement follows the history (Task 334)' => sub {
    my ($repo, $task) = fresh(uncommitted => 1);
    my $header = sub {
        my ($v) = @_;
        write_file("$repo/$T/a-task-plan.md", plan_text() =~ s/2\.2/$v/r);
        g($repo, 'add', '-A');
        g($repo, 'commit', '-qm', "headers read $v");
    };
    $header->('2.1');
    is(CWF::Seal::seals_judge($task), 0, 'a task that never read 2.2 is not judged');
    $header->('2.2');
    $header->('2.1');
    my $e = eval { CWF::Seal::seals_judge($task); 1 } ? undef : $@;
    ok(CWF::Seal::is_refusal($e) && $e->kind eq 'format', 'commits made since are seen in the same process');
};

subtest 'a subtask\'s own start seal holds when its parent\'s start refuses' => sub {
    my ($repo, $task, $start) = fresh(no_prior => 1);
    my $sub = "$T/7.1-chore-y";
    write_file("$repo/$sub/a-task-plan.md", plan_text());
    g($repo, 'add', '-A');
    g($repo, 'commit', '-qm', 'subtask');
    my $st = { full_path => "$repo/$sub", num => '7.1' };
    refuses($task, 'start', qr/no previous task closed/, 'the parent refuses');
    my $end = g($repo, 'rev-parse', 'HEAD');
    my $msg = CWF::Seal::_message({ num => '7.1' }, 'a', 'start', $start, $end);
    g($repo, 'update-ref', 'HEAD', g($repo, 'commit-tree', '-p', $end, '-m', $msg, "$end^{tree}"), $end);
    is(CWF::Seal::task_context($st)->{baseline}, $start, 'the subtask\'s confirmed start');
};

subtest 'a commit adding a file to an existing task directory is not a squash' => sub {
    my ($repo, $task) = fresh(no_prior => 1, before => sub {
        write_file("$_[0]/implementation-guide/6-chore-z/a-task-plan.md", "x\n");
        g($_[0], 'add', '-A');
        g($_[0], 'commit', '-qm', 'Task 6: Complete task plan phase');
        write_file("$_[0]/implementation-guide/6-chore-z/b-requirements-plan.md", "x\n");
        g($_[0], 'add', '-A');
        g($_[0], 'commit', '-qm', 'Task 6: Complete requirements phase');
    });
    refuses($task, 'start', qr/task 6's directory exists before it/, 'a checkpoint commit is not a squash');
};

done_testing;
