#!/usr/bin/env perl
#
# taskcontextinference.t - Unit tests for CWF::TaskContextInference
#
# Tier A: correlate_signals() and format_output() are pure functions.
# Tier C: get_all_signals() and infer_task_context() require git + filesystem.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

use Cwd ();
use File::Temp ();
use File::Path ();

CWFTest::Fixtures::tap_utf8();

use_ok('CWF::TaskContextInference', qw(correlate_signals format_output get_all_signals));

# Helper: build a fixture tree under $root.
# Spec is an arrayref of relative directory paths (each must contain a num-type-slug
# directory hierarchy matching the canonical regex).
sub _build_fixture {
    my ($root, $dirs) = @_;
    for my $d (@$dirs) {
        File::Path::make_path("$root/$d");
    }
}

# Helper: write a workflow file carrying a real "## Status" / "**Status**:"
# marker so CWF::TaskState::state_done parses it. $rel must be a path relative
# to the current dir; the file MUST be named f-implementation-exec.md for v2.1
# detection (TaskState.pm:304) and the status section is what state_done reads.
# Unlike the bare "x" files TC-8a writes (which yield state_done == 0), this
# produces a genuine completion percentage — load-bearing for the recency-gate
# regression (the guard keys on state_done >= 100).
sub _write_status {
    my ($rel, $status) = @_;
    CWFTest::Fixtures::write_file($rel, "# fixture task\n\n## Status\n**Status**: $status\n");
}

#==============================================================================
# The state signal reads the task stack's verdict (Task 283.2, A6, FR7)
#==============================================================================

subtest 'A6: a corrupt stack gives confidence: error naming the line; a valid one is conclusive' => sub {
    require CWFTest::Fixtures;
    CWFTest::Fixtures->import(qw(create_git_repo create_task_chain isolate_git write_file run_cmd));
    local %ENV = %ENV;
    isolate_git(File::Temp::tempdir(CLEANUP => 1));
    my $repo = create_git_repo(File::Temp::tempdir(CLEANUP => 1)) or plan skip_all => 'no git';
    my $ig = "$repo/implementation-guide";
    # Ended, so recency and progress point only at the chain under test.
    create_task_chain($ig, ['259-chore-record-clustering-findings-as-backlog-entries', 'Finished']);
    create_task_chain($ig, '275-bugfix-parent',
                      ['275.1-bugfix-close-the-disposition-binding-and-halt-fail-open', 'Finished']);
    create_task_chain("$ig/275-bugfix-parent",
                      '275.2-bugfix-one-section-extent-function-and-the-223-residue');
    # This repository's stack as it was at planning (283's task-stack.at-planning).
    write_file("$repo/.cwf/task-stack", join '', map { "$_\n" }
        '259-chore-record-clustering-findings-as-backlog-entries',
        '275.1-bugfix-close-the-disposition-binding-and-halt-fail-open',
        '275.2-bugfix-one-section-extent-function-and-the-223-residue');
    run_cmd({ chdir => $repo }, 'git', 'checkout', '-q', '-b',
            'bugfix/275.2-one-section-extent-function-and-the-223-residue');
    my $saved = Cwd::getcwd();
    chdir $repo or die;
    my $ctx = CWF::TaskContextInference::infer_task_context();
    is($ctx->{confidence}, 'error', 'corrupt: confidence error');
    like($ctx->{output}, qr/\Acurrent: inconclusive\nconfidence: error\n/, '...no current task');
    like($ctx->{output}, qr/line 1 .*task-stack sync/, '...naming the first offending line and the repair');

    write_file("$repo/.cwf/task-stack", "275-bugfix-parent\n"
        . "275.2-bugfix-one-section-extent-function-and-the-223-residue\n");
    $ctx = CWF::TaskContextInference::infer_task_context();
    is($ctx->{confidence}, 'correlated', 'valid, top = the branch\'s task: correlated');
    is($ctx->{task_num}, '275.2', '...on it');

    # D12: DETACHED on top with HEAD detached names no task.
    run_cmd({ chdir => $repo }, 'git', 'checkout', '-q', '--detach');
    write_file("$repo/.cwf/task-stack", "275-bugfix-parent\n"
        . "275.2-bugfix-one-section-extent-function-and-the-223-residue\nDETACHED\n");
    ok(CWF::TaskContextInference::_get_state_file_signal()->{null},
       'DETACHED on top, HEAD detached: the state signal is null');
    chdir $saved;
};

#==============================================================================
# correlate_signals() - pure function
#==============================================================================

subtest 'correlate_signals() - empty signals returns no_signals' => sub {
    plan tests => 1;

    my $result = correlate_signals([]);
    is($result->{confidence}, 'no_signals', 'no signals → confidence=no_signals');
};

subtest 'correlate_signals() - all null signals returns no_signals' => sub {
    plan tests => 1;

    my @signals = (
        { name => 'branch',  null => 1, weight => 100 },
        { name => 'recency', null => 1, weight => 90 },
    );
    my $result = correlate_signals(\@signals);
    is($result->{confidence}, 'no_signals', 'all-null → no_signals');
};

subtest 'correlate_signals() - all signals agree → correlated' => sub {
    plan tests => 2;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '42', candidates => [{ task => '42', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '42', candidates => [{ task => '42', score => 80 }] },
    );
    my $result = correlate_signals(\@signals);
    is($result->{confidence}, 'correlated', 'all agree → correlated');
    is($result->{chosen_task}, '42', 'chosen_task = 42');
};

subtest 'correlate_signals() - signals disagree → uncorrelated' => sub {
    plan tests => 2;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '42', candidates => [{ task => '42', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '99', candidates => [{ task => '99', score => 80 }] },
    );
    my $result = correlate_signals(\@signals);
    is($result->{confidence}, 'uncorrelated', 'signals disagree → uncorrelated');
    ok(ref($result->{candidates}) eq 'ARRAY', 'candidates is arrayref');
};

subtest 'correlate_signals() - null signals ignored in agreement check' => sub {
    plan tests => 2;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '5', candidates => [{ task => '5', score => 100 }] },
        { name => 'worktree', null => 1, weight => 95 },   # null — ignored
    );
    my $result = correlate_signals(\@signals);
    is($result->{confidence}, 'correlated', 'null signal ignored → correlated');
    is($result->{chosen_task}, '5', 'chosen_task = 5');
};

#==============================================================================
# format_output() - pure function
#==============================================================================

subtest 'format_output() - conclusive output contains task fields' => sub {
    plan tests => 3;

    my $ctx = {
        current       => 'conclusive',
        confidence    => 'correlated',
        task_num      => '42',
        task_slug     => 'some-feature',
        phase         => 'f-implementation-exec',
    };
    my $output = format_output($ctx, 0);

    like($output, qr/current: conclusive/,            'contains current');
    like($output, qr/task_num: 42/,                   'contains task_num');
    like($output, qr/workflow_step: f-implementation-exec/, 'contains workflow_step');
};

subtest 'format_output() - inconclusive output contains plural fields' => sub {
    plan tests => 2;

    my $ctx = {
        current        => 'inconclusive',
        confidence     => 'no_signals',
        task_nums      => ['unknown'],
        task_slugs     => ['unknown'],
        phases         => ['unknown'],
        reasons        => ['none'],
        candidates     => 0,
    };
    my $output = format_output($ctx, 0);

    like($output, qr/current: inconclusive/, 'contains current: inconclusive');
    like($output, qr/candidates: 0/,         'contains candidates count');
};

# Task 289.4 AC11: safe values print byte for byte as before the output clamps.
my @FO_SIGNALS = ({ name => 'branch', weight => 100, null => 0, top => '3.1',
                    candidates => [{ task => '3.1', score => 100 }] },
                  { name => 'state', weight => 85, null => 1 });
my %FO_CTX = (
    conclusive   => { task_num => '3.1', task_slug => 'safe-slug', phase => 'f-implementation-exec',
                      confidence => 'correlated', current => 'conclusive', candidates => 1,
                      signals => \@FO_SIGNALS },
    inconclusive => { confidence => 'uncorrelated', current => 'inconclusive', candidates => 2,
                      task_nums => ['3', '4'], task_slugs => ['one', 'two'],
                      phases => ['a-task-plan', 'unknown'], reasons => ['branch', 'state'],
                      signals => \@FO_SIGNALS },
);
my $FO_BREAKDOWN = "Task Signals:\n  branch:         task 3.1 (score: 100, top of 1)\n  state:          null\n\n"
                 . "Correlation: ALL SIGNALS AGREE\n";
my %FO_WANT = (
    conclusive   => "current: conclusive\nconfidence: correlated\ntask_num: 3.1\ntask_slug: safe-slug\n"
                  . "phase: f-implementation-exec\nworkflow_step: f-implementation-exec\n",
    inconclusive => "current: inconclusive\nconfidence: uncorrelated\ntask_nums: 3,4\ntask_slugs: one,two\n"
                  . "phases: a-task-plan,unknown\nworkflow_steps: a-task-plan,unknown\ncandidates: 2\nreasons: branch,state\n",
);
my %FO_VERBOSE = (
    conclusive   => "Task: 3.1 (safe-slug)\nPhase: f-implementation-exec\nConfidence: correlated\n\n",
    inconclusive => "Task:  ()\nPhase: \nConfidence: uncorrelated\n\n",
);

subtest 'TC-2 (289.4 AC11): format_output literals, plain and verbose' => sub {
    plan tests => 4;
    local $SIG{__WARN__} = sub {};                 # the inconclusive breakdown has no task
    for my $k (sort keys %FO_CTX) {
        is(format_output($FO_CTX{$k}, 0), $FO_WANT{$k}, "$k, plain");
        is(format_output($FO_CTX{$k}, 1),
           "$FO_WANT{$k}\nSignal Breakdown:\n" . ('=' x 60) . "\n$FO_VERBOSE{$k}$FO_BREAKDOWN",
           "$k, verbose");
    }
};

#==============================================================================
# get_all_signals() - Tier C (needs filesystem, optionally git)
#==============================================================================

subtest 'get_all_signals() - returns 5 signals' => sub {
    plan tests => 1;

    my @signals = get_all_signals();
    is(scalar @signals, 5, 'returns 5 signals');
};

subtest 'get_all_signals() - each signal has required keys' => sub {
    plan tests => 1;

    my @signals = get_all_signals();
    my $all_ok = 1;
    for my $sig (@signals) {
        $all_ok = 0 unless exists $sig->{name} && exists $sig->{weight} && exists $sig->{null};
    }
    ok($all_ok, 'all signals have name, weight, null keys');
};

# Regression: task 78 — _get_progress_signal must not emit zero-score candidates.
# Before fix: completed tasks (score=0) appeared as progress candidates, causing
# non-deterministic task_num on every run. After fix: grep filters them out.
subtest 'get_all_signals() - progress candidates all have score > 0' => sub {
    plan tests => 1;

    my @signals = get_all_signals();
    my ($progress) = grep { $_->{name} eq 'progress' } @signals;
    my $all_positive = 1;
    if (defined $progress && !$progress->{null} && ref($progress->{candidates}) eq 'ARRAY') {
        for my $c (@{$progress->{candidates}}) {
            if (!defined $c->{score} || $c->{score} <= 0) {
                $all_positive = 0;
                last;
            }
        }
    }
    ok($all_positive, 'no zero-score candidates in progress signal');
};

#==============================================================================
# Subtask-aware regression suite (Task 166)
#
# D3 8-step ancestry-collapse predicate: each TC binds to a c-design-plan
# §Validation bullet. Each subtest chdir's into a tempdir fixture, asserts,
# then restores cwd before tempdir CLEANUP fires.
#==============================================================================

subtest 'TC-1: single-chain {28, 28.2} collapses to 28.2' => sub {
    plan tests => 2;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-parent',
        'implementation-guide/28-feature-parent/28.2-bugfix-child',
    ]);
    chdir $tmp;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '28',
          candidates => [{ task => '28', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '28.2',
          candidates => [{ task => '28.2', score => 80 }] },
    );
    my $result = correlate_signals(\@signals);

    chdir $saved;
    is($result->{confidence},  'correlated', 'ancestry-collapse → correlated');
    is($result->{chosen_task}, '28.2',       'chosen_task = 28.2 (deepest)');
};

subtest 'TC-2: multi-level chain {28, 28.2, 28.2.1} collapses to 28.2.1' => sub {
    plan tests => 2;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-p',
        'implementation-guide/28-feature-p/28.2-bugfix-c',
        'implementation-guide/28-feature-p/28.2-bugfix-c/28.2.1-chore-gc',
    ]);
    chdir $tmp;

    my @signals = (
        { name => 'branch',   null => 0, weight => 100, top => '28',
          candidates => [{ task => '28', score => 100 }] },
        { name => 'recency',  null => 0, weight => 90,  top => '28.2',
          candidates => [{ task => '28.2', score => 80 }] },
        { name => 'progress', null => 0, weight => 60,  top => '28.2.1',
          candidates => [{ task => '28.2.1', score => 50 }] },
    );
    my $result = correlate_signals(\@signals);

    chdir $saved;
    is($result->{confidence},  'correlated', 'multi-level chain → correlated');
    is($result->{chosen_task}, '28.2.1',     'chosen_task = 28.2.1 (deepest)');
};

subtest 'TC-3: tied deepest {28.2, 28.3} on disjoint branches → uncorrelated' => sub {
    plan tests => 1;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-p',
        'implementation-guide/28-feature-p/28.2-bugfix-a',
        'implementation-guide/28-feature-p/28.3-bugfix-b',
    ]);
    chdir $tmp;

    my @signals = (
        { name => 'recency',  null => 0, weight => 90, top => '28.2',
          candidates => [{ task => '28.2', score => 80 }] },
        { name => 'progress', null => 0, weight => 60, top => '28.3',
          candidates => [{ task => '28.3', score => 40 }] },
    );
    my $result = correlate_signals(\@signals);

    chdir $saved;
    is($result->{confidence}, 'uncorrelated', 'tied deepest disjoint → uncorrelated');
};

subtest 'TC-4: disjoint chains {28.2, 20} → uncorrelated' => sub {
    plan tests => 1;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/20-feature-a',
        'implementation-guide/28-feature-b',
        'implementation-guide/28-feature-b/28.2-bugfix-c',
    ]);
    chdir $tmp;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '20',
          candidates => [{ task => '20', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '28.2',
          candidates => [{ task => '28.2', score => 80 }] },
    );
    my $result = correlate_signals(\@signals);

    chdir $saved;
    is($result->{confidence}, 'uncorrelated', 'disjoint chains → uncorrelated');
};

# Task 308: a v2.0 candidate is never chosen and never an error. A heuristic
# vote for it is dropped; a deliberate one (branch) still disagrees, or the
# planning-write guard would allow on HEAD of a v2.0 branch.
subtest 'TC-308: a v2.0 candidate is never chosen; a branch vote for it still disagrees' => sub {
    plan tests => 6;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, ['implementation-guide/20-feature-a', 'implementation-guide/21-feature-old']);
    CWFTest::Fixtures::create_v20_task("$tmp/implementation-guide/21-feature-old", 'In Progress');
    chdir $tmp;
    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '20',
          candidates => [{ task => '20', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '21',
          candidates => [{ task => '21', score => 80 }] },
    );
    my $result = eval { correlate_signals(\@signals) };
    my $err = $@;
    my $only = eval { correlate_signals([$signals[1]]) };
    my $on_old = eval { correlate_signals([
        { name => 'branch',  null => 0, weight => 100, top => '21',
          candidates => [{ task => '21', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '20',
          candidates => [{ task => '20', score => 80 }] },
    ]) };
    chdir $saved;
    is($err, '', 'no exception');
    is($result && $result->{chosen_task}, '20', 'a recency vote for a v2.0 task is dropped');
    is($on_old && $on_old->{confidence}, 'uncorrelated', 'a branch vote for a v2.0 task still disagrees');
    is_deeply($on_old && $on_old->{candidates}, ['20'], 'the v2.0 task is no candidate');
    is_deeply($on_old && $on_old->{reasons}, ['recency', 'branch(v2.0)'],
              'the reasons name the v2.0 branch vote, so the result says why');
    is($only && $only->{confidence}, 'no_signals', 'a v2.0-only signal set has no candidate');
};

subtest 'TC-5: stale deepest (resolve_num undef) → uncorrelated, no exception' => sub {
    plan tests => 1;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-p',
    ]);
    chdir $tmp;

    # Signal references 28.2 but no such directory exists.
    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '28',
          candidates => [{ task => '28', score => 100 }] },
        { name => 'state',   null => 0, weight => 85,  top => '28.2',
          candidates => [{ task => '28.2', score => 85 }] },
    );
    my $result = eval { correlate_signals(\@signals) };
    my $err = $@;

    chdir $saved;
    is($result && $result->{confidence}, 'uncorrelated',
       "stale deepest → uncorrelated (no exception; \$@='$err')");
};

subtest 'TC-6: orphaned subtask (parent dir missing) → uncorrelated' => sub {
    plan tests => 1;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    # Subtask 28.2 exists as a top-level dir whose num implies a parent (28)
    # that is not present on disk anywhere → find_ancestors gates on task_exists
    # and returns empty, so 28 cannot be in A.
    _build_fixture($tmp, [
        'implementation-guide/28.2-bugfix-orphan',
    ]);
    chdir $tmp;

    my @signals = (
        { name => 'branch',  null => 0, weight => 100, top => '28',
          candidates => [{ task => '28', score => 100 }] },
        { name => 'recency', null => 0, weight => 90,  top => '28.2',
          candidates => [{ task => '28.2', score => 80 }] },
    );
    # A subtask number at the top level is a broken tree since Task 289.2.
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { correlate_signals(\@signals) };
    my $err = $@;

    chdir $saved;
    isa_ok($err, 'CWF::TaskPath::BrokenTree', 'orphaned subtask (no parent dir)');
};

subtest 'TC-8a: get_all_signals — recency surfaces subtask via descendant enumeration' => sub {
    plan tests => 1;

    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-p',
        'implementation-guide/28-feature-p/28.2-bugfix-c',
        'implementation-guide/30-chore-x',
    ]);

    # Touch a file inside the subtask dir so it has the most recent mtime.
    chdir $tmp;
    for my $rel ('implementation-guide/28-feature-p/a.md',
                 'implementation-guide/30-chore-x/a.md') {
        CWFTest::Fixtures::write_file($rel, "x\n");
    }
    # Make the subtask file newest.
    my $now = time();
    utime $now - 100, $now - 100, 'implementation-guide/28-feature-p/a.md';
    utime $now - 100, $now - 100, 'implementation-guide/30-chore-x/a.md';
    CWFTest::Fixtures::write_file('implementation-guide/28-feature-p/28.2-bugfix-c/a.md', "x\n");
    utime $now, $now, 'implementation-guide/28-feature-p/28.2-bugfix-c/a.md';

    my @signals = get_all_signals();
    my ($recency) = grep { $_->{name} eq 'recency' } @signals;

    chdir $saved;
    is($recency && $recency->{top}, '28.2',
       'recency top = 28.2 (descendant enumerated)');
};

subtest 'TC-8b: get_all_signals — progress includes subtask candidates' => sub {
    plan tests => 1;

    # This subtest exercises the enumeration through-signal: the progress
    # signal's candidate list, with descendant enumeration in place, may
    # include a subtask num. The strict assertion is on TC-8a (recency);
    # for progress we just verify the enumeration path does not throw and
    # returns a well-formed signal hash.
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/28-feature-p',
        'implementation-guide/28-feature-p/28.2-bugfix-c',
    ]);
    chdir $tmp;

    my @signals = get_all_signals();
    my ($progress) = grep { $_->{name} eq 'progress' } @signals;

    chdir $saved;
    ok(defined $progress && exists $progress->{null},
       'progress signal returns a well-formed hash after enumeration');
};

subtest 'TC-9: recency excludes a completed task even when newest-touched' => sub {
    plan tests => 1;

    # Regression for the false-uncorrelated leak (Task 171): a 100%-complete task
    # whose dir is the most-recently-touched must NOT win the recency signal.
    # Fixture is load-bearing — each task carries a real **Status** marker so
    # state_done reflects true completion (a bare "x" file would yield
    # state_done == 0 and pass even WITHOUT the fix).
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/40-feature-active',
        'implementation-guide/41-feature-done',
    ]);
    chdir $tmp;

    _write_status('implementation-guide/40-feature-active/f-implementation-exec.md',
                  'In Progress');   # state_done = 25 (live)
    # EVERY phase of the done task is Finished. Since Task 285 an absent phase
    # counts as 0%, so a lone Finished f- no longer reads 100 — which is the
    # completion the gate keys on.
    require CWF::WorkflowFiles::V21;
    _write_status("implementation-guide/41-feature-done/$_", 'Finished')
        for @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') };   # state_done = 100

    # Make the COMPLETED task the newest dir — the exact condition (merges,
    # commits, hash refreshes touch finished dirs) that produced the false top.
    my $now = time();
    utime $now - 100, $now - 100,
        'implementation-guide/40-feature-active/f-implementation-exec.md';
    utime $now, $now,
        'implementation-guide/41-feature-done/f-implementation-exec.md';

    my @signals = get_all_signals();
    my ($recency) = grep { $_->{name} eq 'recency' } @signals;

    chdir $saved;
    is($recency && $recency->{top}, '40',
       'recency top = 40 (live task); completed 41 gated out despite newest mtime');
};

subtest 'TC-10: recency retains a fresh/live task (no over-filter)' => sub {
    plan tests => 1;

    # Boundary guard against the rejected state_achievable == 0 predicate: a
    # fresh To-Do task (state_done = 0) is live work and must stay a candidate
    # even when it is the newest dir.
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [
        'implementation-guide/50-feature-fresh',
        'implementation-guide/51-feature-other',
    ]);
    chdir $tmp;

    _write_status('implementation-guide/50-feature-fresh/f-implementation-exec.md',
                  'To-Do');         # state_done = 0 (fresh, live)
    _write_status('implementation-guide/51-feature-other/f-implementation-exec.md',
                  'In Progress');   # state_done = 25 (live)

    my $now = time();
    utime $now - 100, $now - 100,
        'implementation-guide/51-feature-other/f-implementation-exec.md';
    utime $now, $now,
        'implementation-guide/50-feature-fresh/f-implementation-exec.md';

    my @signals = get_all_signals();
    my ($recency) = grep { $_->{name} eq 'recency' } @signals;

    chdir $saved;
    is($recency && $recency->{top}, '50',
       'recency top = 50 (fresh task retained — guard excludes only completed)');
};

#==============================================================================
# A cancelled task is no candidate of recency or progress (Task 330). Task 9 is
# the current one; task 3 is lower-numbered and touched more recently.
#==============================================================================

# Write task directory $name afresh: %$status maps a phase letter to its status.
sub _put_task {
    my ($name, $secs_ago, $status) = @_;
    require CWF::WorkflowFiles::V21;
    my $dir = "implementation-guide/$name";
    File::Path::remove_tree($dir);
    File::Path::make_path($dir);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files('feature') }) {
        my $s = $status->{ substr($f, 0, 1) } // next;
        _write_status("$dir/$f", $s);
        utime time() - $secs_ago, time() - $secs_ago, "$dir/$f" or die "utime $dir/$f: $!";
    }
    return $dir;
}

# Run $body inside a git repo whose task 9 is on its branch and on the stack.
sub _in_current_task_repo {
    my ($body) = @_;
    local %ENV = %ENV;
    CWFTest::Fixtures::isolate_git(File::Temp::tempdir(CLEANUP => 1));
    my $repo = CWFTest::Fixtures::create_git_repo(File::Temp::tempdir(CLEANUP => 1))
        or plan skip_all => 'no git';
    my $saved = Cwd::getcwd();
    chdir $repo or die "chdir $repo: $!";
    my $ok = eval {
        my $dir = _put_task('9-bugfix-current', 600,
            { (map { $_ => 'Finished' } 'a' .. 'd'), (map { $_ => 'Backlog' } qw(e f g j)) });
        utime time() - 500, time() - 500, "$dir/d-implementation-plan.md" or die "utime: $!";
        CWFTest::Fixtures::write_file('.cwf/task-stack', "9-bugfix-current\n");
        CWFTest::Fixtures::git_must('.', 'checkout', '-q', '-b', 'bugfix/9-current');
        $body->();
        1;
    };
    my $err = $@;
    chdir $saved or die "chdir $saved: $!";
    die $err unless $ok;
    done_testing();
}

sub _infer { CWF::TaskContextInference::infer_task_context() }

sub _is_conclusive {
    my ($what) = @_;
    my $ctx = _infer();
    is($ctx->{current}, 'conclusive', "$what: conclusive") or diag $ctx->{output};
    is($ctx->{task_num}, '9', "$what: on the current task");
    return $ctx;
}

sub _names_both {
    my ($what, $other) = @_;
    my $ctx = _infer();
    is_deeply($ctx->{task_nums}, [$other // '3', '9'], "$what: inconclusive, naming both")
        or diag $ctx->{output};
}

my %ALL_BACKLOG = map { $_ => 'Backlog' } qw(b c d e f g j);

subtest 'Task 330 TC-1: a cancelled stub does not hide the current task' => sub {
    _in_current_task_repo(sub {
        _put_task('3-bugfix-other', 60, { a => 'Cancelled' });
        is(_is_conclusive('stub')->{phase}, 'd-implementation-plan', 'the phase is task 9\'s newest');
    });
};

# Task 3 scores the same progress as task 9, and the lower number wins the tie:
# so this fails if either signal forgets the rule.
subtest 'Task 330 TC-2: a full cancelled task does not either' => sub {
    _in_current_task_repo(sub {
        for my $case (
            ['mixed', { %ALL_BACKLOG, a => 'Cancelled', c => 'To-Do', d => 'Skipped', e => 'Cancelled' }],
            ['mostly Cancelled', { (map { $_ => 'Cancelled' } 'a' .. 'g'), j => 'Backlog' }],
        ) {
            _put_task('3-bugfix-other', 60, $case->[1]);
            _is_conclusive($case->[0]);
        }
    });
};

subtest 'Task 330 TC-3: a cancelled plan beside recorded work still counts' => sub {
    _in_current_task_repo(sub {
        for my $status ('Finished', 'In Progress', 'Testing', 'Blocked') {
            _put_task('3-bugfix-other', 60, { %ALL_BACKLOG, a => 'Cancelled', b => $status });
            _names_both("a later phase $status");
        }
        _put_task('3-bugfix-other', 60, { %ALL_BACKLOG, a => 'Finished', b => 'Cancelled' });
        _names_both('a Finished plan, a later phase Cancelled');
    });
};

subtest 'Task 330 TC-4: a phase file that cannot be judged keeps the task counted' => sub {
    _in_current_task_repo(sub {
        my $stub = sub { _put_task('3-bugfix-other', 60, { a => 'Cancelled' }) };
        my $dir = $stub->();
        _write_status('elsewhere.md', 'Cancelled');
        SKIP: {
            skip 'symlink unsupported', 1
                unless eval { symlink('../../elsewhere.md', "$dir/c-design-plan.md") };
            _names_both('symlinked');
        }

        $stub->();
        SKIP: {
            skip 'chmod 0000 is not enforced here', 1
                unless CWFTest::Fixtures::permissions_enforced($dir);
            _write_status("$dir/c-design-plan.md", 'Cancelled');
            chmod 0000, "$dir/c-design-plan.md" or die "chmod: $!";
            _names_both('unreadable');
        }

        $stub->();
        CWFTest::Fixtures::write_file("$dir/c-design-plan.md", "# no status here\n");
        _names_both('no recognised status');

        $stub->();
        _write_status("$dir/h-rollout.md", 'In Progress');   # a bugfix has no h-
        _names_both('In Progress, outside the type\'s set');

        File::Path::remove_tree($dir);
        _put_task('3-nosuchtype-other', 60, { a => 'Cancelled' });
        local $SIG{__WARN__} = sub { };   # the layout warns that it cannot tell
        _names_both('a type with no phase set');
    });
};

subtest 'Task 330 TC-5: a stray task that is not cancelled still shows' => sub {
    _in_current_task_repo(sub {
        _put_task('3-bugfix-other', 60, { %ALL_BACKLOG, a => 'Finished', b => 'In Progress' });
        _names_both('started, not ended');
        _put_task('3-bugfix-other', 60, { %ALL_BACKLOG, a => 'Backlog' });
        _names_both('never started');
    });
};

subtest 'Task 330 TC-6: the task ranked below a cancelled one takes the vote' => sub {
    _in_current_task_repo(sub {
        _put_task('3-bugfix-other', 60, { (map { $_ => 'Cancelled' } 'a' .. 'g'), j => 'Backlog' });
        _put_task('5-bugfix-started', 120, { (map { $_ => 'Finished' } 'a' .. 'e'), f => 'Backlog' });
        is(_signal($_)->{top}, '5', "$_ names task 5") for qw(recency progress);
        _names_both('cancelled 3 above started 5', '5');
    });
};

subtest 'Task 330 TC-7: the branch still names a cancelled task' => sub {
    _in_current_task_repo(sub {
        _put_task('3-bugfix-other', 60, { a => 'Cancelled' });
        CWFTest::Fixtures::git_must('.', 'checkout', '-q', '-b', 'bugfix/3-other');
        is(_signal('branch')->{top}, '3', 'the branch signal names 3');
    });
};

subtest 'Task 330 TC-8: a cancelled task reads as one that is not there' => sub {
    _in_current_task_repo(sub {
        for my $where ('on the branch and stack', 'on neither') {
            if ($where eq 'on neither') {
                CWFTest::Fixtures::git_must('.', 'checkout', '-q', '--detach');
                unlink '.cwf/task-stack' or die "unlink: $!";
            }
            my $dir = _put_task('3-bugfix-other', 60, { a => 'Cancelled' });
            my $with = _infer()->{output};
            File::Path::remove_tree($dir);
            is($with, _infer()->{output}, "$where: same output");
        }
    });
};

subtest 'Task 330 TC-11: a FIFO phase file neither blocks nor hides the task' => sub {
    require POSIX;
    _in_current_task_repo(sub {
        my $dir = _put_task('3-bugfix-other', 60, { a => 'Cancelled' });
        SKIP: {
            skip 'mkfifo unsupported', 2 unless POSIX::mkfifo("$dir/c-design-plan.md", 0600);
            # The signals, not infer_task_context, whose own eval would take the timeout.
            my $recency = eval {
                local $SIG{ALRM} = sub { die "timeout\n" };
                alarm 20;
                my $s = _signal('recency');
                alarm 0;
                $s;
            };
            is($@, '', 'returns within the alarm');
            is($recency && $recency->{top}, '3', 'the task still counts');
        }
    });
};

subtest 'Task 330 TC-12: a task with no status, or no files, still counts' => sub {
    _in_current_task_repo(sub {
        my $dir = _put_task('3-bugfix-other', 60, {});
        _names_both('empty directory');
        CWFTest::Fixtures::write_file("$dir/a-task-plan.md", "# no status here\n");
        _names_both('no recognised status');
    });
};

#==============================================================================
# Deterministic ties (Task 288, FR8). Five tied tasks, so a hash-ordered winner
# is the lowest number by luck at most one time in five.
#==============================================================================

my @TIED = qw(9 40 7 30 12);

# Build the tied tasks in a tempdir, run $body there, return what it returns.
sub _in_tied_fixture {
    my ($status, $body) = @_;
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $saved = Cwd::getcwd();
    _build_fixture($tmp, [map { "implementation-guide/$_-feature-t$_" } @TIED]);
    chdir $tmp or die "chdir $tmp: $!";
    _write_status("implementation-guide/$_-feature-t$_/f-implementation-exec.md", $status)
        for @TIED;
    my @r = eval { $body->() };
    my $err = $@;
    chdir $saved or die "chdir $saved: $!";
    die $err if $err;
    return @r;
}

sub _signal { my ($name) = @_; my ($s) = grep { $_->{name} eq $name } get_all_signals(); $s }

sub _age { my ($secs, @nums) = @_; my $t = time() - $secs;
           for (@nums) { my $f = "implementation-guide/$_-feature-t$_/f-implementation-exec.md";
                         utime $t, $t, $f or die "utime $f: $!" } }

subtest 'TC-I1: every task aged ~12 h -> the recency signal is null' => sub {
    plan tests => 1;
    my ($r) = _in_tied_fixture('In Progress', sub { _age(12 * 3600, @TIED); _signal('recency') });
    ok($r->{null}, 'no zero-score candidate is offered as top');
};

subtest 'TC-I2: equal recency -> the lower task number, every time' => sub {
    plan tests => 1;
    my @tops = _in_tied_fixture('In Progress', sub {
        _age(60, @TIED);
        map { _signal('recency')->{top} } 1 .. 10;
    });
    is_deeply([sort { $a <=> $b } keys %{{ map { $_ => 1 } @tops }}], ['7'],
              'recency top is 7 on all 10 calls');
};

subtest 'TC-I3: a recent task beats old ones (guard)' => sub {
    plan tests => 1;
    my ($r) = _in_tied_fixture('In Progress', sub {
        _age(12 * 3600, grep { $_ ne '30' } @TIED);
        _age(0, '30');
        _signal('recency');
    });
    is($r->{top}, '30', 'the recently touched task is top');
};

subtest 'TC-I4: equal progress -> the lower task number, every time' => sub {
    plan tests => 1;
    my @tops = _in_tied_fixture('In Progress', sub { map { _signal('progress')->{top} } 1 .. 10 });
    is_deeply([sort { $a <=> $b } keys %{{ map { $_ => 1 } grep { defined } @tops }}], ['7'],
              'progress top is 7 on all 10 calls');
};

# Task 289.2 TC-6.7: a phase file is read only if it is a regular file, by
# O_NOFOLLOW/O_NONBLOCK open: a symlink is not read, and a FIFO cannot block.
subtest 'Task 289.2 TC-6.7: no symlinked or FIFO phase file is read' => sub {
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $dir = "$tmp/5-feature-p";
    File::Path::make_path($dir);
    _write_status("$tmp/elsewhere.md", 'In Progress');
    symlink "$tmp/elsewhere.md", "$dir/a-task-plan.md" or die "symlink: $!";
    _write_status("$dir/c-design-plan.md", 'Finished');
    require POSIX;
    plan skip_all => 'mkfifo unsupported' unless POSIX::mkfifo("$dir/b-requirements-plan.md", 0600);
    plan tests => 2;
    my $step = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 5;
        my $s = CWF::TaskContextInference::_infer_phase($dir);
        alarm 0;
        $s;
    };
    is($@, '', 'returns within the alarm: the FIFO does not block');
    is($step, 'c-design-plan', 'the symlinked In Progress plan is not read; the regular file is');
};

subtest 'Task 289.2 (exec review): an empty Status line does not borrow the next line' => sub {
    plan tests => 1;
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $dir = "$tmp/5-feature-p";
    File::Path::make_path($dir);
    CWFTest::Fixtures::write_file("$dir/a-task-plan.md",
        "## Status\n**Status**:\nIn Progress is not this line's status\n");
    _write_status("$dir/b-requirements-plan.md", 'In Progress');
    is(CWF::TaskContextInference::_infer_phase($dir), 'b-requirements-plan',
       'the In Progress match stays on its line');
};

# Task 289.2 (S4): both catch-all evals pass a broken tree on, so the write guard
# can deny it by its own token, including a breach met only while resolving the
# stack top.
subtest 'Task 289.2: a broken tree is not read as an inference error' => sub {
    plan tests => 2;
    my $obj = CWF::TaskPath::BrokenTree->new([ { rule => 'duplicate', entry => '5.1-x-y', level => '/ig' } ]);
    no warnings 'redefine';
    {
        local *CWF::TaskStack::check = sub { die $obj };
        eval { CWF::TaskContextInference::_get_state_file_signal() };
        is($@, $obj, 'met resolving the stack top: rethrown, not a signal error');
    }
    {
        local *CWF::TaskContextInference::get_all_signals = sub { die $obj };
        local $SIG{__WARN__} = sub { };
        eval { CWF::TaskContextInference::infer_task_context() };
        is($@, $obj, 'met anywhere in inference: rethrown, not confidence error');
    }
};

# Task 289.4 (TC numbers: its e-testing-plan.md).
subtest 'TC-15 (AC6): an unsafe slug or phase is withheld from the output' => sub {
    local $SIG{__WARN__} = sub {};
    my %c = (%{ $FO_CTX{conclusive} }, task_slug => "x\e[2J", phase =>"a-\e]0;t\a");
    my %i = (%{ $FO_CTX{inconclusive} }, task_slugs => ['one', "t\e[31m"], phases => ["s\e", 'unknown']);
    for my $v (0, 1) {
        my $c = format_output(\%c, $v);
        unlike($c, qr/[\e\a]/, "conclusive, verbose $v: no control byte");
        like($c, qr/^task_slug: \(withheld\)\nphase: \(withheld\)\nworkflow_step: \(withheld\)$/m,
             "conclusive, verbose $v: withheld");
        my $i = format_output(\%i, $v);
        unlike($i, qr/[\e\a]/, "inconclusive, verbose $v: no control byte");
        like($i, qr/^task_slugs: one,\(withheld\)\nphases: \(withheld\),unknown\nworkflow_steps: \(withheld\),unknown$/m,
             "inconclusive, verbose $v: withheld");
    }
    like(format_output(\%c, 1), qr/^Task: 3\.1 \(\(withheld\)\)\nPhase: \(withheld\)$/m,
         'the verbose breakdown too');
    done_testing();
};

subtest 'TC-16 (AC2): a symlink does not date a task directory' => sub {
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    my $dir = "$tmp/5-feature-p";
    File::Path::make_path($dir);
    _write_status("$dir/a-task-plan.md", 'Finished');
    _write_status("$tmp/elsewhere.md", 'Finished');
    utime 1_700_000_000, 1_700_000_000, "$dir/a-task-plan.md";
    utime 1_800_000_000, 1_800_000_000, "$tmp/elsewhere.md";
    plan skip_all => 'symlink unsupported' unless eval { symlink("$tmp/elsewhere.md", "$dir/b-link.md") };
    plan tests => 1;
    is(CWF::TaskContextInference::_get_dir_max_mtime($dir), 1_700_000_000, 'the newest regular file');
};

subtest 'TC-17 (AC8): an unreadable task directory is left out, with one warning' => sub {
    require CWFTest::Fixtures;
    my $tmp = File::Temp::tempdir(CLEANUP => 1);
    plan skip_all => 'chmod 0000 is not enforced here' unless CWFTest::Fixtures::permissions_enforced($tmp);
    for my $case (['5-feature-p', 0000], ['6-feature-q', 0400], ["7-feature-r\e[31m", 0000]) {
        my ($name, $mode) = @$case;
        my $dir = "$tmp/$name";
        File::Path::make_path($dir);
        _write_status("$dir/a-task-plan.md", 'In Progress');
        my $g = CWFTest::Fixtures::mode_guard($dir);
        chmod $mode, $dir or die "chmod: $!";
        my @w;
        local $SIG{__WARN__} = sub { push @w, $_[0] };
        my $what = sprintf '%04o%s', $mode, ($name =~ /\e/ ? ', ESC-named' : '');
        is(CWF::TaskContextInference::_get_dir_max_mtime($dir), undef, "$what: no mtime");
        is(CWF::TaskContextInference::_infer_phase($dir), 'unknown', "$what: no step");
        is(scalar @w, 1, "$what: one warning across both") or diag explain \@w;
        like($w[0] // '', qr/cannot (?:read|search) \S.*; it is left out of inference/, "$what: says so");
        unlike($w[0] // '', qr/\e/, "$what: no raw control byte");
    }
    done_testing();
};

done_testing();
