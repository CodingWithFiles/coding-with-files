#!/usr/bin/env perl
# CWF::Seal::phase_closed (Task 327 c- D5) and the checkpoint subject (D7), on
# throwaway repos.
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
use CWF::TaskLayout qw(checkpoint_subject checkpoint_stem);
CWFTest::Fixtures::tap_utf8();

subtest 'checkpoint subject round-trips (D7)' => sub {
    for my $stem (qw(task-plan requirements-plan implementation-exec testing-exec retrospective)) {
        is(checkpoint_stem('7', checkpoint_subject('7', $stem)), $stem, $stem);
    }
    is(checkpoint_subject('7.1', 'design-plan'), 'Task 7.1: Complete design plan phase', 'exact form');
    ok(!defined checkpoint_stem('7', 'Task 7: Complete retrospective notes'), 'legacy retro subject');
    ok(!defined checkpoint_stem('7', 'Task 8: Complete design plan phase'), "another task's subject");
    ok(!defined checkpoint_stem('7', 'Task 71: Complete design plan phase'), 'a longer number');
    ok(!defined checkpoint_stem('7', "Task 7: Complete design plan phase\n"), 'trailing newline');
};

my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $orig = Cwd::getcwd();
sub git { my ($rc, $out) = run_cmd({}, 'git', @_); die "git @_: $rc" if $rc; chomp $out; $out }

# A repo whose base is a previous task's squash, and a task 7 of $version.
my %F = (a => 'a-task-plan.md', c => 'c-design-plan.md', f => 'f-implementation-exec.md',
         g => 'g-testing-exec.md');

# $j: the retrospective's status (a squash has it Finished; a task in progress not).
sub repo {
    my ($version, $j) = @_;
    my $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    chdir $repo or die;
    git('init', '-q', '-b', 'main');
    git('config', 'user.email', 't@example.com');
    git('config', 'user.name', 'T');
    git('config', 'commit.gpgSign', 'false');
    write_file("$repo/lib/x.pm", "1\n");
    git('add', '-A');
    git('commit', '-qm', 'base');
    CWFTest::Fixtures::baseline_line($repo);
    my $tdir = "$repo/implementation-guide/7-feature-x";
    write_file("$tdir/$_", "# X\n\n## Task Reference\n- **Template Version**: $version\n\n## Status\n"
                         . "**Status**: Finished\n")
        for qw(a-task-plan.md c-design-plan.md e-testing-plan.md f-implementation-exec.md g-testing-exec.md);
    write_file("$tdir/j-retrospective.md", "# X\n\n## Task Reference\n- **Template Version**: $version\n\n"
                                         . "## Status\n**Status**: " . ($j // 'In Progress') . "\n");
    return ($repo, { full_path => $tdir, num => '7' });
}
sub commit { my ($subject) = @_; git('commit', '-q', '--allow-empty', '-m', $subject); git('rev-parse', 'HEAD') }
sub closed {
    my @r = CWF::Seal::phase_close_state(@_);
    is(scalar(@r), 2, 'phase_close_state: two values') if @r != 2;
    return $r[0];
}

subtest 'v2.2 task' => sub {
    my ($repo, $task) = repo('2.2');
    ok(!defined closed($task, 'a-task-plan.md'), 'uncommitted: not closed');
    git('add', '-A');
    commit('task: hand-made first commit');
    ok(!defined closed($task, 'a-task-plan.md'), 'a hand-made first commit closes nothing');
    my $g = commit('Task 7: Complete testing exec phase');
    ok(!defined closed($task, 'g-testing-exec.md'), 'a g- subject with no own seal does not close');
    my $c = commit('Task 7: Complete design plan phase');
    ok(!defined closed($task, 'c-design-plan.md'), 'an unreviewed c- subject does not close');
    my $e = commit('Task 7: Complete testing plan phase');
    is(closed($task, 'e-testing-plan.md'), $e, 'e- (no chain) closes by its checkpoint commit');
    CWF::Seal::seal_waiver($task, 'f', git('rev-parse', 'HEAD'));
    ok(!defined closed($task, 'f-implementation-exec.md'), 'a waiver alone does not close');
    my $f = commit('Task 7: Complete implementation exec phase');
    is(closed($task, 'f-implementation-exec.md'), $f, 'checkpoint commit above an own seal closes');
    CWF::Seal::seal_waiver($task, 'c', git('rev-parse', 'HEAD'));
    is(closed($task, 'f-implementation-exec.md'), $f, "another phase's newer seal: still closed");
    CWF::Seal::seal_waiver($task, 'f', git('rev-parse', 'HEAD'));
    ok(!defined closed($task, 'f-implementation-exec.md'), 'an own seal newer than it: not closed');
    git('checkout', '-q', '-b', 'side');
    commit('Task 7: Complete implementation exec phase');
    git('checkout', '-q', 'main');
    git('merge', '-q', '--no-ff', '-m', 'merge side', 'side');
    ok(!defined closed($task, 'f-implementation-exec.md'), 'the subject only on a side branch: not closed');
    chdir $orig;
};

subtest 'closed means the gate accepts that commit (Task 333)' => sub {
    my ($repo, $task) = repo('2.2');
    git('add', '-A');
    commit('task');
    my $state = sub { [CWF::Seal::phase_close_state($task, $F{ $_[0] })] };
    is_deeply($state->('f'), [undef, undef], 'no checkpoint: no cause');
    CWF::Seal::seal_waiver($task, 'f', git('rev-parse', 'HEAD'));
    commit('Task 7: Complete implementation exec phase');
    my $g = commit('Task 7: Complete testing exec phase');
    is_deeply($state->('g'), [$g, undef], 'nothing to review: its checkpoint alone closes it');
    write_file("$repo/lib/x.pm", "2\n");
    git('add', 'lib/x.pm');
    $g = commit('Task 7: Complete testing exec phase');
    my $got = $state->('g');
    ok(!defined $got->[0], 'over unreviewed work: not closed');
    like($got->[1], qr/work changed .*lib\/x\.pm/, '...and the cause names the path');
    CWF::Seal::seal_waiver($task, 'g', git('rev-parse', 'HEAD'));
    like($state->('g')->[1], qr/a later review or waiver \([0-9a-f]{7}\) reopened it/, 'a later own seal reopens it');
    $g = commit('Task 7: Complete testing exec phase');
    is_deeply($state->('g'), [$g, undef], 'a second checkpoint closes it again');
    chdir $orig;
};

subtest 'squashed and v2.1 tasks' => sub {
    my ($ip, $tip) = repo('2.2');
    git('add', '-A');
    commit('Task 7: start the task');
    ok(!defined closed($tip, $F{$_}), "a hand-made 'Task 7: <title>' first commit, in progress: $_ not closed")
        for qw(a f);
    chdir $orig;
    my ($repo, $task) = repo('2.2', 'Finished');
    git('add', '-A');
    my $sq = commit('Task 7: X');
    is(closed($task, $F{$_}), $sq, "squashed: $_ closed") for qw(a c f g);
    commit('Task 7: f work under review');
    ok(!defined closed($task, 'c-design-plan.md'), 'a later commit of the task: no longer the squash');
    chdir $orig;
    my ($r21, $t21) = repo('2.1');
    git('add', '-A');
    my $a = commit('Task 7: Complete task plan phase');
    my $d = commit('Task 7: Complete design plan phase');
    is(closed($t21, 'a-task-plan.md'), $a, "a-'s checkpoint commit as the task's first commit closes it");
    is(closed($t21, 'c-design-plan.md'), $d, 'v2.1: the checkpoint commit alone closes');
    ok(!defined closed($t21, 'f-implementation-exec.md'), 'v2.1: no checkpoint commit, not closed');
    chdir $orig;
};

done_testing;
