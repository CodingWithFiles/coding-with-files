#!/usr/bin/env perl
#
# task-state.t - Unit tests for TaskState.pm
#
# Tests both retrospective (state_done) and prospective (state_achievable)
# task state measurements.
#

use strict;
use warnings;
# The disposition heading carries an em dash, so the fixtures and the patterns
# they are matched against must both be CHARACTERS. Without this the source's
# em dash is three bytes and never matches the decoded text read back.
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Basename qw(dirname);
use Cwd ();
use Digest::SHA ();

CWFTest::Fixtures::tap_utf8();

# Add library path
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

# Load TaskState module
BEGIN { use_ok('CWF::TaskState', qw(state_done state_achievable status_percent status_get)) }

# Named rather than relied on transitively: one subtest asserts the split
# between compare()'s `present` and _get_all_statuses' `files_seen`, so it reads
# the owner directly.
use CWF::TaskLayout ();
use CWF::IO ();
use CWFTest::Fixtures qw(sealed_disposition);

#==============================================================================
# HELPER FUNCTIONS
#==============================================================================

# Create a temporary task directory with workflow files
sub create_test_task {
    my ($task_type, @statuses) = @_;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-$task_type-test-task";
    make_path($task_dir);

    # Create workflow files based on task type
    my @files;
    if ($task_type eq 'feature') {
        @files = qw(a-plan.md b-requirements.md c-design.md d-implementation.md
                   e-testing.md f-rollout.md g-maintenance.md h-retrospective.md);
    } elsif ($task_type eq 'bugfix') {
        @files = qw(a-plan.md c-design.md d-implementation.md e-testing.md h-retrospective.md);
    }

    # Create files with status markers
    for (my $i = 0; $i < @files && $i < @statuses; $i++) {
        my $file = "$task_dir/$files[$i]";
        CWFTest::Fixtures::write_file($file,
            "# Test Workflow File\n\n## Status\n**Status**: $statuses[$i]\n");
    }

    return $task_dir;
}

#==============================================================================
# UTILITY FUNCTION TESTS
#==============================================================================

# Test status_percent mapping
subtest 'status_percent() - status value mapping' => sub {
    plan tests => 6;

    is(status_percent('Finished'), 100, 'Finished = 100%');
    is(status_percent('Testing'), 75, 'Testing = 75%');
    is(status_percent('In Progress'), 25, 'In Progress = 25%');
    is(status_percent('Blocked'), 15, 'Blocked = 15%');
    is(status_percent('To-Do'), 0, 'To-Do = 0%');
    is(status_percent('Backlog'), 0, 'Backlog = 0%');
};

# Task 294 D5: undef means unrecognised, 0 means recognised at 0%.
subtest 'TC-S1..S4: status_percent tells unknown from 0%' => sub {
    my @warned;
    local $SIG{__WARN__} = sub { push @warned, @_ };
    is(status_percent($_), undef, (defined $_ ? "'$_'" : 'undef') . ' is unrecognised')
        for undef, '', 'Gibberish';
    is_deeply(\@warned, [], 'with no warning');
    is(status_percent('finished'), 100, 'case-insensitive: finished');
    is(status_percent('in progress'), 25, 'case-insensitive: in progress');
    is(status_percent('Backlog'), 0, 'Backlog is a defined 0');
    is(state_done(create_test_task('bugfix', 'Finished', 'Finished', 'Gibberish')),
       state_done(create_test_task('bugfix', 'Finished', 'Finished', 'Backlog')),
       'an unrecognised status scores 0 among recognised ones: progress does not rise');
};

# Test status_get from file
subtest 'status_get() - extract status from file' => sub {
    plan tests => 2;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $file = "$tmpdir/test.md";

    CWFTest::Fixtures::write_file($file, "# Test\n\n## Status\n**Status**: In Progress\n");

    is(status_get($file), 'In Progress', 'Extract status from file');
    is(status_get('/nonexistent'), 'Unknown', 'Unknown for missing file');
};

# Test _is_closed terminal-set predicate (single source of the terminal set)
subtest '_is_closed() - terminal status set' => sub {
    plan tests => 5;

    ok(CWF::TaskState::_is_closed('Finished'),  'Finished is terminal');
    ok(CWF::TaskState::_is_closed('Skipped'),   'Skipped is terminal');
    ok(CWF::TaskState::_is_closed('Cancelled'), 'Cancelled is terminal');
    ok(!CWF::TaskState::_is_closed('Backlog'),     'Backlog is not terminal');
    ok(!CWF::TaskState::_is_closed('In Progress'), 'In Progress is not terminal');
};

#==============================================================================
# STATE_DONE TESTS (Retrospective - MIN Bottleneck)
#==============================================================================

subtest 'state_done() - blocked task (Task 11 scenario)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('bugfix', 'Finished', 'Finished', 'Blocked', 'Blocked', 'Blocked');
    is(state_done($task_dir), 25, 'Blocked task shows 25% (bottleneck with base adjustment)');
};

subtest 'state_done() - all finished task' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', ('Finished') x 8);
    is(state_done($task_dir), 100, 'All finished = 100%');
};

subtest 'state_done() - all backlog task' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', ('Backlog') x 8);
    is(state_done($task_dir), 0, 'All backlog = 0%');
};

subtest 'state_done() - mixed progress task' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', 'Finished', 'Testing', 'In Progress', 'Backlog', 'Backlog', 'Backlog', 'Backlog', 'Backlog');
    is(state_done($task_dir), 25, 'Mixed progress bottlenecks at 25% with base adjustment');
};

subtest 'state_done() - one in progress only' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('bugfix', 'In Progress', 'Backlog', 'Backlog', 'Backlog', 'Backlog');
    is(state_done($task_dir), 25, 'Single In Progress = 25% with base');
};

#==============================================================================
# STATE_ACHIEVABLE TESTS (Prospective - Cliff Function)
#==============================================================================

subtest 'state_achievable() - blocked task (dormant, dampened)' => sub {
    plan tests => 1;

    # Blocked = 15% in CWF::TaskState; completion=25% (base), active_count=0 → DORMANT
    # state_achievable = int(25 * 0.3) = 7
    my $task_dir = create_test_task('bugfix', 'Finished', 'Finished', 'Blocked', 'Blocked', 'Blocked');
    is(state_achievable($task_dir), 7, 'Blocked task = 7% (dormant, completion=25%)');
};

subtest 'state_achievable() - active task (Task 32 scenario)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', ('In Progress') x 6, ('Backlog') x 2);

    # With 6 In Progress (25%) and 2 Backlog (0%):
    # state_done = 25% (bottleneck with base)
    # active_count = 6, is_workable = true
    # state_achievable = 25% (linear ramp)
    is(state_achievable($task_dir), 25, 'Active task = 25% work potential (linear ramp)');
};

subtest 'state_achievable() - near completion task' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('bugfix', 'Finished', 'Finished', 'Finished', 'Testing', 'To-Do');

    # With 3 Finished (100%), 1 Testing (75%), 1 To-Do (0%):
    # state_done = 25% (min=0 from To-Do, but base=25% since max>=25)
    # active_count = 1 (Testing), is_workable = true
    # state_achievable = 25% (linear ramp)
    # Note: To get 75%, all files must be at least 75% (no Backlog/To-Do)
    is(state_achievable($task_dir), 25, 'Near completion (with backlog) = 25% work potential');
};

subtest 'state_achievable() - actually near completion (75%)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('bugfix', 'Finished', 'Finished', 'Finished', 'Testing', 'Testing');

    # With 3 Finished (100%), 2 Testing (75%):
    # state_done = 75% (min=75 from Testing, base=25%, so result=75%)
    # active_count = 2 (Testing), is_workable = true
    # state_achievable = 75% (linear ramp - strong momentum!)
    is(state_achievable($task_dir), 75, 'Task at 75% completion = 75% work potential (strong momentum)');
};

subtest 'state_achievable() - complete task (cliff at 100%)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', ('Finished') x 8);
    is(state_achievable($task_dir), 0, 'Complete task = 0% work potential (cliff)');
};

subtest 'state_achievable() - fresh task (baseline)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', ('Backlog') x 8);

    # All Backlog: completion=0%, active_count=0, is_workable=true
    # state_achievable = 10 (fresh baseline)
    is(state_achievable($task_dir), 10, 'Fresh task = 10% work potential (baseline)');
};

subtest 'state_achievable() - dormant task (started but no active)' => sub {
    plan tests => 1;

    my $task_dir = create_test_task('feature', 'Finished', 'Finished', ('Backlog') x 6);

    # 2 Finished, 6 Backlog: completion=25% (with base), active_count=0
    # state_achievable = 25 * 0.3 = 7 (dampened)
    is(state_achievable($task_dir), 7, 'Dormant task = dampened work potential');
};

subtest 'state_achievable() - all blocked task' => sub {
    plan tests => 1;

    # Blocked=15%; all-Blocked: max=15<25 so base=0, progress=15; active_count=0
    # DORMANT: int(15 * 0.3) = 4
    my $task_dir = create_test_task('bugfix', ('Blocked') x 5);
    is(state_achievable($task_dir), 4, 'All blocked = 4% (dormant, completion=15%)');
};

#==============================================================================
# EDGE CASES
#==============================================================================

#==============================================================================
# D3's THREE ROWS (Task 265)
#
# Before this task all three collapsed into one `0`, and the whole point is that
# they are different answers. Each row gets its own subtest and its own fixture;
# testing two rows through one fixture is how the weaker one stops being tested.
#
#   row 1  phase set undeterminable                 state_done undef, achievable undef
#   row 2  set determined, no expected file yet      state_done 0,     achievable 10
#   row 3  files present, every status unparseable   state_done undef, achievable undef
#==============================================================================

# ROW 2 — THE ONE THAT MUST NOT MOVE. A fresh task is a real measurement over a
# known denominator, and reclassifying it as unknown would trade the old wrong
# answer for a new one. It is also the commonest shape in the tree, and the row
# a fast implementation flips by guarding on `@statuses` alone rather than on
# files_seen.
subtest 'D3 row 2: a fresh task is measured, not unknown' => sub {
    plan tests => 2;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-feature-empty";
    make_path($task_dir);

    is(state_done($task_dir), 0,
       'state_done = 0 — a measurement over a set that resolved fine');
    is(state_achievable($task_dir), 10,
       'state_achievable = 10 (FRESH), not undef');
};

# ROW 1 — the "no default to feature" rule (D6). Every previous copy of the type
# sniff ended `||= 'feature'`, so a directory name that does not parse was
# measured against somebody else's phase set and answered confidently.
subtest 'D3 row 1: an undeterminable phase set is unknown, and says so' => sub {
    plan tests => 3;

    my $tmpdir = tempdir(CLEANUP => 1);   # basename does not parse
    my @warnings;
    my ($done, $ach);
    {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        $done = state_done($tmpdir);
        $ach  = state_achievable($tmpdir);
    }
    is($done, undef, 'state_done = undef, not a confident 0');
    is($ach,  undef, 'state_achievable = undef');
    ok((grep { /does not carry a task type/ } @warnings),
       'and it is not silent about not knowing which set to measure');
};

# ROW 3 — the row with no diagnostic of its own before Task 265, and the one
# state_achievable got WRONG: its old guard was `unless @statuses`, which fires
# only on an empty list, so this row reached the arithmetic with an undef
# completion, warned twice, and fell through to 10 (FRESH).
subtest 'D3 row 3: files present but nothing parseable is unknown' => sub {
    plan tests => 3;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-feature-unparseable";
    make_path($task_dir);

    # Real, readable, expected files — with no **Status**: field at all, so
    # status_get answers Unknown for every one and @statuses comes back empty
    # exactly as it does for row 2. files_seen is what tells them apart.
    for my $name (qw(a-task-plan.md f-implementation-exec.md)) {
        CWFTest::Fixtures::write_file("$task_dir/$name", "# no status section here\n");
    }

    my $done = state_done($task_dir);
    is($done, undef, 'state_done = undef — the files are there, the statuses are not');
    isnt($done, 0,   'and specifically NOT the 0 that row 2 legitimately carries');
    is(state_achievable($task_dir), undef,
       'state_achievable = undef, not the 10 its old @statuses guard fell through to');
};

# TC-17 — no status recognised answers undef (unknown), not a confident 0.
# Reachable for real since Task 294: status_percent returns undef for an
# unrecognised status.
subtest 'D3: no recognised status answers undef, not 0' => sub {
    plan tests => 2;

    # Non-vacuity: the same shape with a real status measures, so the undef
    # below comes from the status, not from a row-2 or row-3 fixture.
    isnt(state_done(create_test_task('bugfix', 'In Progress', 'In Progress')), undef,
         'a recognised status measures');
    is(state_done(create_test_task('bugfix', 'Gibberish', 'Gibberish')), undef,
       'every status unrecognised => undef, folding into row 3 rather than 0');
};

# ROW 1, reached the OTHER way — and this is the end-to-end case the whole task
# exists for, so it is asserted through the real chain rather than through a
# shim: an unsupported task type on disk (C4) makes the phase set
# undeterminable, which makes the completion answer unknown.
#
# At the baseline commit this directory answered a confident 25%: C4 handed back
# the FEATURE set, the one file present parsed, and the wrong answer looked
# perfectly healthy all the way out.
subtest 'D3 row 1 via C4: an unsupported task type is unknown, not 25%' => sub {
    plan tests => 3;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-spike-unsupported-type";
    make_path($task_dir);
    # A parseable dirname with a well-formed type that is not supported, and the
    # v2.1 marker so the v2.1 backend answers.
    CWFTest::Fixtures::write_file("$task_dir/f-implementation-exec.md",
                                  "# f\n\n## Status\n\n**Status**: In Progress\n");

    my (@warnings, $done, $ach);
    {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        $done = state_done($task_dir);
        $ach  = state_achievable($task_dir);
    }

    is($done, undef, 'state_done = undef, not the 25% the feature set produced');
    is($ach,  undef, 'state_achievable = undef');
    ok((grep { /not a supported task type/ } @warnings),
       'and the operator is told which type, and how to add one that works');
};

# One owner of the word "present". Before this, _get_all_statuses ran its own
# -f loop while CWF::SubtaskGate consumed compare()'s lstat classification, so
# the two disagreed about the same file — and status_get FOLLOWS a symlink, so
# the disagreement was a way to inject a status into the completion metric.
subtest 'a symlinked phase file cannot inject a status' => sub {
    # The plan comes AFTER the symlink probe below: `plan tests` then
    # `plan skip_all` croaks "You tried to plan twice", which would turn the
    # graceful skip on a filesystem without symlinks into a hard failure.
    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-feature-symlinked";
    make_path($task_dir);

    CWFTest::Fixtures::write_file("$task_dir/f-implementation-exec.md",
                                  "# f\n\n## Status\n\n**Status**: Backlog\n");

    # A readable, Finished file outside the task, linked in under an expected
    # phase name. -f would count it; lstat does not.
    CWFTest::Fixtures::write_file("$tmpdir/elsewhere.md",
                                  "# elsewhere\n\n## Status\n\n**Status**: Finished\n");
    symlink("$tmpdir/elsewhere.md", "$task_dir/a-task-plan.md")
        or plan skip_all => 'symlinks unavailable on this filesystem';
    plan tests => 3;

    my $agg = CWF::TaskState::_get_all_statuses($task_dir);
    my $cmp = CWF::TaskLayout::compare($task_dir);

    ok(!(grep { $_ eq 'a-task-plan.md' } @{ $cmp->{present} }),
       'the symlink is not counted as an expected file PRESENT');
    ok(!(grep { $_ eq 'Finished' } @{ $agg->{statuses} }),
       'and its Finished status never reaches the completion metric');

    # files_seen is a DIFFERENT question from `present`, and this assertion is
    # the one that keeps them apart. The symlink is unreadable-as-a-phase-file
    # and on disk, and files_seen answers the second — see the row-3 subtest
    # below for what counting only `present` does to a directory of them.
    is($agg->{files_seen}, 2,
       'but it IS counted as something on disk');
};

# The all-symlink directory: `present` is empty and @statuses is empty, so
# counting files_seen from `present` alone put this in row 2 and answered a
# confident fresh 0% — the row D3 says must not move, moved by the planted
# symlink the presence rule was tightened to catch. It is row 3: the files are
# there, none of them is measurable.
subtest 'D3 row 3: a directory of symlinked phase files is unknown, not fresh'
    => sub {
    # Plan after the symlink probe -- see the sibling subtest above.
    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-feature-all-symlinks";
    make_path($task_dir);

    CWFTest::Fixtures::write_file("$tmpdir/elsewhere.md",
                                  "# elsewhere\n\n## Status\n\n**Status**: Finished\n");
    for my $name (qw(a-task-plan.md f-implementation-exec.md)) {
        symlink("$tmpdir/elsewhere.md", "$task_dir/$name")
            or plan skip_all => 'symlinks unavailable on this filesystem';
    }
    plan tests => 3;

    my $agg = CWF::TaskState::_get_all_statuses($task_dir);
    ok($agg->{files_seen} > 0,
       'the links are on disk, so files_seen is not the 0 that means "fresh"');

    my $done = state_done($task_dir);
    is($done, undef, 'state_done = undef — nothing here is measurable');
    isnt($done, 0,
         'and specifically NOT the confident fresh 0% of row 2');
};

subtest 'state_done() - nonexistent directory' => sub {
    plan tests => 1;

    # Nothing to measure against, so undef rather than 0 (Task 265). A missing
    # directory is not a task at 0%.
    is(state_done('/nonexistent/path'), undef,
       'Nonexistent directory = undef (unassessable, not 0%)');
};

subtest 'state_achievable() - nonexistent directory' => sub {
    plan tests => 1;

    my $got = state_achievable('/nonexistent/path');   # scalar context, per above
    is($got, undef, 'Nonexistent directory = undef (unassessable, not complete)');
};

# The contract's own hazard, asserted rather than assumed: `undef` in list
# context is a ONE-ELEMENT LIST CONTAINING UNDEF, which is TRUE. This is why the
# contract prohibits list context, and the test is here so a maintainer meets
# the reason rather than the rule.
subtest 'the list-context hazard the contract exists to prevent is real' => sub {
    plan tests => 2;

    my @r = state_done('/nonexistent/path');
    is(scalar @r, 1, 'list context yields one element, not none');
    ok(@r, 'and that list is TRUE — which is why consumers must use scalar context');
};

#==============================================================================
# CLIFF FUNCTION PROPERTIES
#==============================================================================

subtest 'state_achievable() - cliff function linear ramp' => sub {
    plan tests => 2;

    # Test that work potential increases linearly with completion for active tasks
    # Use In Progress (25%) and Testing (75%) — two unambiguous active states
    my $task_25 = create_test_task('bugfix', 'In Progress', 'In Progress', 'In Progress', 'In Progress', 'In Progress');
    my $task_75 = create_test_task('bugfix', 'Finished', 'Testing', 'Testing', 'Testing', 'Testing');

    # task_25: all In Progress (25%) → state_done=25%, state_achievable=25%
    # task_75: 1 Finished, 4 Testing (75%) → state_done=75%, state_achievable=75%
    my $wp_25 = state_achievable($task_25);
    my $wp_75 = state_achievable($task_75);

    cmp_ok($wp_25, '>', 0, 'Active task at 25% has positive work potential');
    cmp_ok($wp_75, '>', $wp_25, 'Work potential increases with completion (75% > 25%, linear ramp)');
};

subtest 'state_achievable() - blocked vs active distinction' => sub {
    plan tests => 1;

    # Two tasks with same completion, one blocked, one active
    my $blocked = create_test_task('bugfix', 'Finished', ('Blocked') x 4);
    my $active = create_test_task('bugfix', 'Finished', ('In Progress') x 4);

    my $wp_blocked = state_achievable($blocked);
    my $wp_active = state_achievable($active);

    cmp_ok($wp_active, '>', $wp_blocked, 'Active task has higher work potential than blocked');
};

#==============================================================================
# INTEGRATION TESTS
#==============================================================================

subtest 'Integration - Task 11 and Task 32 comparison' => sub {
    plan tests => 4;

    # Task 11: blocked (2 Finished, 3 Blocked)
    my $task11 = create_test_task('bugfix', 'Finished', 'Finished', 'Blocked', 'Blocked', 'Blocked');

    # Task 32: active (6 In Progress, 4 Backlog)
    my $task32 = create_test_task('feature', ('In Progress') x 6, ('Backlog') x 4);

    # Test state_done (retrospective)
    is(state_done($task11), 25, 'Task 11 completion = 25% (bottleneck)');
    is(state_done($task32), 25, 'Task 32 completion = 25% (bottleneck)');

    # Test state_achievable (prospective)
    # Task 11: Blocked=15%, so completion=25%, active_count=0 → DORMANT → int(25*0.3)=7
    is(state_achievable($task11), 7, 'Task 11 work potential = 7% (dormant, Blocked=15%)');
    is(state_achievable($task32), 25, 'Task 32 work potential = 25% (active)');
};

#==============================================================================
# THE PHASE-SET SEAM (Task 264)
#==============================================================================
#
# The two subtests that lived here pinned CWF::TaskState::phase_set — the
# context-identity of its answer and its C5 croak-catching. Task 265 retired
# that wrapper into CWF::TaskLayout::resolve, and both moved to t/tasklayout.t
# with it rather than being deleted: the conditions they cover are unchanged,
# only the owner is.

#==============================================================================
# plan_review_header_get / plan_review_states_get (Task 269)
#
# Both take CONTENT rather than a path: the caller reads HEAD's copy of the plan
# file, which never exists on disk.
#==============================================================================

# The skill writes `Run key: `<key>`` — BACKTICKED. An accessor returning the
# raw line remainder fails every hex bound its caller applies, so every real
# round would degrade to `not supplied` while synthetic un-backticked fixtures
# passed. The fixtures here use the skill's exact form.
sub plan_content {
    my (%o) = @_;
    my $c = "# Design\n\n## Task Reference\n- **Template Version**: 2.1\n\n## Goal\nx\n";
    if ($o{block}) {
        $c .= "\n## Plan Review — design\n\n";
        $c .= "Plan revision reviewed: `" . ('a' x 40) . "`\n" if $o{revision};
        $c .= "Run key: `$o{key}`\n" if defined $o{key};
        $c .= "\n### Security Review\n\n**State**: $o{state}\n\n"
            . "Report: `plan-reviews/design/$o{key}/security.md`\n"
            if $o{state};
    }
    $c .= "\n## Status\n**Status**: Finished\n";
    return $c;
}

subtest 'plan_review_header_get() - no block is distinguishable from a broken one' => sub {
    my ($found, $key) = CWF::TaskState::plan_review_header_get(plan_content());
    is($found, 0, 'no block: found_block is false');
    is($key, undef, 'no block: no run key');

    ($found, $key) = CWF::TaskState::plan_review_header_get(
        plan_content(block => 1, revision => 1));
    is($found, 1, 'block present with no Run key line: found_block is true');
    is($key, undef, '...and the key is undef');

    # The two must stay distinguishable: no block means FIRST ROUND, a block
    # with an unreadable key means a round happened and its identifier is
    # unusable. One overloaded undef would make the broken case read as benign.
    ok(1, 'the caller can tell the two apart from found_block alone');
};

subtest 'plan_review_header_get() - backticks are stripped' => sub {
    my (undef, $key) = CWF::TaskState::plan_review_header_get(
        plan_content(block => 1, key => '5f8912299daf', state => 'findings'));
    is($key, '5f8912299daf', 'the backticked value is returned bare');
    like($key, qr/\A[0-9a-f]{12}\z/, 'and it passes the caller\'s hex bound');
};

subtest 'plan_review_header_get() - the LAST block wins' => sub {
    my $c = plan_content(block => 1, key => '111111111111', state => 'findings');
    $c .= "\n## Plan Review — design\n\nRun key: `222222222222`\n";
    my (undef, $key) = CWF::TaskState::plan_review_header_get($c);
    is($key, '222222222222', 'a superseded block is evidence, not a record');
};

subtest 'plan_review_header_get() - a fenced heading does not match' => sub {
    my $c = "# Design\n\n```\n## Plan Review — design\nRun key: `deadbeefcafe`\n```\n";
    my ($found, $key) = CWF::TaskState::plan_review_header_get($c);
    is($found, 0, 'a `## Plan Review` inside a fence is not a block');
    is($key, undef, 'and no key is taken from it');
};

subtest 'plan_review_states_get() - states come from the plan block only' => sub {
    my $states = CWF::TaskState::plan_review_states_get(
        plan_content(block => 1, key => '5f8912299daf', state => 'findings'));
    is($states->{Security}{state}, 'findings', 'the recorded State is returned');
    is($states->{Security}{report},
       'plan-reviews/design/5f8912299daf/security.md', 'and its report pointer');

    is_deeply(CWF::TaskState::plan_review_states_get(plan_content()), {},
              'no block yields no states');

    # An exec record must not decide a plan phase's dispositions.
    my $exec = "# Exec\n\n## Security Review\n\n**State**: findings\n";
    is_deeply(CWF::TaskState::plan_review_states_get($exec), {},
              'the exec shape is not mistaken for a plan block');
};

subtest '_collect_review_states() - the (undef, {}) early-out is unchanged' => sub {
    # The range extraction was hoisted out of this sub; its signature, its
    # early-out and its callers are deliberately untouched.
    my @lines = split /^/, plan_content(block => 1, revision => 1);
    my ($shape, $states) = CWF::TaskState::_collect_review_states(\@lines);
    is($shape, undef, 'a block with no lens subsections still returns undef shape');
    is_deeply($states, {}, '...and an empty states map');

    @lines = split /^/, plan_content(block => 1, key => 'abcdefabcdef', state => 'no findings');
    ($shape, $states) = CWF::TaskState::_collect_review_states(\@lines);
    is($shape, 'plan', 'a block with a lens subsection is the plan shape');
    is($states->{Security}{state}, 'no findings', 'and carries its state');
};

#==============================================================================
# THE CODE-REVIEW DISPOSITION RECORD (Task 275)
#==============================================================================

my $WIN = 'window ' . ('a' x 40) . ' phase f production 1200 cap 1000 files 9';
# A waiver records the end it accepted unread (Task 302.2); a halt or a deferral
# takes the bare window.
my $WWIN = "$WIN end " . ('e' x 40) . ' kind waived';
sub win_for { return $_[0] eq 'waived' ? $WWIN : $WIN }

# A wf file with a Task Reference and a Status, which is what the writers meet.
#
# Under a PARSEABLE task directory, not a bare tempdir: a disposition record's
# identity is the task number and phase letter of its path, and a bare tempdir
# yields neither.
sub disposition_file {
    my ($body) = @_;
    $body //= '';
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $path = "$dir/f-implementation-exec.md";
    CWFTest::Fixtures::write_file($path, "# Exec\n\n## Task Reference\n- **Task ID**: internal-275\n\n"
            . "## Status\n**Status**: In Progress\n" . $body);
    return $path;
}

sub slurp_utf8 {
    my ($path) = @_;
    return CWFTest::Fixtures::must_read_text($path);
}

# The refusal KIND, which is the whole reason these are objects rather than
# strings. Returns undef when the call succeeded.
sub refusal_kind {
    my ($code) = @_;
    eval { $code->(); 1 } and return undef;
    my $e = $@;
    return ref $e ? $e->kind : "<unstructured: $e>";
}

subtest '_disposition_state() - one judgement names every kind, and a fence hides one'
    => sub {
    plan tests => 5;

    for my $kind (qw(halted waived deferred reviewed)) {
        my $f = sealed_disposition(disposition_file(), $kind);
        my $d = CWF::TaskState::_disposition_state([split /^/, slurp_utf8($f)], $f);
        is($d && $d->{kind}, $kind, "a sealed $kind record reads as $kind");
    }

    my $f = disposition_file("\n```\n## Changeset Review — Code (Halted)\n```\n");
    is(CWF::TaskState::_disposition_state([split /^/, slurp_utf8($f)], $f), undef,
       'and a heading inside a fence is documentation, not a record');
};

subtest 'code_review_disposition_set() - the halt, and what it refuses' => sub {
    plan tests => 9;

    my $f = disposition_file();
    ok(CWF::TaskState::code_review_disposition_set(
           $f, kind => 'halted', window => $WIN),
       'a halt is recorded');

    my $text = slurp_utf8($f);
    like($text, qr/^\#\# Changeset Review — Code \(Halted\)$/m, 'with its heading');
    like($text, qr/^\*\*State\*\*: halted$/m, 'and its state line');
    like($text, qr/^\Q$WIN\E$/m, 'carrying the window verbatim');
    like($text, qr/^digest [0-9a-f]{12}$/m, 'and a digest computed here');

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $f, kind => 'halted', window => $WIN,
           reason => 'why') }), 'usage',
       'a reason passed to a halt is refused, not silently dropped');

    # `phase` was required here until it was found to be validated and never
    # read. A caller still passing it was built against the contract where it
    # meant something, so it is refused rather than dropped — a silent ignore
    # would let that caller believe a reconciliation is still happening.
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           disposition_file(), phase => 'f', kind => 'halted', window => $WIN) }),
       'usage', 'the retired `phase` argument is refused, not ignored');

    # `clear` takes %args too, and reads only `reason`. Without the same guard it
    # is the one member of the family where `resaon => …` records no reason and
    # an old-contract `phase => 'f'` is quietly accepted.
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear(
           disposition_file(), resaon => 'typo') }),
       'usage', 'and clear refuses an unknown argument for the same reason');

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'reviewed',
           window => $WIN) }), 'usage', 'and so is an unknown kind');
};

subtest 'code_review_disposition_set() - the window grammar is anchored' => sub {
    my @bad = (
        ["$WIN\n",                  'a TRAILING NEWLINE — the fence-desync case'],
        ["$WIN\n```",               'a newline followed by a fence delimiter'],
        ['window deadbeef phase f production 1 cap 2 files 3', 'a short sha'],
        ['window ' . ('a' x 40) . ' phase f production 1 cap 2', 'a missing field'],
        ['phase f production 1 cap 2 files 3',                  'no leading keyword'],
        ["x $WIN",                                              'a prefix'],
        ['window ' . ('A' x 40) . ' phase f production 1 cap 2 files 3',
                                                                'upper-case hex'],
    );
    plan tests => scalar(@bad) + 1;

    for my $case (@bad) {
        my ($w, $why) = @$case;
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => 'halted', window => $w) }),
           'usage', "refused: $why");
    }

    ok(CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'halted', window => $WIN),
       'and the exact shape is accepted');
};

subtest 'code_review_disposition_set() - the reason may not be structure' => sub {
    my @bad = (
        ['~~~ split for reviewability', 'a tilde fence opener'],
        ['``` still too large',         'a backtick fence opener'],
        ['   ``` indented three',       'an opener indented three spaces'],
        ['## Security Review',          'a section heading'],
        ['# heading',                   'a heading of any level'],
        ['**State**: no findings',      'a bold run — a forged state line'],
        ["two\nlines",                  'a control character'],
        ['',                            'blank'],
        ['x' x 201,                     'over 200 characters'],
    );
    plan tests => scalar(@bad) + 3;

    for my $case (@bad) {
        my ($r, $why) = @$case;
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => 'waived',
               window => $WWIN, reason => $r) }), 'usage', "refused: $why");
    }

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'waived', window => $WWIN) }),
       'usage', 'and a waiver with no reason at all');

    # `` and ``` differ by one character and by whether the document survives.
    ok(CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'waived', window => $WWIN,
           reason => 'a `` code span is data, not a fence'),
       'a two-backtick span is admitted — the {3,} minimum is load-bearing');

    my $f = disposition_file();
    ok(CWF::TaskState::code_review_disposition_set(
           $f, kind => 'deferred', window => $WIN,
           reason => 'split into two commits'), 'an ordinary reason is admitted');
};

subtest 'code_review_disposition_set() - transitions' => sub {
    plan tests => 11;

    my %start = (halted   => {},
                 waived   => {reason => 'accepted: generated fixtures'},
                 deferred => {reason => 'split into two commits'});

    my $mk = sub {
        my ($kind) = @_;
        my $f = disposition_file();
        CWF::TaskState::code_review_disposition_set(
            $f, kind => $kind, window => win_for($kind), %{$start{$kind}});
        return $f;
    };

    ok(CWF::TaskState::code_review_disposition_set(
           $mk->('halted'), kind => 'waived', window => $WWIN,
           reason => 'accepted: generated fixtures'),
       'halted -> waived: the normal discharge');
    ok(CWF::TaskState::code_review_disposition_set(
           $mk->('halted'), kind => 'deferred', window => $WIN,
           reason => 'split into two commits'), 'halted -> deferred: likewise');

    # halt -> halt is the RESUME case and is allowed: refusing it would leave
    # the bar standing over a superseded window that the identity comparison and
    # the retrospective's surfacing both read as machine facts.
    my $moved = 'window ' . ('c' x 40) . ' phase f production 2500 cap 1000 files 40';
    my $re = $mk->('halted');
    ok(CWF::TaskState::code_review_disposition_set(
           $re, kind => 'halted', window => $moved),
       'halted -> halted: the resume re-halt');
    like(slurp_utf8($re), qr/\Q$moved\E/, '...and it replaces the stale window');

    for my $case (['waived', 'waived'],
                  ['deferred', 'deferred'], ['waived', 'deferred'],
                  ['deferred', 'waived']) {
        my ($from, $to) = @$case;
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               $mk->($from), kind => $to, window => win_for($to),
               %{$start{$to}}) }), 'transition', "$from -> $to is refused");
    }

    # ANY RECORD MAY BE SUPERSEDED BY A FRESH HALT (TC-20). Arriving at the
    # strictest state can never be a fail-open, and the superseded record is
    # kept as history rather than discarded.
    for my $from (qw(waived deferred)) {
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               $mk->($from), kind => 'halted', window => $WIN) }),
           undef, "$from -> halted is allowed");
    }
    my $rv = sealed_disposition(disposition_file(), 'reviewed');
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $rv, kind => 'halted', window => $WIN) }),
       undef, 'reviewed -> halted is allowed');
};

subtest 'code_review_disposition_set() - the section is replaced whole' => sub {
    plan tests => 4;

    my $f = disposition_file("\n## Lessons Learned\n\nnone yet\n");
    CWF::TaskState::code_review_disposition_set(
        $f, kind => 'halted', window => $WIN);
    CWF::TaskState::code_review_disposition_set(
        $f, kind => 'waived', window => $WWIN,
        reason => 'accepted: generated fixtures');

    my $text = slurp_utf8($f);
    my @heads = $text =~ /^(\#\# Changeset Review — Code \(\w+\))$/mg;
    is(scalar @heads, 1, 'exactly one disposition section survives');
    is($heads[0], '## Changeset Review — Code (Waived)', 'and it is the new one');
    # The section's own fenced block must not be mistaken for its end, or the
    # replacement leaves the old window and digest orphaned below it.
    is(scalar(() = $text =~ /^digest [0-9a-f]{12}$/mg), 1,
       'the fenced block went with it — section extent is the section rule\'s');
    like($text, qr/^\#\# Lessons Learned$/m, 'and a later section is untouched');
};

subtest 'code_review_disposition_set() - the file states it refuses to act on'
    => sub {
    plan tests => 3;

    my $two = disposition_file(
        "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n"
      . "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n");
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $two, kind => 'waived', window => $WWIN,
           reason => 'accepted') }), 'io',
       'two disposition sections: picking one silently is not safe');

    my $f = disposition_file();
    CWF::TaskState::code_review_disposition_set(
        $f, kind => 'halted', window => $WIN);
    edit_file($f, 'production 1200', 'production 12');
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $f, kind => 'waived', window => $WWIN,
           reason => 'accepted') }), 'io',
       'an edited record refuses — without a reader the digest is decorative');

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           '/nonexistent/nowhere.md', kind => 'halted',
           window => $WIN) }), 'io', 'an unreadable target is io, not usage');
};

subtest 'the disposition digest covers the record itself, not just the document'
    => sub {
    plan tests => 2;

    # The first shape of this digest excluded the whole section, and the section
    # runs to EOF — so an edited WINDOW, the field the whole identity check keys
    # on, was invisible to the binding it was supposed to be bound by.
    for my $case (['production 1200', 'production 12',        'the window record'],
                  ['accepted: generated', 'accepted: checked', 'the reason']) {
        my ($from, $to, $what) = @$case;
        my $f = disposition_file();
        CWF::TaskState::code_review_disposition_set(
            $f, kind => 'waived', window => $WWIN,
            reason => 'accepted: generated fixtures');

        my $text = slurp_utf8($f);
        $text =~ s/\Q$from\E/$to/ or die "fixture did not carry '$from'";
        CWFTest::Fixtures::write_file($f, $text);

        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear($f) }),
           'io', "an edit to $what is detected");
    }
};

subtest 'code_review_disposition_get() - a surfacing reader never skips' => sub {
    plan tests => 8;

    is(CWF::TaskState::code_review_disposition_get(disposition_file()), undef,
       'a file with no disposition reports none');

    my $f = disposition_file();
    CWF::TaskState::code_review_disposition_set(
        $f, kind => 'waived', window => $WWIN,
        reason => 'accepted: generated fixtures');
    my $got = CWF::TaskState::code_review_disposition_get($f);
    is($got->{kind}, 'waived', 'a waiver reports its kind');
    is($got->{window}, $WWIN, 'and its window, which is what makes it auditable');
    is($got->{why}, undef, 'with no failure class');

    # SILENT OMISSION IS THE FAILURE THAT MATTERS for a surfacing feature: a
    # waiver nobody sees has not, in any practical sense, been recorded. So each
    # unparsable shape reports AS unparsable rather than as absent.
    # Sealed, so the only thing it lacks is the window: a hand-typed section
    # would lack its digest too, and that is a different class.
    my $nowin = sealed_disposition(disposition_file(), 'halted', window => undef);
    is(CWF::TaskState::code_review_disposition_get($nowin)->{why}, '<no window>',
       'a section with no window is surfaced, not skipped');
    is(CWF::TaskState::code_review_disposition_get($nowin)->{kind}, 'halted',
       '...and still names what it is');

    my $two = disposition_file(
        "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n"
      . "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n");
    is(CWF::TaskState::code_review_disposition_get($two)->{why}, '<duplicated>',
       'two sections are surfaced as duplicated, never resolved by picking one');

    is(CWF::TaskState::code_review_disposition_get('/nonexistent/nowhere.md'),
       undef, 'and an absent file is absent, which is not a disposition');
};

subtest 'the reader uses the WRITER\'s window grammar, not a laxer one' => sub {
    plan tests => 4;

    # A laxer read-back is not a kindness. The wf file is hand-editable markdown
    # nobody write-protects, so a window line the writer would have refused whole
    # must not be read back as valid — and this value is printed verbatim into a
    # status line an agent reads. The first shape of this reader accepted
    # `window <40-hex> .*`, which let arbitrary trailing text through.
    for my $bad ('window ' . ('a' x 40) . ' and then some prose',
                 'window ' . ('a' x 40) . ' phase f production x cap 1 files 1',
                 'window deadbeef phase f production 1 cap 2 files 3') {
        # Resealed, so the window is the only thing wrong with it.
        my $f = reseal(disposition_file(
            "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n\n"
          . "accepted\n\n```text\n$bad\ndigest 000000000000\n```\n"));
        is(CWF::TaskState::code_review_disposition_get($f)->{why}, '<no window>',
           "a line the writer would refuse reads back as <no window>: $bad");
    }

    my $ok = disposition_file();
    CWF::TaskState::code_review_disposition_set(
        $ok, kind => 'halted', window => $WIN);
    is(CWF::TaskState::code_review_disposition_get($ok)->{window}, $WIN,
       'while a record this writer produced always reads back');
};

subtest 'a halt with no window still bars, and says so' => sub {
    plan tests => 4;

    # The changeset helper emits no `# breach` record on a run whose phase
    # letter it could not derive. Making the window unconditional left exactly
    # that run unable to record its halt — a fail-open, because an unrecorded
    # halt reads ROUND_COMPLETE and advances the anchor over unreviewed code.
    my $f = disposition_file();
    ok(CWF::TaskState::code_review_disposition_set(
           $f, kind => 'halted'),
       'a halt with no window is written');
    my $d = CWF::TaskState::_disposition_state([split /^/, slurp_utf8($f)], $f);
    ok($d->{kind} eq 'halted' && $d->{verified},
       'and it is a verified halt, which bars just as hard');

    my $got = CWF::TaskState::code_review_disposition_get($f);
    is($got->{why}, '<no window>', 'the absence is surfaced, not hidden');
    like(slurp_utf8($f), qr/^digest [0-9a-f]{12}$/m,
         'and the record is still bound to the file it sits in');

};

subtest 'a re-halt supersedes an unverified record; every other route may not' => sub {
    plan tests => 5;

    # The record is bound to its own lines, so a resumed phase that grew the file
    # leaves an honest halt verifying. What does not verify is a record that was
    # edited or is not this file's — and a re-halt over one is the route out:
    # the halt is the strictest state, so arriving at it can never be a
    # fail-open, and the unverified predecessor is kept as history.
    my $tampered = sub {
        my $f = disposition_file();
        CWF::TaskState::code_review_disposition_set(
            $f, kind => 'halted', window => $WIN);
        return edit_file($f, 'production 1200', 'production 12');
    };

    my $grown = disposition_file();
    CWF::TaskState::code_review_disposition_set(
        $grown, kind => 'halted', window => $WIN);
    CWFTest::Fixtures::write_file($grown, CWFTest::Fixtures::must_read_text($grown)
        . "\nthe phase was resumed and the file grew\n");
    is(CWF::TaskState::code_review_disposition_get($grown)->{verified}, 1,
       'a file that grew after the record still verifies');

    my $moved = 'window ' . ('c' x 40) . ' phase f production 2500 cap 1000 files 40';
    my $f = $tampered->();
    ok(CWF::TaskState::code_review_disposition_set(
           $f, kind => 'halted', window => $moved),
       'a re-halt over an edited record is written');
    like(slurp_utf8($f), qr/\Q$moved\E/, 'with the current measurement');
    like(slurp_utf8($f), qr/^superseded halted unverified$/m,
         'and the edited record is kept, marked unverified');

    # Waiving is acting ON what the record says, so it must still be able to
    # trust it.
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $tampered->(), kind => 'waived', window => $WWIN,
           reason => 'accepted') }), 'io',
       'but a WAIVER over an edited record is still refused');
};

subtest 'the ROUTES still require a measured window' => sub {
    plan tests => 2;

    # A waiver or a deferral is a decision ABOUT a window. One recorded without
    # the measurement is not auditable, which is the only thing a
    # self-certification has going for it.
    for my $kind (qw(waived deferred)) {
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => $kind,
               reason => 'accepted') }), 'usage', "$kind with no window is refused");
    }
};

subtest 'code_review_disposition_clear() - the review route (TC-15, TC-16, TC-17)'
    => sub {
    plan tests => 13;

    # A discharge LEAVES A RECORD. Removing the section left nothing to say the
    # phase was ever halted; `(Reviewed)` says it was, and that it was discharged.
    for my $kind (qw(halted deferred)) {
        my $f = sealed_disposition(disposition_file(), $kind);
        is(CWF::TaskState::code_review_disposition_clear($f), 1, "$kind is discharged");
        my $text = slurp_utf8($f);
        is(scalar(() = $text =~ /^\#\# Changeset Review — Code \((\w+)\)$/mg), 1,
           '...leaving exactly one section');
        like($text, qr/^\#\# Changeset Review — Code \(Reviewed\)$/m, '...headed (Reviewed)');
        is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
           '...which verifies');
    }

    my $w = sealed_disposition(disposition_file(), 'waived');
    my $before = slurp_utf8($w);
    is(CWF::TaskState::code_review_disposition_clear($w), 0,
       'a WAIVER survives the review recorded alongside it (FR6)');
    is(slurp_utf8($w), $before, '...byte-identical');

    # VERIFY BEFORE THE WAIVER SHORT-CIRCUIT. An edited `(Halted)` -> `(Waived)`
    # honoured as a waiver would remove the bar by editing a word.
    my $edited = edit_file(sealed_disposition(disposition_file(), 'halted'),
                           '(Halted)', '(Waived)');
    $before = slurp_utf8($edited);
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear($edited) }),
       'io', 'an edited halt passing as a waiver is refused, not returned 0');
    is(slurp_utf8($edited), $before, '...and the file is unchanged');

    my $twice = sealed_disposition(disposition_file(), 'halted');
    CWF::TaskState::code_review_disposition_clear($twice);
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear($twice) }),
       'transition', 'a second discharge is refused');
};

#==============================================================================
# THE DISPOSITION BINDING (Task 275.1)
#==============================================================================

sub spew_utf8 {
    my ($path, $text) = @_;
    CWFTest::Fixtures::write_file($path, $text);
    return $path;
}

# One substitution, dying if the fixture did not carry what the case edits: an
# edit that silently does nothing makes a tamper case pass as an honest one.
sub edit_file {
    my ($path, $from, $to) = @_;
    my $text = slurp_utf8($path);
    my $re = ref $from ? $from : qr/\Q$from\E/;
    $text =~ s/$re/$to/ or die "fixture $path did not carry $from";
    return spew_utf8($path, $text);
}

# A record the WRITER refuses to produce, hand-typed and then sealed by the
# library's own sealer, so the only thing wrong with it is what the case says.
sub reseal {
    my ($path) = @_;
    my @lines = split /^/, slurp_utf8($path);
    CWF::TaskState::_disposition_seal(\@lines, $path);
    return spew_utf8($path, join '', @lines);
}

sub state_of {
    my ($path) = @_;
    return CWF::TaskState::_disposition_state([split /^/, slurp_utf8($path)], $path);
}

# The record's own text: from its heading to end of file, where the writer puts it.
sub record_text {
    my ($path) = @_;
    my $text = slurp_utf8($path);
    $text =~ /(^\#\# Changeset Review — Code .*)\z/ms or die "no record in $path";
    return $1;
}

# A wf file whose round is COMPLETE, so any refusal or incompleteness comes
# from the disposition record and nothing else.
my @LENS = qw(Security Best-Practice Improvements Robustness Misalignment);
sub round_file {
    my (%state) = @_;
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $body = join '', map { "## $_ Review\n\n**State**: "
                            . ($state{$_} // 'no findings') . "\n\n" } @LENS;
    return spew_utf8("$dir/f-implementation-exec.md",
                     "# Exec\n\n## Task Reference\n- **Task ID**: internal-1\n\n"
                   . "${body}## Status\n**Status**: In Progress\n");
}

my $WF_HEAD = "# Exec\n\n## Task Reference\n- **Task ID**: internal-275\n\n"
            . "## Status\n**Status**: In Progress\n";

subtest 'TC-5: an absent or truncated integrity line does not verify' => sub {
    plan tests => 7;

    my $f = sealed_disposition(round_file(), 'waived');
    ok(CWF::TaskState::review_complete($f, undef, 'f'),
       'control: a verified waiver over a complete round is complete');

    edit_file($f, qr/^digest [0-9a-f]{12}\n/m, '');
    is(CWF::TaskState::code_review_disposition_get($f)->{why}, '<no digest>',
       'a deleted digest line reads <no digest>');
    is(scalar CWF::TaskState::closure_refusal($f, 'f'), 'disposition-unverified',
       '...and closure is refused for it');
    ok(!CWF::TaskState::review_complete($f, undef, 'f'),
       '...and the round is not complete');

    my $t = sealed_disposition(round_file(), 'waived');
    edit_file($t, qr/^```\n?\z/m, '');
    is(CWF::TaskState::code_review_disposition_get($t)->{why}, '<no digest>',
       'a deleted closing fence reads <no digest>');
    ok(defined scalar CWF::TaskState::closure_refusal($t, 'f'),
       '...and closure is refused (the unclosed fence is the floor that answers)');
    ok(!CWF::TaskState::review_complete($t, undef, 'f'), '...and it is not complete');
};

# Task 275.3, FR4. The disposition section's extent is section_bounds', so a
# heading that ends it before its fenced block — or a fence that never closes —
# leaves the block outside the section. Guards: each must read not verified, and
# nothing thrown on the way may turn into a pass. Resealed where the sealer will
# take the file, so a stale digest is not the only thing wrong with it.
subtest 'FR4 guards: a heading or an open fence between a disposition and its block' => sub {
    my %insert = (
        '# x'                         => "# x\n\n",
        'an unclosed opener'          => "~~~\n\n",
        'a second level-2 heading'    => "## Interloper\n\n",
    );
    plan tests => 3 * keys %insert;
    for my $name (sort keys %insert) {
        my $f = sealed_disposition(round_file(), 'waived');
        # The insert goes AFTER the state line, and the state line is respelled
        # literally rather than recovered through `$1`. `edit_file` substitutes a
        # plain string with no /e, so a `$1` written here interpolates at THIS
        # call site — from whatever matched last, anywhere — and not from the
        # match `edit_file` is about to make. It silently held the right text
        # only while some earlier match happened to leave it there.
        edit_file($f, qr/^\*\*State\*\*: waived\n/m,
                  "**State**: waived\n$insert{$name}");
        eval { reseal($f); 1 };

        my $state = eval { state_of($f) };
        ok(!($state && $state->{verified} && $state->{kind} eq 'waived'),
           "$name: the record does not read as a verified waiver");
        my $refusal = eval { scalar CWF::TaskState::closure_refusal($f, 'f') };
        ok($@ || defined $refusal, "$name: closure is refused (or throws), never passes");
        my $complete = eval { CWF::TaskState::review_complete($f, undef, 'f') };
        ok($@ || !$complete, "$name: and the round is not complete");
    }
};

subtest 'TC-28: window counts are ASCII digits (writer)' => sub {
    plan tests => 2;
    for my $digits (["\x{967}\x{968}\x{966}\x{966}", 'Devanagari'],
                    ["\x{FF11}\x{FF12}\x{FF10}\x{FF10}", 'fullwidth']) {
        my $w = 'window ' . ('a' x 40) . " phase f production $digits->[0] cap 1000 files 9";
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => 'halted', window => $w) }),
           'usage', "a window with $digits->[1] digits is refused");
    }
};

subtest 'TC-28: window counts are ASCII digits (reader)' => sub {
    plan tests => 1;
    my $w = 'window ' . ('a' x 40) . " phase f production \x{967}\x{968} cap 1000 files 9";
    my $f = reseal(disposition_file(
        "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n\n"
      . "```text\n$w\ndigest 000000000000\n```\n"));
    is(CWF::TaskState::code_review_disposition_get($f)->{why}, '<no window>',
       'a hand-written non-ASCII window reads <no window>');
};

subtest 'TC-1: an edit inside the record is detected' => sub {
    plan tests => 6;
    for my $case (['accepted: generated', 'accepted: checked', 'the reason'],
                  ['production 1200',     'production 12',     'the window'],
                  ['(Waived)',            '(Deferred)',        'the heading qualifier']) {
        my ($from, $to, $what) = @$case;
        my $f = sealed_disposition(disposition_file(), 'waived',
                                   window => $WWIN, reason => 'accepted: generated fixtures');
        edit_file($f, $from, $to);
        my $d = state_of($f);
        is($d->{verified}, 0, "an edit to $what does not verify");
        is($d->{why}, '<digest mismatch>', '...as <digest mismatch>');
    }
};

subtest 'TC-2: a record copied into another file is detected' => sub {
    plan tests => 4;

    my $root = tempdir(CLEANUP => 1);
    my %p = (
        parent  => "$root/275-bugfix-parent/f-implementation-exec.md",
        sibling => "$root/275-bugfix-parent/g-testing-exec.md",
        other   => "$root/276-bugfix-other/f-implementation-exec.md",
        subtask => "$root/275-bugfix-parent/275.1-bugfix-child/f-implementation-exec.md",
    );
    for my $p (values %p) {
        make_path(dirname($p));
        spew_utf8($p, $WF_HEAD);
    }

    sealed_disposition($p{parent}, 'waived');
    is(state_of($p{parent})->{verified}, 1, 'control: it verifies where it was written');
    my $record = record_text($p{parent});
    for my $to (qw(other subtask sibling)) {
        spew_utf8($p{$to}, slurp_utf8($p{$to}) . "\n$record");
        is(state_of($p{$to})->{why}, '<digest mismatch>',
           "copied verbatim into the $to file, it does not verify");
    }
};

subtest 'TC-3: edits outside the record leave it verifying' => sub {
    plan tests => 4;

    my $f = sealed_disposition(disposition_file(), 'waived');
    edit_file($f, '**Status**: In Progress', '**Status**: Finished');
    spew_utf8($f, slurp_utf8($f)
        . "\n" . join('', map { "## $_ Review\n\n**State**: no findings\n\n" } @LENS)
        . "## Actual Results\n\nDone.\n");
    is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
       'status changed and a review round and results written below: verifies');

    CWF::TaskState::anchor_set($f, 'b' x 40);
    CWF::TaskState::anchor_set($f, 'c' x 40);
    is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
       'the review anchor written and rewritten: verifies');

    edit_file($f, "# Exec\n", "# Exec\n\nSome prose added above.\n");
    is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
       'prose added above the record: verifies');
    is(state_of($f)->{verified}, 1, 'and the decoded read agrees with the byte read');
};

subtest 'the digest does not depend on how the file or the path was decoded' => sub {
    plan tests => 3;

    # Found at f-, through cwf-set-status: a path from @ARGV under -CA carries
    # the UTF-8 flag, lines read inside the module are bytes, and joining the
    # two before encoding hashed the heading's em dash double-encoded — the same
    # honest record verified in the test process and not in the helper.
    my $f = sealed_disposition(disposition_file(), 'waived');
    my @chars = split /^/, slurp_utf8($f);
    my @bytes = map { CWF::IO::encode_text($_) } @chars;
    my $flagged = $f;
    utf8::upgrade($flagged);
    ok(utf8::is_utf8(CWF::TaskState::_disposition_identity($flagged)),
       'precondition: the identity from a flagged path is flagged');
    is(CWF::TaskState::_disposition_state(\@bytes, $flagged)->{verified}, 1,
       'byte lines with a flagged path verify');
    is(CWF::TaskState::_disposition_state(\@chars, $flagged)->{verified}, 1,
       'decoded lines with a flagged path verify');
};

subtest 'TC-4: a record last in a file with no final newline survives an append' => sub {
    plan tests => 3;

    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $f = spew_utf8("$dir/f-implementation-exec.md", $WF_HEAD =~ s/\n\z//r);
    sealed_disposition($f, 'waived');
    unlike(slurp_utf8($f), qr/\n\z/, 'control: the file still has no final newline');

    spew_utf8($f, slurp_utf8($f) . "\nan appended line\n");
    is(state_of($f)->{verified}, 1, 'the closing fence gained a terminator: still verifies');
    is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
       '...by the byte read as well');
};

subtest 'TC-6: a second block or a second digest line is malformed' => sub {
    plan tests => 5;

    my $a = sealed_disposition(disposition_file(), 'waived');
    spew_utf8($a, slurp_utf8($a) . "\n```text\nmore\n```\n");
    is(state_of($a)->{why}, '<malformed>', 'a second fenced block in the section');

    my $b = sealed_disposition(disposition_file(), 'waived');
    edit_file($b, qr/^(?=digest [0-9a-f]{12}\n)/m, "digest 111111111111\n");
    is(state_of($b)->{why}, '<malformed>', 'a second digest line');

    # A forged supersession beside an honest record: surfaced, never trusted.
    my $c = sealed_disposition(disposition_file(), 'halted');
    spew_utf8($c, slurp_utf8($c) . "\n```text\nsuperseded waived\n```\n");
    my $d = state_of($c);
    is($d->{why}, '<malformed>', 'a second block carrying a supersession');
    is(scalar @{ $d->{superseded} }, 1, '...whose entry is surfaced');
    is($d->{superseded}[0]{verified}, 0, '...as unverified');
};

subtest 'TC-7: an identity that cannot be derived' => sub {
    plan tests => 9;

    my $bare = spew_utf8(tempdir(CLEANUP => 1) . '/f-implementation-exec.md',
        $WF_HEAD . "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n\n"
      . "```text\ndigest 000000000000\n```\n");
    is(state_of($bare)->{why}, '<no identity>', 'a bare tempdir reads <no identity>');

    my $before = slurp_utf8($bare);
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $bare, kind => 'halted') }), 'usage', 'set halted is refused');
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $bare, kind => 'waived', window => $WWIN,
           reason => 'accepted') }), 'usage', 'set waived is refused');
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear($bare) }),
       'usage', 'clear is refused');
    is(slurp_utf8($bare), $before, '...and the file is byte-identical');

    my $empty = spew_utf8(tempdir(CLEANUP => 1) . '/f-implementation-exec.md', $WF_HEAD);
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $empty, kind => 'halted') }), 'usage',
       'a record that could never verify is never written');

    # A RELATIVE path must not yield `.` as its task directory.
    my $f = disposition_file();
    my $orig = Cwd::getcwd();
    chdir dirname($f) or die $!;
    my $ok = eval {
        CWF::TaskState::code_review_disposition_set(
            './f-implementation-exec.md', kind => 'halted');
        1;
    };
    my $rel  = CWF::TaskState::code_review_disposition_get('f-implementation-exec.md');
    chdir $orig or die $!;
    ok($ok, 'a relative path is written');
    is($rel->{verified}, 1, '...and reads back verified by another relative spelling');
    is(CWF::TaskState::code_review_disposition_get($f)->{verified}, 1,
       '...and by its absolute path');
};

subtest 'TC-8: failure classes have a precedence' => sub {
    plan tests => 2;

    my $bare = spew_utf8(tempdir(CLEANUP => 1) . '/f-implementation-exec.md',
        $WF_HEAD . "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n");
    is(state_of($bare)->{why}, '<no identity>',
       'no identity and no digest: <no identity>');

    my $two = disposition_file(
        "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n\n"
      . "```text\ndigest 000000000000\n```\n\n```text\nx\n```\n"
      . "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n");
    is(state_of($two)->{why}, '<duplicated>', 'duplicated and malformed: <duplicated>');
};

subtest 'TC-9: the digest and render subs check their named arguments' => sub {
    plan tests => 4;
    my @l = ("x\n");
    ok(!eval { CWF::TaskState::_disposition_digest(\@l, start => 0, end => 0, skip => 0); 1 },
       'a digest without identity croaks');
    ok(!eval { CWF::TaskState::_disposition_digest(\@l, start => 0, end => 0, skip => 0,
                                                   identity => 'x', bogus => 1); 1 },
       'a digest with an unknown key croaks');
    ok(!eval { CWF::TaskState::_disposition_render(digest => '0' x 12); 1 },
       'a render without kind croaks');
    ok(!eval { CWF::TaskState::_disposition_render(kind => 'halted', digest => '0' x 12,
                                                   phase => 'f'); 1 },
       'a render with an unknown key croaks');
};

subtest 'TC-10: a reason cannot impersonate a record field' => sub {
    plan tests => 5;

    for my $r ('window ' . ('a' x 40), 'digest 0123456789ab') {
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => 'waived', window => $WWIN,
               reason => $r) }), 'usage', "set refuses a reason beginning '"
                                         . substr($r, 0, 7) . "'");
    }

    my $h = sealed_disposition(disposition_file(), 'halted');
    my $before = slurp_utf8($h);
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_clear(
           $h, reason => 'digest 0123456789ab') }), 'usage',
       'clear refuses one too');
    is(slurp_utf8($h), $before, '...and writes nothing');

    ok(CWF::TaskState::off_record_evidence_set(disposition_file(), 'window closed early'),
       'the off-record marker, a different sink, is unaffected');
};

subtest 'TC-11: the heading match does not case-fold non-ASCII onto ASCII' => sub {
    plan tests => 1;
    # U+017F LATIN SMALL LETTER LONG S folds to `s` under a Unicode /i.
    my $f = disposition_file("\n## Change\x{17F}et Review — Code (Waived)\n\n**State**: waived\n");
    is(state_of($f), undef, 'a long-s heading is not a disposition section');
};

subtest 'TC-21: a route may not become another route' => sub {
    plan tests => 5;
    for my $case (['deferred', 'waived'], ['waived', 'deferred'], ['waived', 'waived'],
                  ['reviewed', 'waived'], ['reviewed', 'deferred']) {
        my ($from, $to) = @$case;
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               sealed_disposition(disposition_file(), $from), kind => $to,
               window => win_for($to), reason => 'accepted') }), 'transition',
           "$from -> $to is refused");
    }
};

subtest 'TC-L6 (302.4): owner round records — grammar, headings and transitions' => sub {
    my $K1 = 'abcdef012345-1791600000';
    my $K2 = 'abcdef012345-1791600100';
    my $set = sub { my ($f, %a) = @_; CWF::TaskState::code_review_disposition_set($f, %a) };

    my $f = disposition_file();
    ok($set->($f, kind => 're-review', round => $K1), 'a re-review names a round with no digest');
    my $d = CWF::TaskState::code_review_disposition_get($f);
    is_deeply([@$d{qw(kind round round_digest verified why)}], ['re-review', $K1, undef, 1, undef],
              '...and reads back verified');
    like(slurp_utf8($f), qr/^## Changeset Review — Code \(Re-review\)$/m, 'under the changeset heading in f-');

    is(refusal_kind(sub { $set->(disposition_file(), kind => 'waived', round => $K1,
                                 reason => 'accepted') }), 'usage',
       'a round waiver without the round digest is refused');
    is(refusal_kind(sub { $set->(disposition_file(), kind => 'waived', round => 'x/../y',
                                 round_digest => 'a' x 12, reason => 'accepted') }), 'usage',
       'a malformed key is refused');
    is(refusal_kind(sub { $set->(disposition_file(), kind => 'waived', round => $K1,
                                 round_digest => 'a' x 12) }), 'usage',
       'a round waiver needs a reason');

    # Decision 4: an over-cap waiver replaced by a round waiver keeps its ends.
    my $w = sealed_disposition(disposition_file(), 'waived');
    ok($set->($w, kind => 'waived', round => $K1, round_digest => 'b' x 12, reason => 'fix ok'),
       'a round waiver may replace an over-cap waiver');
    $d = CWF::TaskState::code_review_disposition_get($w);
    is_deeply($d->{superseded}, [{kind => 'waived', verified => 1, from => 'a' x 40, end => 'e' x 40}],
              '...which keeps its window start and end');
    ok($set->($w, kind => 're-review', round => $K2), 'a re-review may replace a round waiver');
    $d = CWF::TaskState::code_review_disposition_get($w);
    is_deeply($d->{superseded}[1], {kind => 'waived', verified => 1, round => $K1,
                                    round_digest => 'b' x 12},
              '...which keeps its round key and digest');
    is($d->{verified}, 1, 'the chain verifies');

    is(refusal_kind(sub { $set->(sealed_disposition(disposition_file(), 'halted'),
                                 kind => 're-review', round => $K1) }), 'transition',
       'a round record does not replace a halt');
    ok($set->($w, kind => 'halted'), 'any record may still become a halt');

    # d-: the plan owner-choice heading, which is not a plan-review block.
    (my $dfile = disposition_file()) =~ s{/f-implementation-exec\.md\z}{/d-implementation-plan.md};
    rename disposition_file(), $dfile or die "rename: $!";
    ok($set->($dfile, kind => 'waived', round => $K1, round_digest => 'c' x 12, reason => 'ok'),
       'd-: a round waiver');
    like(slurp_utf8($dfile), qr/^## Plan Review — Owner Choice \(Waived\)$/m,
         '...under the plan owner-choice heading');
    is(CWF::TaskState::code_review_disposition_get($dfile)->{verified}, 1, '...and verifies');
    my $with = slurp_utf8($dfile);
    (my $without = $with) =~ s/\n## Plan Review — Owner Choice.*\z/\n/s;
    is(mhash($with, 'd', '1'), mhash($without, 'd', '1'), '...and is masked in d-');

    my $g = disposition_file();
    (my $c = $g) =~ s/f-implementation-exec/c-design-plan/;
    rename $g, $c or die "rename: $!";
    is(refusal_kind(sub { $set->($c, kind => 're-review', round => $K1) }), 'usage',
       'a phase that keeps no round records is refused');

    # A plan heading in f- is malformed, as is a re-review without a round.
    my $bad = edit_file(sealed_disposition(disposition_file(), 'halted'),
                        '## Changeset Review — Code (Halted)', '## Plan Review — Owner Choice (Halted)');
    is(CWF::TaskState::code_review_disposition_get($bad)->{verified}, 0, 'a plan heading in f- does not verify');
    done_testing;
};

subtest 'TC-22: a superseded waiver survives a chain' => sub {
    plan tests => 3;
    my $f = sealed_disposition(disposition_file(), 'waived');
    CWF::TaskState::code_review_disposition_set($f, kind => 'halted');
    CWF::TaskState::code_review_disposition_clear($f);
    CWF::TaskState::code_review_disposition_set($f, kind => 'halted');

    # Task 302.4 Decision 4: the superseded waiver keeps its window's start and its end.
    my $ends = 'from ' . ('a' x 40) . ' end ' . ('e' x 40);
    is(scalar(() = slurp_utf8($f) =~ /^superseded waived \Q$ends\E$/mg), 1,
       'waive -> halt -> clear -> halt carries exactly one `superseded waived`, with its ends');
    my $d = CWF::TaskState::code_review_disposition_get($f);
    is($d->{verified}, 1, '...in a record that verifies');
    is_deeply($d->{superseded},
              [{kind => 'waived', verified => 1, from => 'a' x 40, end => 'e' x 40}],
              '...and the reader reports it as verified history');
};

subtest 'TC-23: supersession over an edited record' => sub {
    plan tests => 4;

    my $a = edit_file(sealed_disposition(disposition_file(), 'halted'), '(Halted)', '(Waived)');
    CWF::TaskState::code_review_disposition_set($a, kind => 'halted');
    like(slurp_utf8($a), qr/^superseded waived unverified$/m,
         'a halt edited to (Waived), re-halted: `superseded waived unverified`');

    my $b = edit_file(sealed_disposition(disposition_file(), 'waived'), '(Waived)', '(Halted)');
    CWF::TaskState::code_review_disposition_set($b, kind => 'halted');
    like(slurp_utf8($b), qr/^superseded halted unverified$/m,
         'a waiver edited to (Halted), re-halted: `superseded halted unverified`');

    # (a) again: tamper with the new halt and re-halt, with a malformed line
    # planted in its block.
    edit_file($a, qr/^(?=superseded waived unverified\n)/m, "superseded bogus\n");
    CWF::TaskState::code_review_disposition_set($a, kind => 'halted');
    my $text = slurp_utf8($a);
    unlike($text, qr/ unverified unverified/, 'tags are not doubled');
    unlike($text, qr/^superseded bogus$/m, 'and a malformed carried line is dropped');
};

subtest 'TC-24: the reader distrusts the history of an unverified record' => sub {
    plan tests => 2;
    my $f = sealed_disposition(disposition_file(), 'waived');
    CWF::TaskState::code_review_disposition_set($f, kind => 'halted');
    edit_file($f, '**State**: halted', '**State**: halted!');
    my $d = CWF::TaskState::code_review_disposition_get($f);
    is($d->{why}, '<digest mismatch>', 'an edited record carrying `superseded waived`');
    is_deeply($d->{superseded}, [{kind => 'waived', verified => 0}],
              '...reports that entry unverified');
};

subtest 'TC-25: a duplicated section cannot be superseded' => sub {
    plan tests => 2;
    my $two = disposition_file(
        "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n"
      . "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n");
    my $err = eval { CWF::TaskState::code_review_disposition_set(
                         $two, kind => 'halted'); 1 } ? undef : $@;
    is(ref $err ? $err->kind : $err, 'io', 'a re-halt is refused');
    like("$err", qr/by hand/, '...naming the hand-edit route');
};

subtest "TC-26: a record sealed by the pre-change recipe has a route out" => sub {
    plan tests => 5;

    # The whole-document recipe this task replaces, computed here rather than
    # copied from Task 275's file: sha256 over every line but the digest line.
    my $f = round_file();
    spew_utf8($f, slurp_utf8($f)
        . "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n\n"
        . "```text\n$WIN\ndigest 000000000000\n```\n");
    my @lines = split /^/, slurp_utf8($f);
    my $buf = CWF::IO::encode_text(join '', grep { !/\Adigest / } @lines);
    my $old = substr(Digest::SHA::sha256_hex($buf), 0, 12);
    edit_file($f, 'digest 000000000000', "digest $old");

    is(CWF::TaskState::code_review_disposition_get($f)->{why}, '<digest mismatch>',
       'it reads <digest mismatch>');
    my $moved = 'window ' . ('c' x 40) . ' phase f production 2500 cap 1000 files 40';
    ok(eval { CWF::TaskState::code_review_disposition_set(
                  $f, kind => 'halted', window => $moved); 1 },
       'a fresh halt is written over it');
    like(slurp_utf8($f), qr/^superseded halted unverified$/m, '...keeping it as history');
    ok(eval { CWF::TaskState::code_review_disposition_set(
                  $f, kind => 'waived', window => "$moved end " . ('e' x 40) . ' kind waived',
                  reason => 'accepted: reviewed in the subtask'); 1 },
       'and a route can then be taken');
    is(scalar CWF::TaskState::closure_refusal($f, 'f'), undef, 'after which the phase closes');
};

subtest 'TC-27: the two ACCEPTED residual risks, pinned' => sub {
    plan tests => 2;

    # ACCEPTED RISK (b- NFR4): deleting the whole section leaves nothing to
    # verify. Visible only in history. A change here must be deliberate.
    my $f = sealed_disposition(round_file(Security => 'capture-absent'), 'halted');
    edit_file($f, qr/\n\#\# Changeset Review — Code .*\z/s, "\n");
    is(scalar CWF::TaskState::closure_refusal($f, 'f'), undef,
       'accepted: a partial round with its halt deleted closes');

    # ACCEPTED RISK (b- NFR4): replaying an earlier honest record from the same
    # file's history. No in-file control can tell it from the current one.
    my $g = sealed_disposition(disposition_file(), 'waived');
    my $earlier = record_text($g);
    CWF::TaskState::code_review_disposition_set($g, kind => 'halted');
    edit_file($g, qr/\#\# Changeset Review — Code .*\z/s, $earlier);
    is(state_of($g)->{verified}, 1, 'accepted: a replayed earlier waiver verifies');
};

subtest 'TC-2.11 (302.2): the lifted digest and identity are unchanged' => sub {
    require CWF::ArtefactHelpers;
    # Captured from _disposition_digest BEFORE record_digest was lifted out of it.
    my @l = ("## Changeset Review — Code (Waived)\n", "\n", "**State**: waived\n", "\n",
             "ok\n", "\n", "```text\n", "$WIN\n", "digest 000000000000\n", "```\n");
    my @b = map { CWF::IO::encode_text($_) } @l;
    is(CWF::TaskState::_disposition_digest(\@l, start => 0, end => 9, skip => 8,
                                           identity => 'task 1 phase f'),
       '2078d6277dc1', 'golden digest, character lines');
    is(CWF::TaskState::_disposition_digest(\@b, start => 0, end => 9, skip => 8,
                                           identity => 'task 302.2 phase g'),
       '3ecdad29d431', 'golden digest, octet lines');
    is(CWF::ArtefactHelpers::record_digest('task 1 phase f',
           [map { s/\n\z//r } @l[0 .. 7, 9]]),
       '2078d6277dc1', 'record_digest is the same digest');
    is(CWF::TaskState::_disposition_identity('/x/302.2-chore-a-b/f-implementation-exec.md'),
       'task 302.2 phase f', 'golden identity');

    is(CWF::ArtefactHelpers::record_identity('302.2', 'd'), 'task 302.2 phase d',
       'record_identity composes');
    # The task number by CWF::TaskPath's rule: no zero, no leading zero.
    for my $bad (['302.', 'd'], ['3a', 'd'], ['0', 'd'], ['01', 'd'], ['1.0', 'd'],
                 ['1', 'k'], ['1', 'dd'], [undef, 'd'], ['1', undef]) {
        is(CWF::ArtefactHelpers::record_identity(@$bad), undef,
           'refused: ' . join(' ', map { $_ // 'undef' } @$bad));
    }
    ok(!eval { CWF::ArtefactHelpers::record_digest(undef, ['x']); 1 },
       'a digest without identity croaks');
    ok(!eval { CWF::ArtefactHelpers::record_digest('', ['x']); 1 },
       'a digest with an empty identity croaks');
    done_testing;
};

subtest 'TC-2.9/2.10 (302.2): a waiver records its end; nothing else may' => sub {
    my $f = disposition_file();
    ok(CWF::TaskState::code_review_disposition_set($f, kind => 'waived', window => $WWIN,
                                                   reason => 'accepted'),
       'a waiver with an end is recorded');
    my $got = CWF::TaskState::code_review_disposition_get($f);
    is($got->{window}, $WWIN, 'the whole window line reads back');
    is($got->{end}, 'e' x 40, '...with its end');
    is($got->{end_kind}, 'waived', '...and its kind');
    is($got->{verified}, 1, '...verified');

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'waived', window => $WIN, reason => 'accepted') }),
       'usage', 'a waiver without an end is refused');
    for my $kind (qw(halted deferred)) {
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => $kind, window => $WWIN,
               ($kind eq 'deferred' ? (reason => 'split') : ())) }),
           'usage', "a $kind window carrying an end is refused");
    }
    for my $bad ("$WIN end " . ('e' x 39) . ' kind waived', "$WIN end " . ('e' x 40) . ' kind reviewed',
                 "$WIN end " . ('e' x 40), "$WWIN reason x", $WWIN =~ s/phase f/phase a/r) {
        is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
               disposition_file(), kind => 'waived', window => $bad, reason => 'accepted') }),
           'usage', "refused: $bad");
    }

    # TC-2.10: a waiver sealed before the suffix existed still reads.
    my $old = reseal(disposition_file(
        "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n\n"
      . "accepted\n\n```text\n$WIN\ndigest 000000000000\n```\n"));
    my $o = CWF::TaskState::code_review_disposition_get($old);
    ok($o->{verified} && $o->{kind} eq 'waived' && $o->{window} eq $WIN,
       'a pre-302.2 waiver parses and verifies');
    is($o->{end}, undef, '...with no end');
    is($o->{why}, '<no end>', '...marked, so an undef end is never read as any end');
    is(CWF::TaskState::code_review_disposition_get(sealed_disposition(disposition_file(), 'halted'))->{why},
       undef, 'a halt is not marked: only a waiver records an end');
    is(state_of(sealed_disposition(disposition_file(), 'halted'))->{end}, undef,
       'a halt never carries one');

    # The reader matches the writer: a halt or deferral hand-typed with the
    # waiver suffix and resealed is malformed, and never yields an end.
    for my $kind (qw(Halted Deferred)) {
        my $forged = reseal(disposition_file(
            "\n## Changeset Review — Code ($kind)\n\n**State**: " . lc($kind) . "\n\n"
          . "x\n\n```text\n$WWIN\ndigest 000000000000\n```\n"));
        my $d = CWF::TaskState::code_review_disposition_get($forged);
        ok(!$d->{verified} && $d->{why} eq '<malformed>', "a $kind record with an end is malformed")
            or diag(explain($d));
        ok(!defined $d->{end} && !defined $d->{end_kind}, '...and carries no end');
    }
    done_testing;
};

subtest 'TC-2.7 (302.2): a breached round with no lens evidence reads as waived' => sub {
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $f = spew_utf8("$dir/f-implementation-exec.md",
        "# Exec\n\n## Task Reference\n- **Task ID**: internal-1\n"
      . "- **Reviewers launched**: security,best-practice\n\n## Status\n**Status**: In Progress\n");
    sealed_disposition($f, 'waived');
    my ($round, undef, undef, $d) = CWF::TaskState::_judge_round($f, undef, 'f');
    is($round, CWF::TaskState::ROUND_COMPLETE(), '$members == 0 with a waiver: complete');
    is($d->{kind}, 'waived', 'the disposition is the waiver');
    is($d->{end_kind}, 'waived', 'and the record itself says waived, never reviewed');
    done_testing;
};

# --- The review-record mask (Task 302.2, amended c- D-E) --------------------
my $EXEC_BASE = "# Exec\n\n## Task Reference\n- **Task ID**: internal-1\n\n## Goal\nx\n\n"
              . "## Actual Results\nprose\n\n## Status\n**Status**: In Progress\n"
              . "**Next Action**: /cwf-testing-exec\n";
my $EXEC_RECORD = "Run key: `abcdef012345-1791600000`\n\n"
                . "## Security Review\n\n**State**: findings\n\nSummary: one finding\n\n"
                . "Report: `x/changeset-reviews/implementation-exec/abcdef012345-1791600000/security.md`\n\n"
                . "## Best-Practice Review\n\n**State**: no findings\n\n"
                . "no findings: no applicable best practices\n\n";
sub exec_recorded {
    my ($record, %o) = @_;
    my $t = $EXEC_BASE;
    $t =~ s/(- \*\*Task ID\*\*: internal-1\n)/$1- **Reviewers launched**: security,best-practice\n- **Review Anchor**: @{['a' x 40]}\n/;
    $t =~ s/(prose\n\n)/$1$record/;
    $t =~ s/In Progress/$o{status} \/\/ 'Finished'/e;
    return $t;
}
my $PLAN_BASE = "# Impl\n\n## Task Reference\n- **Task ID**: internal-1\n\n## Goal\nx\n\n"
              . "## Status\n**Status**: In Progress\n**Next Action**: /cwf-testing-plan\n";
sub plan_block {
    my ($key, %o) = @_;
    return "## Plan Review — implementation\n\nPlan revision reviewed: `" . ('a' x 40) . "`\n"
         . "Run key: `$key`\n\n### Security Review\n\n**State**: " . ($o{state} // 'findings') . "\n\n"
         . "Summary: s\n\nReport: `p/plan-reviews/implementation/$key/security.md`\n\n"
         . ($o{extra} // '')
         . "### Best-Practice Review\n\n**State**: no findings\n\n"
         . "no findings: no applicable best practices\n\n";
}
sub plan_recorded {
    my (@blocks) = @_;
    (my $t = $PLAN_BASE) =~ s/(## Status\n)/join('', @blocks) . $1/e;
    $t =~ s/(- \*\*Task ID\*\*: internal-1\n)/$1- **Reviewers launched**: security,best-practice\n/;
    $t =~ s/In Progress/Finished/;
    return $t;
}
sub mhash { CWF::TaskState::review_record_masked_hash(@_) }

subtest 'TC-2.12 (302.2): a file and the same file with its record hash equal' => sub {
    is(mhash(exec_recorded($EXEC_RECORD), 'f'), mhash($EXEC_BASE, 'f'),
       'exec lens sections, their Run key line, roster, anchor and Status');
    # Sealed for task 1 phase f, as the writer seals it.
    my $halt = record_text(sealed_disposition(disposition_file(), 'halted')) . "\n";
    is(mhash(exec_recorded($EXEC_RECORD . $halt), 'f', '1'), mhash($EXEC_BASE, 'f', '1'),
       'a verified disposition record is masked with them');
    is(mhash(exec_recorded($EXEC_RECORD), 'g'), mhash($EXEC_BASE, 'g'),
       'g: its two-lens set, a degraded lens\'s qualifier line included');

    my $one = plan_recorded(plan_block('abcdef012345-1'));
    is(mhash($one, 'd'), mhash($PLAN_BASE, 'd'), 'a d- plan-review block');
    is(mhash(plan_recorded(plan_block('fedcba543210-2', state => 'no findings')), 'd'),
       mhash($one, 'd'), 'a re-run replacing the block');
    (my $status = $PLAN_BASE) =~ s/In Progress/Blocked/;
    is(mhash($status, 'd'), mhash($PLAN_BASE, 'd'), 'a **Status**:-only change');

    isnt(mhash(plan_recorded(plan_block('abcdef012345-1'), plan_block('fedcba543210-2')), 'd'),
         mhash($PLAN_BASE, 'd'), 'keeping a superseded block does NOT hash equal');
    isnt(mhash(exec_recorded($EXEC_RECORD . "## Notes\n\nn\n\n"), 'f'), mhash($EXEC_BASE, 'f'),
         'a non-lens heading is never masked');
    done_testing;
};

subtest 'TC-2.13 (302.2): content under a masked heading still counts' => sub {
    my $base = mhash($EXEC_BASE, 'f');
    (my $prose = $EXEC_RECORD) =~ s/(Summary: one finding\n)/$1\nan added paragraph\n/;
    isnt(mhash(exec_recorded($prose), 'f'), $base, 'new prose under a lens heading');
    (my $sub = $EXEC_RECORD) =~ s/(Summary: one finding\n)/$1\n### Detail\n/;
    isnt(mhash(exec_recorded($sub), 'f'), $base, 'a new ### under a lens heading');
    isnt(mhash(plan_recorded(plan_block('abcdef012345-1', extra => "a plan prose line\n\n")), 'd'),
         mhash($PLAN_BASE, 'd'), 'new prose under a plan-review lens heading');
    (my $next = $EXEC_BASE) =~ s{/cwf-testing-exec}{/cwf-rollout};
    isnt(mhash($next, 'f'), $base, 'a **Next Action**: change');
    isnt(mhash(exec_recorded($EXEC_RECORD . "## Security Review\n\n**State**: findings\n\n"), 'f'),
         $base, 'a duplicated lens heading is not masked');
    isnt(mhash(exec_recorded($EXEC_RECORD . "```\n## Robustness Review\n\n**State**: findings\n```\n\n"), 'f'),
         $base, 'a fenced lens heading with content beneath is not masked');
    isnt(mhash(exec_recorded($EXEC_RECORD . "Run key: `abcdef012345-2`\n\n"), 'f'), $base,
         'two exec Run key lines are not masked');
    (my $nokey = $EXEC_RECORD) =~ s/Run key: `[^`]+`/Run key: ``/;
    isnt(mhash(exec_recorded($nokey), 'f'), $base,
         'an empty exec Run key, which exec_run_key_get cannot read, is not masked');

    # A second record line is unread text: a reader takes only the first, so both
    # stay and the hash differs — the duplicated-heading rule, applied to lines.
    for my $extra ("Summary: added after the round\n", "Report: `added/after.md`\n",
                   "**State**: no findings\n") {
        (my $two = $EXEC_RECORD) =~ s/(Summary: one finding\n)/$1\n$extra/;
        isnt(mhash(exec_recorded($two), 'f'), $base,
             'a second `' . ($extra =~ s/\n\z//r) . '` line under a lens');
    }
    (my $status2 = exec_recorded($EXEC_RECORD)) =~ s/(\*\*Status\*\*: Finished\n)/$1**Status**: x\n/;
    isnt(mhash($status2, 'f'), $base, 'a second **Status**: line');
    (my $lc = exec_recorded($EXEC_RECORD))
        =~ s/(- \*\*Review Anchor\*\*: [0-9a-f]+\n)/$1- **review anchor**: hidden text\n/;
    isnt(mhash($lc, 'f'), $base, 'a lower-case review anchor line is no reader\'s, so it counts');
    (my $anchor = exec_recorded($EXEC_RECORD))
        =~ s/(- \*\*Review Anchor\*\*: [0-9a-f]+)\n/$1 text added after the round\n/ or die 'fixture';
    isnt(mhash($anchor, 'f'), $base, 'a Review Anchor line anchor_get would reject counts');

    # The plan block: its heading and revision line only in their written forms.
    my $pbase = mhash($PLAN_BASE, 'd');
    (my $rev = plan_block('abcdef012345-1')) =~ s/(Plan revision reviewed: `[0-9a-f]+`)/$1 text/
        or die 'fixture';
    isnt(mhash(plan_recorded($rev), 'd'), $pbase, 'text after the revision id counts');
    (my $missing = plan_block('abcdef012345-1')) =~ s/`[0-9a-f]{40}`/missing/ or die 'fixture';
    is(mhash(plan_recorded($missing), 'd'), $pbase, 'the revision written as missing is masked');
    (my $head = plan_block('abcdef012345-1')) =~ s/— implementation/— implementation (hidden)/
        or die 'fixture';
    isnt(mhash(plan_recorded($head), 'd'), $pbase, 'a suffixed Plan Review heading counts');
    isnt(mhash(plan_recorded(plan_block('abcdef012345-1')), 'c'), mhash($PLAN_BASE, 'c'),
         'a block headed for another plan type counts');
    (my $loose = $EXEC_RECORD) =~ s/(Summary: one finding\n)/$1\nReport: an unbackticked line\n/;
    isnt(mhash(exec_recorded($loose), 'f'), $base,
         'a Report: line the reader would not parse counts');
    (my $qual = $EXEC_RECORD) =~ s/(\*\*State\*\*: findings\n)/$1\nfindings: added after the round\n/;
    isnt(mhash(exec_recorded($qual), 'f'), $base,
         'a qualifier-shaped line under a findings lens counts: findings is never qualified');
    # capture-absent is: the exec skills and plan-review.md invite its reason line.
    (my $absent = $EXEC_RECORD) =~ s/\*\*State\*\*: findings\n\nSummary: one finding\n\nReport: `[^`]+`\n/**State**: capture-absent\n\ncapture-absent: the hook wrote no report\n/
        or die 'fixture';
    is(mhash(exec_recorded($absent), 'f'), $base, 'a capture-absent qualifier line is masked');

    # A lens section the roster never launched is checked by no reader, so it counts.
    my $unlaunched = "## Robustness Review\n\n**State**: no findings\n\n";
    isnt(mhash(exec_recorded($EXEC_RECORD . $unlaunched), 'f'), $base,
         'a section for a lens not in the roster');
    (my $noroster = exec_recorded($EXEC_RECORD)) =~ s/- \*\*Reviewers launched\*\*: [^\n]*\n//;
    isnt(mhash($noroster, 'f'), $base, 'with no roster, no lens section is masked');
    (my $empty = $EXEC_RECORD) =~ s/Summary: one finding\n/Summary:\n/;
    isnt(mhash(exec_recorded($empty), 'f'), $base,
         'an empty Summary: line no reader takes counts');

    # A disposition record is masked only within its digest's scope, and only
    # while that digest verifies.
    my $halt = record_text(sealed_disposition(disposition_file(), 'halted')) . "\n";
    my $base1 = mhash($EXEC_BASE, 'f', '1');
    isnt(mhash(exec_recorded($EXEC_RECORD . $halt . "added after the fence\n\n"), 'f', '1'),
         $base1, 'prose after the closing fence counts');
    (my $edited = $halt) =~ s/(\*\*State\*\*: halted\n)/$1\nan added line\n/ or die 'fixture';
    isnt(mhash(exec_recorded($EXEC_RECORD . $edited), 'f', '1'), $base1,
         'an edited, unverified record is not masked');
    isnt(mhash(exec_recorded($EXEC_RECORD . $halt), 'f', '2'), mhash($EXEC_BASE, 'f', '2'),
         'a record sealed for another task is not masked');
    isnt(mhash(exec_recorded($EXEC_RECORD . $halt), 'f'), mhash($EXEC_BASE, 'f'),
         'without a task nothing verifies, so nothing is masked');
    done_testing;
};

subtest 'TC-L2 (302.4): masked free text has a strict shape, or it counts' => sub {
    my $base = mhash($EXEC_BASE, 'f');
    my $with = sub {
        my ($from, $to) = @_;
        (my $r = $EXEC_RECORD) =~ s/\Q$from\E/$to/ or die "fixture: $from";
        return mhash(exec_recorded($r), 'f');
    };
    is($with->('Summary: one finding', 'Summary: ' . ('x' x 500)), $base,
       'a 500-octet Summary is masked');
    isnt($with->('Summary: one finding', 'Summary: ' . ('x' x 501)), $base,
         'a 501-octet Summary counts');
    # 250 two-octet characters is 500 octets; one more is over, though only 251 characters.
    is($with->('Summary: one finding', "Summary: " . ("\xC3\xA9" x 250)), $base,
       'multi-byte text at 500 octets is masked');
    isnt($with->('Summary: one finding', "Summary: " . ("\xC3\xA9" x 250) . 'x'), $base,
         'and one octet more counts: the cap is in octets');
    isnt($with->('Summary: one finding', 'Summary: a ``` fence'), $base, 'a fence in a Summary counts');
    isnt($with->('Summary: one finding', 'Summary: a <!-- comment'), $base,
         'a comment opener in a Summary counts');
    isnt($with->('no findings: no applicable best practices', 'no findings: ' . ('y' x 501)), $base,
         'an over-cap qualifier counts');
    isnt($with->('no findings: no applicable best practices', 'no findings: <!-- hidden'), $base,
         'a qualifier with a comment opener counts');
    my $rep = 'x/changeset-reviews/implementation-exec/abcdef012345-1791600000/security.md';
    isnt($with->("Report: `$rep`", 'Report: `free text here`'), $base, 'a free-text Report: counts');
    isnt($with->("Report: `$rep`", "Report: `../$rep`"), $base, 'a Report: with a .. segment counts');
    isnt($with->("Report: `$rep`", "Report: `/$rep`"), $base, 'an absolute Report: path counts');
    isnt($with->("Report: `$rep`", 'Report: `' . ('a/' x 140) . $rep . '`'), $base,
         'a Report: path over 300 octets counts');

    (my $bad = exec_recorded($EXEC_RECORD)) =~ s/\*\*Status\*\*: Finished/**Status**: Done, and some text/
        or die 'fixture';
    isnt(mhash($bad, 'f'), $base, 'an invalid status counts');
    (my $ok = exec_recorded($EXEC_RECORD)) =~ s/\*\*Status\*\*: Finished/**Status**: Blocked/;
    is(mhash($ok, 'f'), $base, 'a valid status is masked');
    done_testing;
};

subtest 'TC-2.13 (302.2): a plan block cut short by a level-1 heading is not masked' => sub {
    my $cut = sub {
        plan_recorded(plan_block($_[0], extra => "# Interlude\n\n"));
    };
    isnt(mhash($cut->('abcdef012345-1'), 'd'), mhash($cut->('fedcba543210-2'), 'd'),
         'a different Run key in a cut-short block changes the hash');
    my $get = sub { [CWF::TaskState::exec_run_key_get([split /^/, $_[0]])] };
    is_deeply($get->("## Plan Review — implementation\n\nx\n\n# Cut\n\nRun key: `abcdef012345-1`\n"),
              [1, undef], 'exec_run_key_get: a key beside a cut-short block is unreadable');
    done_testing;
};

subtest 'TC-2.13 (302.2): the mask is the same for bytes and characters' => sub {
    # A line of one no-break space: `\s` matches it in a character string only.
    my $chars = exec_recorded("$EXEC_RECORD\x{A0}\n\n");
    (my $octets = $chars) =~ s/\x{A0}/\xC2\xA0/;
    utf8::upgrade($chars);
    utf8::downgrade($octets);
    is(mhash($chars, 'f'), mhash($octets, 'f'), 'one hash for both representations');

    # U+017F (long s) case-folds onto `s` under a character-semantics `/i`.
    my $long = exec_recorded($EXEC_RECORD) . "\n## Statu\x{17F}\n**Status**: Blocked\n";
    $long =~ s/(- \*\*Task ID\*\*: internal-1\n)/$1- **Reviewer\x{17F} launched**: security\n/;
    is(mhash($long, 'f'), mhash(CWF::IO::encode_text($long), 'f'),
       'a long s in a roster or Status heading masks alike as bytes and characters');
    is(CWF::TaskState::review_record_masked($long, 'f'),
       CWF::TaskState::review_record_masked(CWF::IO::encode_text($long), 'f'),
       'the mask returns the same octets either way');
    done_testing;
};

subtest 'TC-2.12 (302.2): the masked hash is pinned by a test vector' => sub {
    is(CWF::TaskState::review_record_masked(plan_recorded(plan_block('abcdef012345-1')), 'd'),
       "# Impl\n\n## Task Reference\n- **Task ID**: internal-1\n\n## Goal\nx\n\n"
     . "## Status\n**Next Action**: /cwf-testing-plan\n",
       'the masked text');
    is(mhash($PLAN_BASE, 'd'), Digest::SHA::sha256_hex(
           "# Impl\n\n## Task Reference\n- **Task ID**: internal-1\n\n## Goal\nx\n\n"
         . "## Status\n**Next Action**: /cwf-testing-plan\n"),
       'sha256 of the masked octets');
    # Computed with sha256sum over the masked text, not by this module.
    is(mhash($PLAN_BASE, 'd'),
       '61e2dfd46ba8b00312875ed4e83e2c588529f8a638a73fa268711a2319bebd53', 'the vector');
    ok(!eval { CWF::TaskState::review_record_masked('x', 'k'); 1 }, 'a bad letter croaks');
    done_testing;
};

# --- The round record reader (Task 302.2) -----------------------------------
my $RKEY = 'abcdef012345-1791600000';

# A round file's octets. %o: task, letter, family, lenses ([name, state]...),
# identity (what the digest is sealed with; default the record's own line).
sub round_octets {
    my (%o) = @_;
    my ($task, $letter) = ($o{task} // '1', $o{letter} // 'f');
    my @l = ("task $task phase $letter");
    push @l, ($o{family} // 'changeset') eq 'plan'
        ? ('masked ' . ('c' x 64)) : ('start ' . ('a' x 40), 'end ' . ('b' x 40));
    push @l, map { "lens $_->[0] $_->[1]" }
             @{ $o{lenses} // [['security', 'findings'], ['best-practice', 'no findings']] };
    push @l, map { "lens $_->[0] skipped $_->[1]" } @{ $o{skipped} // [] };
    my $d = CWF::ArtefactHelpers::record_digest($o{identity} // $l[0], [@l]);
    return join '', map { "$_\n" } @l, "digest $d";
}

# A task directory holding an f- wf file and, per %o{runs}, run directories.
sub round_task {
    my (%o) = @_;
    my $dir = tempdir(CLEANUP => 1) . '/' . ($o{dirname} // '1-bugfix-fixture');
    my $family = $o{family} // 'changeset';
    my $phase  = $o{phase}  // 'implementation-exec';
    for my $key (keys %{ $o{runs} || {} }) {
        my $run = "$dir/$family-reviews/$phase/$key";
        make_path($run);
        CWFTest::Fixtures::write_file("$run/round", $o{runs}{$key}) if defined $o{runs}{$key};
    }
    make_path($dir);
    # A task directory names its format version (Task 302.6): the round readers
    # read it, and a directory with no phase file is refused as unknown.
    CWFTest::Fixtures::write_file("$dir/a-task-plan.md",
        "# T\n\n## Task Reference\n- **Template Version**: " . ($o{version} // '2.1') . "\n")
        unless -e "$dir/a-task-plan.md";
    return $dir;
}

sub exec_wf {
    my ($dir, %o) = @_;
    my $key = $o{key} // $RKEY;
    my $states = $o{states} // {Security => 'findings', 'Best-Practice' => 'no findings'};
    my $body = "# Exec\n\n## Task Reference\n- **Task ID**: internal-1\n"
             . '- **Reviewers launched**: ' . ($o{roster} // 'security,best-practice') . "\n"
             . (defined $o{skipped} ? "- **Reviewers skipped**: $o{skipped}\n" : '') . "\n"
             . ($o{runkey} // "Run key: `$key`\n\n");
    for my $lens (sort keys %$states) {
        $body .= "## $lens Review\n\n**State**: $states->{$lens}\n\n";
        $body .= "Report: `$dir/changeset-reviews/implementation-exec/"
               . ($o{report_key} // $key) . '/' . lc($lens) . ".md`\n\n"
            if $states->{$lens} eq 'findings';
    }
    return spew_utf8("$dir/f-implementation-exec.md", "$body## Status\n**Status**: In Progress\n");
}

# A task directory whose phase files carry $version (undef: no header) under the
# file names $names (default: the v2.1 a- and f- files).
sub versioned_task {
    my ($version, @names) = @_;
    @names = qw(a-task-plan.md f-implementation-exec.md) unless @names;
    my $dir = tempdir(CLEANUP => 1) . '/1-feature-ver';
    make_path($dir);
    spew_utf8("$dir/$_", "# T\n\n## Task Reference\n"
              . (defined $version ? "- **Template Version**: $version\n" : '') . "\n")
        for @names;
    return $dir;
}

subtest 'TC-2.22 (302.2, 302.6): the step-letter table agrees with the wf file names' => sub {
    require CWF::WorkflowFiles::V21;
    my $v21 = versioned_task('2.1');
    my @wf = @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') };
    for my $step (qw(implementation-exec testing-exec)) {
        my ($file) = grep { (CWF::WorkflowFiles::phase_stem_of($_) // '') eq $step } @wf;
        ok(defined $file, "a $step wf file exists");
        is(CWF::TaskState::round_letter('changeset', $step, $v21),
           CWF::WorkflowFiles::phase_letter_of($file), "changeset $step is ${file}'s letter");
    }
    for my $type (qw(requirements design implementation)) {
        my ($file) = grep { (CWF::WorkflowFiles::phase_stem_of($_) // '') eq "$type-plan" } @wf;
        is(CWF::TaskState::round_phase('plan', CWF::WorkflowFiles::phase_letter_of($file)), $type,
           "plan $type is ${file}'s letter");
    }
    is(CWF::TaskState::round_letter('plan', 'implementation', $v21), 'd', 'plan implementation is d');
    is(CWF::TaskState::round_phase('changeset', 'g'), 'testing-exec', 'and back');
    is(CWF::TaskState::round_phase('plan', 'c'), 'design', 'the table holds every plan phase');
    done_testing;
};

subtest 'TC-2.22a (302.6): which letters keep rounds, by format version' => sub {
    my %want = ('1.0' => '', '2.0' => '', '2.1' => 'dfg', '2.2' => 'bcdfg');
    my %dir = ('2.1' => versioned_task('2.1'), '2.2' => versioned_task('2.2'),
               '2.0' => versioned_task('2.0', qw(a-plan.md d-implementation.md)),
               '1.0' => versioned_task(undef, 'plan.md'));
    for my $v (sort keys %want) {
        my $got = join '', grep { defined CWF::TaskState::round_family($_, $dir{$v}) } qw(a b c d e f g h i j);
        is($got, $want{$v}, "v$v keeps rounds for: " . ($want{$v} || 'none'));
    }
    is(CWF::TaskState::round_letter('plan', 'requirements', $dir{'2.1'}), undef, 'v2.1 requirements: no round');
    is(CWF::TaskState::round_letter('plan', 'requirements', $dir{'2.2'}), 'b', 'v2.2 requirements: b');
    is(CWF::TaskState::round_family('c', "$dir{'2.2'}/c-design-plan.md"), 'plan',
       'a wf file path is read from its directory');

    my $class_of = sub {
        my ($path) = @_;
        my $ok = eval { CWF::TaskState::round_family('d', $path); 1 };
        return $ok ? 'no throw' : CWF::TaskPath::is_format_version_refusal($@) ? $@->class : "other: $@";
    };
    is($class_of->(versioned_task('2.3')), 'format-version-unknown', 'a 2.3 header throws unknown');
    my $mixed = versioned_task('2.1');
    spew_utf8("$mixed/g-testing-exec.md", "# T\n\n## Task Reference\n- **Template Version**: 2.2\n");
    is($class_of->($mixed), 'format-version-mixed', 'a mixed task throws mixed');
    is($class_of->(undef), 'format-version-unknown', 'a missing path throws unknown');
    is($class_of->(tempdir(CLEANUP => 1) . '/absent'), 'format-version-unknown',
       'an absent directory throws unknown');
    done_testing;
};

subtest 'TC-2.6 (302.2): the exec Run key accessor' => sub {
    my $get = sub { [CWF::TaskState::exec_run_key_get([split /^/, $_[0]])] };
    is_deeply($get->("x\nRun key: `$RKEY`\n"), [1, $RKEY], 'backticked');
    is_deeply($get->("x\nRun key: $RKEY\n"), [1, $RKEY], 'bare');
    is_deeply($get->("x\n```\nRun key: `$RKEY`\n```\n"), [0, undef], 'a fenced one is ignored');
    is_deeply($get->("x\n"), [0, undef], 'none: (0, undef)');
    is_deeply($get->("Run key: `$RKEY`\nRun key: `$RKEY`\n"), [1, undef], 'two: (1, undef)');
    is_deeply($get->("Run key: ``\n"), [1, undef], 'empty: (1, undef)');
    is_deeply($get->("## Plan Review — implementation\n\nRun key: `$RKEY`\n\n## Status\n"),
              [0, undef], 'a Run key inside a ## Plan Review block is not the exec key');
    done_testing;
};

subtest 'TC-2.4/2.20/2.21 (302.2): round_record_read binds to where it is' => sub {
    my $read = sub { [CWF::TaskState::round_record_read($_[0], family => 'changeset',
                                                        letter => $_[1] // 'f', key => $_[2] // $RKEY)] };
    my $dir = round_task(runs => {$RKEY => round_octets()});
    my ($rec, $why) = @{ $read->($dir) };
    ok($rec, 'a sealed record verifies') or diag($why);
    is_deeply($rec->{lenses}, {security => 'findings', 'best-practice' => 'no findings'}, 'its lenses');
    is($rec->{end}, 'b' x 40, 'its end');

    my $other_task = round_task(dirname => '2-bugfix-fixture', runs => {$RKEY => round_octets()});
    is($read->($other_task)->[1], 'digest-unverified', 'copied to another task: unverified');
    my $g = round_task(phase => 'testing-exec', runs => {$RKEY => round_octets()});
    is($read->($g, 'g')->[1], 'digest-unverified', 'copied to another phase: unverified');
    (my $edited = round_octets()) =~ s/end b/end c/;
    is($read->(round_task(runs => {$RKEY => $edited}))->[1], 'digest-unverified', 'an edited end');
    is($read->(round_task(runs => {$RKEY => round_octets(letter => 'g', identity => 'task 1 phase f')}))->[1],
       'phase-mismatch', 'its own line naming another phase');

    is($read->($dir, 'f', '../x')->[1], 'run-key-unreadable', 'a bad key, before any path');
    ok(!eval { CWF::TaskState::round_record_read($dir, family => 'other', letter => 'f', key => $RKEY); 1 },
       'TC-2.21: an unknown family croaks');
    ok(!eval { CWF::TaskState::round_record_read($dir, family => 'plan', letter => 'f', key => $RKEY); 1 },
       'TC-2.21: an unknown letter croaks');

    is($read->(round_task(dirname => 'no-number', runs => {$RKEY => round_octets()}))->[1],
       'identity-unavailable', 'a directory naming no task has no identity to verify against');
    my $skip = round_octets(lenses => [['security', 'findings']],
                            skipped => [['best-practice', 'no-applicable']]);
    is_deeply($read->(round_task(runs => {$RKEY => $skip}))->[0]{skipped},
              {'best-practice' => 'no-applicable'}, 'a skipped lens reads back');
    my $reseal = sub {
        my @l = split /\n/, $_[0];
        pop @l;
        return join '', map { "$_\n" } @l, 'digest ' . CWF::ArtefactHelpers::record_digest($l[0], [@l]);
    };
    for my $bad ([q(skipped before launched),
                  "lens best-practice skipped no-applicable\nlens security findings"],
                 [q(a lens both launched and skipped),
                  "lens security findings\nlens security skipped no-applicable"],
                 [q(a reason outside the set), "lens security findings\nlens robustness skipped bored"]) {
        my $o = round_octets(lenses => []) =~ s/(end b+\n)/$1$bad->[1]\n/r;
        is($read->(round_task(runs => {$RKEY => $reseal->($o)}))->[1], 'record-field-invalid', $bad->[0]);
    }
    is($read->(round_task(runs => {$RKEY => undef}))->[1], 'record-absent', 'no round file');
    is($read->(round_task(runs => {$RKEY => round_octets() . ('x' x 4096)}))->[1],
       'record-unreadable', 'TC-2.20: over 4096 octets');
    for my $bad ("lens security findings\n", round_octets() =~ s/lens security findings/lens security approved/r,
                 round_octets() =~ s/(lens best-practice no findings\n)/$1$1/r,
                 round_octets() =~ s/\n\z//r) {
        is($read->(round_task(runs => {$RKEY => $bad}))->[1], 'record-field-invalid',
           'grammar refused');
    }
    my $lnk = round_task(runs => {$RKEY => undef});
    my $run = "$lnk/changeset-reviews/implementation-exec/$RKEY";
    CWFTest::Fixtures::write_file("$lnk/elsewhere", round_octets());
    symlink("$lnk/elsewhere", "$run/round") or die $!;
    is($read->($lnk)->[1], 'record-unreadable', 'a symlinked round file');
    my $ldir = round_task();
    make_path("$ldir/changeset-reviews/implementation-exec");
    symlink($run, "$ldir/changeset-reviews/implementation-exec/$RKEY") or die $!;
    is($read->($ldir)->[1], 'record-unreadable', 'a symlinked run directory');
    done_testing;
};

subtest 'TC-2.15/2.19 (302.2): phase_round_records lists every run, fail-closed' => sub {
    my $list = sub { [CWF::TaskState::phase_round_records($_[0], family => 'changeset', letter => 'f')] };
    my $k1 = 'abcdef012345-1791600001';
    my $k2 = 'abcdef012345-1791600002';
    my $k3 = 'abcdef012345-1791600003';
    my $dir = round_task(runs => {$k3 => round_octets(), $k1 => round_octets(),
                                  $k2 => undef, 'not-a-key' => round_octets()});
    my ($runs, $why) = @{ $list->($dir) };
    is_deeply([map { $_->{key} } @$runs], [$k1, $k2, $k3], 'epoch order, non-keys skipped');
    ok($runs->[0]{record} && !$runs->[0]{why}, 'a verifying run carries its record');
    is($runs->[1]{why}, 'record-absent', 'a missing round is returned with its reason, not dropped');

    is_deeply($list->(round_task()), [[], undef], 'TC-2.19: an absent phase directory is empty');
    my $sym = round_task();
    make_path("$sym/changeset-reviews");
    symlink($dir . '/changeset-reviews/implementation-exec',
            "$sym/changeset-reviews/implementation-exec") or die $!;
    is_deeply($list->($sym), [undef, 'enumeration-failed'], 'TC-2.19: a symlinked phase directory');
    my $closed = round_task(runs => {$k1 => round_octets()});
    my $pd = "$closed/changeset-reviews/implementation-exec";
    chmod 0000, $pd or die $!;
  SKIP: {
        skip 'running as root: mode 0000 does not refuse', 1 if opendir(my $probe, $pd);
        is_deeply($list->($closed), [undef, 'enumeration-failed'], 'TC-2.19: an unreadable one');
    }
    chmod 0700, $pd;
    done_testing;
};

subtest 'TC-2.5 (302.2): round_record_of_wf compares the record with the file' => sub {
    my $of = sub { [CWF::TaskState::round_record_of_wf($_[0])] };
    my $dir = round_task(runs => {$RKEY => round_octets()});
    my ($rec, $why) = @{ $of->(exec_wf($dir)) };
    ok($rec, 'a file whose roster, states and pointers agree') or diag($why);

    is($of->(exec_wf($dir, states => {Security => 'findings', 'Best-Practice' => 'no findings',
                                      Robustness => 'no findings'}))->[1],
       'lens-mismatch', 'a section for a lens the round never launched');
    is($of->(exec_wf($dir, states => {Security => 'no findings', 'Best-Practice' => 'no findings'}))->[1],
       'lens-mismatch', 'a record state that is not the file\'s');
    is($of->(exec_wf($dir, roster => 'security,robustness'))->[1], 'lens-mismatch',
       'a roster that is not the record\'s lens set');

    # A lens recorded without an agent: in the record and the skipped line alike.
    my $sk = round_task(runs => {$RKEY => round_octets(lenses => [['security', 'findings']],
                                                       skipped => [['best-practice', 'no-applicable']])});
    my %skip = (roster => 'security', skipped => 'best-practice:no-applicable');
    ($rec, $why) = @{ $of->(exec_wf($sk, %skip)) };
    ok($rec, 'a skipped lens recorded in both verifies') or diag($why);
    is_deeply($rec && $rec->{skipped}, {'best-practice' => 'no-applicable'}, '...carrying its reason');
    is($of->(exec_wf($sk, roster => 'security'))->[1], 'lens-mismatch',
       'a skipped section with no skipped line (unlaunched and unskipped)');
    is($of->(exec_wf($sk, %skip, skipped => 'best-practice:resolve-failed'))->[1], 'lens-mismatch',
       'a skipped line whose reason is not the round\'s');
    is($of->(exec_wf($dir, skipped => 'misalignment:resolve-failed'))->[1], 'lens-mismatch',
       'a skipped line naming a lens the round did not skip');
    is($of->(exec_wf($sk, %skip, states => {Security => 'findings', 'Best-Practice' => 'error'}))->[1],
       'lens-mismatch', 'a skipped lens whose state contradicts its reason');
    my $rep = exec_wf($sk, %skip);
    edit_file($rep, "**State**: no findings\n\n",
              "**State**: no findings\n\nReport: `$sk/changeset-reviews/implementation-exec/$RKEY/best-practice.md`\n\n");
    is($of->($rep)->[1], 'lens-mismatch', 'a skipped lens with a Report: line');
    is($of->(exec_wf($sk, %skip, skipped => 'best-practice:nonsense'))->[1], 'lens-mismatch',
       'an unreadable skipped line');

    is($of->(exec_wf($dir, report_key => 'abcdef012345-1'))->[1], 'report-key-mismatch',
       'a Report: pointer at another run key');
    is($of->(exec_wf($dir, runkey => "Run key: `../x`\n\n"))->[1], 'run-key-unreadable',
       'a key failing the recogniser');
    is($of->(exec_wf($dir, runkey => ''))->[1], 'run-key-absent', 'no Run key at all');
    my $wrong = round_task(runs => {$RKEY => round_octets(letter => 'g', identity => 'task 1 phase f')});
    is($of->(exec_wf($wrong))->[1], 'phase-mismatch', 'a record naming another phase');

    my $gone = round_task(runs => {$RKEY => round_octets()});
    is($of->("$gone/f-implementation-exec.md")->[1], 'wf-unreadable',
       'a wf file that cannot be read is not one naming no round');
    my $lnk = round_task(runs => {$RKEY => round_octets()});
    symlink(exec_wf($dir), "$lnk/f-implementation-exec.md") or die $!;
    is($of->("$lnk/f-implementation-exec.md")->[1], 'wf-unreadable', 'nor is a symlinked one');
    my $orphan = exec_wf(round_task(runs => {$RKEY => round_octets()}));
    edit_file($orphan, "## Status\n", "## Notes\n\n**State**: findings\n\n## Status\n");
    is($of->($orphan)->[1], 'state-undecidable', 'an orphaned State is not a verified record');
    done_testing;
};

subtest 'TC-2.5/2.12 (302.2): a skipped lens is masked, and only the round vouches for it' => sub {
    my $of  = sub { [CWF::TaskState::round_record_of_wf($_[0])] };
    my $sec = round_task(runs => {$RKEY => round_octets(lenses => [['security', 'findings']])});
    my $f   = exec_wf($sec, roster => 'security', states => {Security => 'findings'});
    ok($of->($f)->[0], 'a security-only round verifies');
    my $before = mhash(slurp_utf8($f), 'f');

    # The same file with a skipped Best-Practice section and skipped line added
    # after the round: the mask cannot tell, the round record can.
    exec_wf($sec, roster => 'security', skipped => 'best-practice:no-applicable');
    is(mhash(slurp_utf8($f), 'f'), $before, 'the added section and line hash equal (masked)');
    is($of->($f)->[1], 'lens-mismatch', 'and round_record_of_wf refuses them');

    (my $sk = exec_recorded($EXEC_RECORD))
        =~ s/(launched\*\*: )security,best-practice\n/$1security\n- **Reviewers skipped**: best-practice:no-applicable\n/
        or die 'fixture';
    is(mhash($sk, 'f'), mhash($EXEC_BASE, 'f'), 'exec: a skipped section and its line are masked');
    (my $loose = $sk) =~ s/no-applicable\n/no-applicable hidden\n/ or die 'fixture';
    isnt(mhash($loose, 'f'), mhash($EXEC_BASE, 'f'), 'a skipped line off its strict shape counts');

    # The plan family: d-'s Best-Practice column skipped at step 0b.
    (my $pd = plan_recorded(plan_block($RKEY)))
        =~ s/(launched\*\*: )security,best-practice\n/$1security\n- **Reviewers skipped**: best-practice:no-applicable\n/
        or die 'fixture';
    is(mhash($pd, 'd'), mhash($PLAN_BASE, 'd'), 'd: the skipped column is masked');
    my $plan = round_task(family => 'plan', phase => 'implementation',
                          runs => {$RKEY => round_octets(family => 'plan', letter => 'd',
                                                         lenses => [['security', 'findings']],
                                                         skipped => [['best-practice', 'no-applicable']])});
    my $d = spew_utf8("$plan/d-implementation-plan.md", $pd);
    my ($rec, $why) = @{ $of->($d) };
    ok($rec, 'd: a skipped column recorded in the round verifies') or diag($why);
    done_testing;
};

subtest 'TC-2.5 (302.2): the skipped-reviewers line is written and read by one grammar' => sub {
    my $dir = round_task();
    my $f = exec_wf($dir);
    my $get = sub { [CWF::TaskState::reviewers_skipped_get([split /^/, slurp_utf8($f)])] };
    is_deeply($get->(), [[], undef], 'absent: none skipped');
    is(CWF::TaskState::reviewers_skipped_set($f, [['best-practice', 'no-applicable']]), 1, 'written');
    like(slurp_utf8($f), qr/^- \*\*Reviewers launched\*\*: [^\n]*\n- \*\*Reviewers skipped\*\*: best-practice:no-applicable\n/m,
         'beside the roster');
    is_deeply($get->(), [[['Best-Practice', 'no-applicable']], undef],
              'read back as canonical headings, as the roster reader returns');
    is(CWF::TaskState::reviewers_skipped_set($f, [['best-practice', 'no-applicable']]), 0, 'idempotent');
    is(CWF::TaskState::reviewers_skipped_set($f, []), 1, 'an empty list removes it');
    unlike(slurp_utf8($f), qr/Reviewers skipped/, '...gone');
    for my $bad ([['best-practice', 'bored']], [['nobody', 'no-applicable']],
                 [['security', 'no-applicable'], ['security', 'resolve-failed']]) {
        ok(!eval { CWF::TaskState::reviewers_skipped_set($f, $bad); 1 }, 'an invalid pair croaks');
    }
    edit_file($f, "\n## Status", "\n## Notes\n- **Reviewers skipped**: best-practice:no-applicable\n\n## Status");
    is($get->()->[1], '<outside Task Reference>', 'a line outside the section is not absent');

    # One overlap check for every writer of the two sets, case-blind.
    is(CWF::TaskState::reviewers_overlap([' Best-Practice', 'security'],
                                         [['best-practice', 'no-applicable']]),
       'best-practice', 'reviewers_overlap: names the lens in both, canonical');
    is(CWF::TaskState::reviewers_overlap(['security'], [['Misalignment', 'resolve-failed']]),
       undef, 'reviewers_overlap: undef when disjoint');
    my ($octets, $cwhy) = CWF::TaskState::compose_round(
        family => 'changeset', task => '274', letter => 'f', start => 'a' x 40, end => 'b' x 40,
        lenses => [['best-practice', 'findings']], skipped => [['best-practice', 'no-applicable']]);
    ok(!defined $octets, 'compose_round: refuses a lens both launched and skipped');
    is($cwhy, 'a lens both launched and skipped', '...by the shared check');

    # wf_lens_set: the one sequence both readers of the lens set take.
    my $set = sub { [CWF::TaskState::wf_lens_set([split /^/, slurp_utf8($_[0])])] };
    my $ls = exec_wf(round_task(), roster => 'security', skipped => 'best-practice:no-applicable');
    is_deeply($set->($ls), [['Security'], [['Best-Practice', 'no-applicable']], undef],
              'wf_lens_set: roster and skipped set, canonical headings');
    is_deeply($set->(exec_wf(round_task(), roster => 'security,best-practice',
                             skipped => 'best-practice:no-applicable')),
              [undef, undef, "'best-practice' is both launched and skipped"], 'wf_lens_set: overlap');
    is_deeply($set->(exec_wf(round_task(), skipped => 'best-practice:bored')),
              [undef, undef, 'the Reviewers skipped line is <unknown-reason>'],
              'wf_lens_set: an unusable skipped line, by class');

    # The CLI: both lines from one call, refusing overlap before writing anything.
    my $cli = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-record-reviewers";
    my $g = exec_wf(round_task());
    my $run = sub { scalar CWF::IO::run_quiet($cli, "--file=$g", @_) };
    is($run->('--reviewers=security', '--skipped=best-practice:resolve-failed'), 0, 'CLI: exit 0');
    is($run->('--reviewers=security,best-practice', '--skipped=best-practice:no-applicable'), 1,
       'CLI: a lens both launched and skipped is refused');
    is($run->('--reviewers=security', '--skipped=best-practice'), 1, 'CLI: a malformed value');
    like(slurp_utf8($g), qr/^- \*\*Reviewers launched\*\*: security\n- \*\*Reviewers skipped\*\*: best-practice:resolve-failed\n/m,
         'CLI: the refused calls wrote nothing');
    is($run->('--reviewers=security,best-practice'), 0, 'CLI: no --skipped');
    unlike(slurp_utf8($g), qr/Reviewers skipped/, 'CLI: a call skipping nothing removes the line');
    is(scalar CWF::IO::run_quiet($cli, '--file', $g, '--reviewers', 'security',
                                     '--skipped', 'best-practice:no-applicable'), 0,
       'CLI: `--opt value` parses');
    like(slurp_utf8($g), qr/^- \*\*Reviewers skipped\*\*: best-practice:no-applicable\n/m,
         'CLI: and writes as `--opt=value` does');
    is($run->('--reviewers=security', '--bogus'), 1, 'CLI: an unknown option is refused');
    is($run->('--reviewers=security', '--skip=best-practice:resolve-failed'), 1,
       'CLI: an abbreviation is refused');
    is($run->('--reviewers=security', 'stray'), 1, 'CLI: a stray argument is refused');
    done_testing;
};

subtest '302.2 security: only a resolver-decided lens may be recorded skipped' => sub {
    # parse_skipped is the one grammar; every entry point refuses through it or
    # through skip_admitted.
    is_deeply([CWF::Common::parse_skipped('security:no-applicable')], [undef, 'unskippable'],
              'parse_skipped: security is unskippable');
    is_deeply([CWF::Common::parse_skipped('misalignment:no-applicable')], [undef, 'unskippable'],
              'parse_skipped: misalignment only for resolve-failed');
    is_deeply([CWF::Common::parse_skipped('robustness:resolve-failed')], [undef, 'unskippable'],
              'parse_skipped: robustness has no resolver');
    is_deeply([CWF::Common::parse_skipped('best-practice:no-applicable,misalignment:resolve-failed')],
              [[['best-practice', 'no-applicable'], ['misalignment', 'resolve-failed']], undef],
              'parse_skipped: the resolver-decided pairs pass');

    my $f = exec_wf(round_task(), roster => 'robustness', states => {Robustness => 'no findings'});
    ok(!eval { CWF::TaskState::reviewers_skipped_set($f, [['security', 'no-applicable']]); 1 },
       'reviewers_skipped_set croaks');
    my $cli = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-record-reviewers";
    is(scalar CWF::IO::run_quiet($cli, "--file=$f", '--reviewers=robustness',
                                     '--skipped=security:no-applicable'),
       1, 'cwf-record-reviewers --skipped refuses it');
    unlike(slurp_utf8($f), qr/Reviewers skipped/, '...writing nothing');

    my $sk = round_task(runs => {$RKEY => round_octets(lenses => [['robustness', 'no findings']])});
    my $wf = exec_wf($sk, roster => 'robustness', skipped => 'security:no-applicable',
                     states => {Robustness => 'no findings', Security => 'no findings'});
    is_deeply([CWF::TaskState::reviewers_skipped_get([split /^/, slurp_utf8($wf)])],
              [[], '<unskippable>'], 'reviewers_skipped_get: a wf file carrying it is unusable');
    is((CWF::TaskState::round_record_of_wf($wf))[1], 'lens-mismatch',
       'round_record_of_wf: and never verifies');

    my ($octets, $why) = CWF::TaskState::compose_round(
        family => 'changeset', task => '1', letter => 'f', start => 'a' x 40, end => 'b' x 40,
        lenses => [['robustness', 'no findings']], skipped => [['security', 'no-applicable']]);
    ok(!defined $octets, 'compose_round refuses it') or diag $octets;
    is($why, 'bad skip reason for security', '...as a bad skip');

    my $sealed = round_octets(lenses => [['robustness', 'no findings']],
                              skipped => [['security', 'no-applicable']]);
    is((CWF::TaskState::round_record_read(round_task(runs => {$RKEY => $sealed}),
                                          family => 'changeset', letter => 'f', key => $RKEY))[1],
       'record-field-invalid', 'the round parser refuses a sealed record carrying it');
    done_testing;
};

subtest '302.2: review_wf_file finds the phase file by its letter' => sub {
    my $dir = tempdir(CLEANUP => 1) . '/274-feature-demo';
    make_path($dir);
    my $find = sub { [CWF::TaskState::review_wf_file($dir, @_)] };
    is_deeply($find->(family => 'changeset', phase => 'implementation-exec'), [undef, 'wf-absent'],
              'absent');
    spew_utf8("$dir/f-implementation-exec.md", $WF_HEAD);
    spew_utf8("$dir/d-implementation-plan.md", $WF_HEAD);
    is_deeply($find->(family => 'changeset', phase => 'implementation-exec'),
              ["$dir/f-implementation-exec.md", undef], 'changeset: the exec file');
    is_deeply($find->(family => 'plan', phase => 'implementation'),
              ["$dir/d-implementation-plan.md", undef], 'plan: the plan type\'s file');
    is_deeply($find->(family => 'plan', phase => 'nonsense'), [undef, 'no-wf-letter'],
              'a phase with no step letter');
    spew_utf8("$dir/f-other.md", $WF_HEAD);
    is_deeply($find->(family => 'changeset', phase => 'implementation-exec'),
              [undef, 'wf-ambiguous'], 'two files with one letter');
    unlink "$dir/f-other.md", "$dir/f-implementation-exec.md";
    symlink("$dir/d-implementation-plan.md", "$dir/f-implementation-exec.md") or die $!;
    is_deeply($find->(family => 'changeset', phase => 'implementation-exec'),
              [undef, 'wf-symlink'], 'a symlink is not the file, and is named as one');
    chmod 0000, $dir or die $!;
  SKIP: {
        skip 'running as root: mode 0000 does not refuse', 1 if opendir(my $probe, $dir);
        is_deeply($find->(family => 'changeset', phase => 'implementation-exec'),
                  [undef, 'task-dir-unreadable'], 'an unreadable task directory');
    }
    chmod 0700, $dir;
    done_testing;
};

subtest 'TC-29: a windowless halt names its phase' => sub {
    plan tests => 2;
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $g = spew_utf8("$dir/g-testing-exec.md", $WF_HEAD);
    sealed_disposition($g, 'halted', window => undef);
    my $d = CWF::TaskState::code_review_disposition_get($g);
    is($d->{phase}, 'g', 'the reader derives the phase from the path');
    is($d->{why}, '<no window>', '...and still reports the absent window');
};

# ---------------------------------------------------------------------------
# Task 285: a missing or unparseable phase counts as 0% (e-testing-plan.md TCs)
# ---------------------------------------------------------------------------
{
    use CWFTest::Fixtures qw(create_task_dir add_phase_set_record write_file);
    require CWF::WorkflowFiles::V21;

    my $set_of = sub { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } };
    my $task = sub {
        my ($type) = @_;
        my $root = tempdir(CLEANUP => 1);
        return create_task_dir($root, $type, ('Finished') x 10);
    };
    my $done = sub { scalar CWF::TaskState::state_done($_[0]) };

    subtest 'T285 TC-1: an absent phase holds the score at 25' => sub {
        my $d = $task->('bugfix');
        unlink "$d/j-retrospective.md" or die $!;
        is($done->($d), 25, 'unrecorded');
        my $r = $task->('bugfix');
        add_phase_set_record($r, '2.1', $set_of->('bugfix'));
        unlink "$r/j-retrospective.md" or die $!;
        is($done->($r), 25, 'recorded');
    };

    subtest 'T285 TC-2: a symlinked phase counts as missing' => sub {
        my $d = $task->('bugfix');
        my $tgt = "$d/../finished.md";
        write_file($tgt, "## Status\n**Status**: Finished\n");
        unlink "$d/j-retrospective.md" or die $!;
        symlink($tgt, "$d/j-retrospective.md") or die $!;
        is($done->($d), 25, '25, not 100');
    };

    subtest 'T285 TC-3: the FR2 rows win' => sub {
        for my $type (qw(feature bugfix)) {
            my $root = tempdir(CLEANUP => 1);
            make_path("$root/1-$type-empty");
            is($done->("$root/1-$type-empty"), 0, "$type a: no files -> 0");

            my $odd = "$root/not-a-task";
            make_path($odd);
            local $SIG{__WARN__} = sub {};
            is($done->($odd), undef, "$type b: no parseable type -> undef");

            my $links = "$root/2-$type-links";
            make_path($links);
            write_file("$root/t.md", "## Status\n**Status**: Finished\n");
            symlink("$root/t.md", "$links/$_") or die $! for $set_of->($type);
            is($done->($links), undef, "$type c: every name a symlink -> undef");

            my $u = $task->($type);
            for my $f ($set_of->($type)) {
                write_file("$u/$f", "# x\n\n## Status\n");
            }
            unlink "$u/j-retrospective.md" or die $!;
            is($done->($u), undef, "$type d: every status unparseable + one absent -> undef");

            my $m = $task->($type);
            my @cycle = qw(Finished Skipped Cancelled);
            my $i = 0;
            for my $f ($set_of->($type)) {
                my $s = $cycle[ $i++ % 3 ];
                write_file("$m/$f", "# x\n\n## Status\n**Status**: $s\n");
            }
            is($done->($m), 100, "$type e: every phase terminal -> 100");
        }
    };

    subtest 'T285 TC-8: off-set files stay out' => sub {
        for my $recorded (0, 1) {
            my $d = $task->('bugfix');
            add_phase_set_record($d, '2.1', $set_of->('bugfix')) if $recorded;
            write_file("$d/h-rollout.md", "# x\n\n## Status\n**Status**: Backlog\n");
            is($done->($d), 100, ($recorded ? 'recorded' : 'unrecorded') . ': 100');
        }
    };

    subtest 'T285 TC-10: an unparseable present phase counts' => sub {
        my $d = $task->('bugfix');
        write_file("$d/c-design-plan.md", "# x\n\n## Status\n");
        is($done->($d), 25, 'a Status-less c- holds the score at 25');
    };

    subtest 'T285 TC-11: the unrecorded carve-out, and where it stops' => sub {
        for my $type (qw(bugfix chore hotfix)) {
            my $d = $task->($type);
            unlink "$d/b-requirements-plan.md" or die $!;
            is($done->($d), 100, "a: $type with no b- entry -> 100");
        }
        my $f = $task->('feature');
        unlink "$f/b-requirements-plan.md" or die $!;
        is($done->($f), 25, 'b: feature with no b- -> 25');

        my $l = $task->('bugfix');
        unlink "$l/b-requirements-plan.md" or die $!;
        symlink("$l/nowhere.md", "$l/b-requirements-plan.md") or die $!;
        is($done->($l), 25, 'c: a dangling b- symlink -> 25');

        my $b = $task->('bugfix');
        write_file("$b/b-requirements-plan.md", "# x\n\n## Status\n**Status**: Backlog\n");
        is($done->($b), 25, 'd: a Backlog b- -> 25');
    };

    subtest 'T285 TC-14: state_achievable follows the new score' => sub {
        my $d = $task->('bugfix');
        unlink "$d/j-retrospective.md" or die $!;
        is(scalar CWF::TaskState::state_achievable($d), int(25 * 0.3), 'the dormant value for 25');
    };

    subtest 'T285: phase_set_record_set refuses a name that would split the line' => sub {
        my $d = $task->('bugfix');
        my $p = "$d/a-task-plan.md";
        my $before = CWFTest::Fixtures::read_file($p);
        ok(!eval { CWF::TaskState::phase_set_record_set($p, ['a-task-plan.md', "\nb-requirements-plan.md"]); 1 },
           'a leading newline is refused');
        is(CWFTest::Fixtures::read_file($p), $before, 'and nothing is written');
    };

    subtest 'T285 TC-20a/TC-22: a record decides whether b- is expected' => sub {
        my @no_b = grep { $_ ne 'b-requirements-plan.md' } $set_of->('bugfix');
        my $a = $task->('bugfix');
        add_phase_set_record($a, '2.1', @no_b);
        unlink "$a/b-requirements-plan.md" or die $!;
        is($done->($a), 100, 'TC-20a: a record omitting b- -> 100');

        my $r = $task->('bugfix');
        add_phase_set_record($r, '2.1', $set_of->('bugfix'));
        unlink "$r/b-requirements-plan.md" or die $!;
        is($done->($r), 25, 'TC-22: a record including b-, b- deleted -> 25 (no carve-out)');
    };
}

# Task 317: the disposition and marker bindings over lines a caller holds (the
# history scrub reads phase files from commits, which have no path).
subtest 'disposition_seal_verifies/reseal and off_record_evidence_verify/reseal over lines' => sub {
    require CWF::ArtefactHelpers;
    my $dir = tempdir(CLEANUP => 1) . '/9-feature-x';
    make_path($dir);
    my $wf = "$dir/f-implementation-exec.md";
    CWFTest::Fixtures::write_file($wf, "# T\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
                                     . "## Status\n**Status**: In Progress\n");
    my $id = CWF::ArtefactHelpers::record_identity('9', 'f');
    my $lines = sub { [split /^/, CWFTest::Fixtures::read_file($wf)] };
    is(CWF::TaskState::disposition_seal_verifies($lines->(), $id), undef, 'no section: undef');
    is(CWF::TaskState::off_record_evidence_verify($lines->()), undef, 'no marker: undef');
    is(CWF::TaskState::disposition_reseal($lines->(), $lines->(), $id), '<original-unverified>',
       'no section: nothing to reseal');

    sealed_disposition($wf, 'deferred', reason => 'fixture: waiting');
    my $sealed = $lines->();
    is(CWF::TaskState::disposition_seal_verifies($sealed, $id)->{verified}, 1, 'a sealed record verifies');
    is(CWF::TaskState::disposition_seal_verifies($sealed, CWF::ArtefactHelpers::record_identity('9', 'g'))
           ->{verified}, 0, 'not under another identity');
    my $edited = [map { s/fixture: waiting/fixture: changed/r } @$sealed];
    my $v = CWF::TaskState::disposition_seal_verifies($edited, $id);
    is_deeply([$v->{verified}, $v->{why}], [0, '<digest mismatch>'], 'an edit inside it does not verify');
    # security-2 (f- round 5): a reseal never launders an edit made before it.
    my $again = [@$edited];
    is(CWF::TaskState::disposition_reseal($again, $edited, $id), '<original-unverified>',
       'reseal over an original that does not verify: refused');
    is(CWF::TaskState::disposition_seal_verifies($again, $id)->{verified}, 0, 'and nothing was resealed');
    is(CWF::TaskState::disposition_reseal($edited, $sealed, $id), undef, 'reseal from a verified original: done');
    is(CWF::TaskState::disposition_seal_verifies($edited, $id)->{verified}, 1, 'and it verifies again');
    is(CWF::TaskState::disposition_reseal($edited, $sealed, undef), '<original-unverified>',
       'no identity: refused');

    CWF::TaskState::off_record_evidence_set($wf, 'fixture: no reviewer ran');
    my $fresh = $lines->();
    is(CWF::TaskState::off_record_evidence_verify($fresh), 1, 'a fresh marker verifies');
    my $later = [@$fresh, "an added line\n"];
    is(CWF::TaskState::off_record_evidence_verify($later), 0, 'an edit to the file: stale');
    my $stale = [@$later];
    is(CWF::TaskState::off_record_evidence_reseal([@$later, "more\n"], $stale), '<original-unverified>',
       'reseal over a stale marker: refused');
    is(CWF::TaskState::off_record_evidence_reseal($later, $fresh), undef, 'reseal from a verified original: done');
    is(CWF::TaskState::off_record_evidence_verify($later), 1, 'and it verifies again');
};

subtest 'resolutions_parse: the reader\'s judgement over bytes' => sub {
    require CWF::ArtefactHelpers;
    my $id = CWF::ArtefactHelpers::record_identity('9', 'f');
    my $key = 'abcdefabcdef-1700000000';
    my $seal = sub {
        my (@l) = @_;
        return join('', map { "$_\n" } @l) . 'digest ' . CWF::ArtefactHelpers::record_digest($id, \@l) . "\n";
    };
    my %a = (num => '9', letter => 'f', key => $key);
    my ($rec, $why) = CWF::TaskState::resolutions_parse(
        $seal->("$id run $key", 'finding security 0123456789ab applied'), %a);
    ok($rec, 'a sealed, well-formed record parses') or diag $why;
    is(scalar @{ $rec->{flags} }, 1, 'with its flag');
    ($rec, $why) = CWF::TaskState::resolutions_parse(
        $seal->("$id run $key", 'finding security 0123456789ab applied', 'finding security 0123456789ab declined'), %a);
    is($why, 'record-field-invalid', 'a duplicate finding, though sealed: refused');
    ($rec, $why) = CWF::TaskState::resolutions_parse($seal->("$id run $key", 'nonsense'), %a);
    is($why, 'record-field-invalid', 'a line outside the grammar, though sealed: refused');
    ($rec, $why) = CWF::TaskState::resolutions_parse(
        $seal->("$id run $key", 'finding security 0123456789ab applied') =~ s/applied/declined/r, %a);
    is($why, 'digest-unverified', 'an edit after the seal: refused');
    ($rec, $why) = CWF::TaskState::resolutions_parse($seal->("$id run other-1", 'finding security 0123456789ab applied'), %a);
    is($why, 'phase-mismatch', 'another run: refused');
};

done_testing();
