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

binmode $_, ':encoding(UTF-8)'
    for map { Test::More->builder->$_ } qw(output failure_output todo_output);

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

#==============================================================================
# THE CODE-REVIEW DISPOSITION RECORD (Task 275)
#==============================================================================

my $WIN = 'window ' . ('a' x 40) . ' phase f production 1200 cap 1000 files 9';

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
    open my $fh, '>:encoding(UTF-8)', $path or die "$path: $!";
    print $fh "# Exec\n\n## Task Reference\n- **Task ID**: internal-275\n\n"
            . "## Status\n**Status**: In Progress\n";
    print $fh $body;
    close $fh;
    return $path;
}

sub slurp_utf8 {
    my ($path) = @_;
    open my $fh, '<:encoding(UTF-8)', $path or die "$path: $!";
    local $/;
    return <$fh>;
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
               window => $WIN, reason => $r) }), 'usage', "refused: $why");
    }

    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'waived', window => $WIN) }),
       'usage', 'and a waiver with no reason at all');

    # `` and ``` differ by one character and by whether the document survives.
    ok(CWF::TaskState::code_review_disposition_set(
           disposition_file(), kind => 'waived', window => $WIN,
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
            $f, kind => $kind, window => $WIN, %{$start{$kind}});
        return $f;
    };

    ok(CWF::TaskState::code_review_disposition_set(
           $mk->('halted'), kind => 'waived', window => $WIN,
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
               $mk->($from), kind => $to, window => $WIN,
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
        $f, kind => 'waived', window => $WIN,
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
           $two, kind => 'waived', window => $WIN,
           reason => 'accepted') }), 'io',
       'two disposition sections: picking one silently is not safe');

    my $f = disposition_file();
    CWF::TaskState::code_review_disposition_set(
        $f, kind => 'halted', window => $WIN);
    edit_file($f, 'production 1200', 'production 12');
    is(refusal_kind(sub { CWF::TaskState::code_review_disposition_set(
           $f, kind => 'waived', window => $WIN,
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
            $f, kind => 'waived', window => $WIN,
            reason => 'accepted: generated fixtures');

        my $text = slurp_utf8($f);
        $text =~ s/\Q$from\E/$to/ or die "fixture did not carry '$from'";
        open my $fh, '>:encoding(UTF-8)', $f or die $!;
        print $fh $text;
        close $fh;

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
        $f, kind => 'waived', window => $WIN,
        reason => 'accepted: generated fixtures');
    my $got = CWF::TaskState::code_review_disposition_get($f);
    is($got->{kind}, 'waived', 'a waiver reports its kind');
    is($got->{window}, $WIN, 'and its window, which is what makes it auditable');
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
    open my $fh, '>>:encoding(UTF-8)', $grown or die $!;
    print $fh "\nthe phase was resumed and the file grew\n";
    close $fh;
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
           $tampered->(), kind => 'waived', window => $WIN,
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
    open my $fh, '>:encoding(UTF-8)', $path or die "$path: $!";
    print $fh $text;
    close $fh;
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
                                   window => $WIN, reason => 'accepted: generated fixtures');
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
    my @bytes = map { my $x = $_; utf8::encode($x); $x } @chars;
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
           $bare, kind => 'waived', window => $WIN,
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
               disposition_file(), kind => 'waived', window => $WIN,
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
               window => $WIN, reason => 'accepted') }), 'transition',
           "$from -> $to is refused");
    }
};

subtest 'TC-22: a superseded waiver survives a chain' => sub {
    plan tests => 3;
    my $f = sealed_disposition(disposition_file(), 'waived');
    CWF::TaskState::code_review_disposition_set($f, kind => 'halted');
    CWF::TaskState::code_review_disposition_clear($f);
    CWF::TaskState::code_review_disposition_set($f, kind => 'halted');

    is(scalar(() = slurp_utf8($f) =~ /^superseded waived$/mg), 1,
       'waive -> halt -> clear -> halt carries exactly one `superseded waived`');
    my $d = CWF::TaskState::code_review_disposition_get($f);
    is($d->{verified}, 1, '...in a record that verifies');
    is_deeply($d->{superseded}, [{kind => 'waived', verified => 1}],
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
    my $buf = join '', grep { !/\Adigest / } @lines;
    utf8::encode($buf);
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
                  $f, kind => 'waived', window => $moved,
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

done_testing();
