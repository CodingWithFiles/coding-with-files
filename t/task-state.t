#!/usr/bin/env perl
#
# task-state.t - Unit tests for TaskState.pm
#
# Tests both retrospective (state_done) and prospective (state_achievable)
# task state measurements.
#

use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);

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
        open my $fh, '>', $file or die "Cannot create $file: $!";
        print $fh "# Test Workflow File\n\n";
        print $fh "## Status\n";
        print $fh "**Status**: $statuses[$i]\n";
        close $fh;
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

# Test status_get from file
subtest 'status_get() - extract status from file' => sub {
    plan tests => 2;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $file = "$tmpdir/test.md";

    open my $fh, '>', $file or die $!;
    print $fh "# Test\n\n## Status\n**Status**: In Progress\n";
    close $fh;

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
        open my $fh, '>:encoding(UTF-8)', "$task_dir/$name" or die $!;
        print $fh "# no status section here\n";
        close $fh;
    }

    my $done = state_done($task_dir);
    is($done, undef, 'state_done = undef — the files are there, the statuses are not');
    isnt($done, 0,   'and specifically NOT the 0 that row 2 legitimately carries');
    is(state_achievable($task_dir), undef,
       'state_achievable = undef, not the 10 its old @statuses guard fell through to');
};

# TC-17 — THE FOURTH ZERO-RETURN, `return undef unless @percentages`.
#
# CORRECTED at testing-exec: this is much harder to reach than d- assumed, and
# the plan's stated trigger does not reach it at all. d- said it fires when "a
# status parsed but is outside workflow.status-values". It does not:
# status_percent (`:261-281`) ends `return 0` for an unrecognised status and
# NEVER returns undef, so `grep { defined }` drops nothing and @percentages is
# empty exactly when @statuses is — which the row-2/row-3 branch above has
# already handled.
#
# The branch is therefore reachable only through a project whose
# cwf-project.json maps a status to JSON `null`, since that null flows through
# the map lookup unchanged. That is a config shape no test can produce without
# writing to the real repo config (load_config uses find_git_root), so the
# guard is exercised through the shim pattern instead — the same one
# t/phase-set-consumers.t uses for branches unreachable in the live tree.
#
# It is kept rather than deleted because it is correct defence: it costs one
# line, and it is what stops a future status-map change from turning "no
# measurable status" into a confident 0.
subtest 'D3: the fourth zero-return answers undef, not 0' => sub {
    plan tests => 2;

    my $tmpdir = tempdir(CLEANUP => 1);
    my $task_dir = "$tmpdir/1-feature-unmapped";
    make_path($task_dir);
    for my $name (qw(a-task-plan.md f-implementation-exec.md)) {
        open my $fh, '>:encoding(UTF-8)', "$task_dir/$name" or die $!;
        print $fh "# $name\n\n## Status\n\n**Status**: In Progress\n";
        close $fh;
    }

    # Non-vacuity: without the shim this directory is an ordinary measurable
    # task, so a pass below cannot come from having built a row-2 or row-3
    # fixture by accident.
    isnt(state_done($task_dir), undef,
         'unshimmed, this directory measures fine — the shim is what moves it');

    my $got;
    {
        no warnings 'redefine';
        local *CWF::TaskState::status_percent = sub { return undef };
        $got = state_done($task_dir);
    }
    is($got, undef,
       'every status unmappable => undef, folding into row 3 rather than 0');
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
    open my $fh, '>:encoding(UTF-8)', "$task_dir/f-implementation-exec.md" or die $!;
    print $fh "# f\n\n## Status\n\n**Status**: In Progress\n";
    close $fh;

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

    open my $fh, '>:encoding(UTF-8)', "$task_dir/f-implementation-exec.md" or die $!;
    print $fh "# f\n\n## Status\n\n**Status**: Backlog\n";
    close $fh;

    # A readable, Finished file outside the task, linked in under an expected
    # phase name. -f would count it; lstat does not.
    open my $out, '>:encoding(UTF-8)', "$tmpdir/elsewhere.md" or die $!;
    print $out "# elsewhere\n\n## Status\n\n**Status**: Finished\n";
    close $out;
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

    open my $out, '>:encoding(UTF-8)', "$tmpdir/elsewhere.md" or die $!;
    print $out "# elsewhere\n\n## Status\n\n**Status**: Finished\n";
    close $out;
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

done_testing();
