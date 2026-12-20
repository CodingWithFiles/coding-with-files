# Stop cancelled tasks blocking task inference - Implementation Plan
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Add the cancelled-task predicate (c- D1 to D4) to inference, test first, and document the
rule.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little Simple and Efficient (one predicate, two conditions, and
  reading again the few tasks still open) to buy Useful: an abandoned task no longer hides
  the active one.
- **Expected size**: 40
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskContextInference.pm`: a file-scoped set of the four statuses, a private
  `_is_cancelled` beside `_calculate_task_progress`, and one condition in the collecting loop
  of `_get_recency_signal` and of `_get_progress_signal`. The module already loads
  `CWF::TaskState` and `CWF::TaskLayout`, so there is no new dependency.

### Supporting Changes
- `t/taskcontextinference.t`: new subtests after TC-10, using the file's own helpers and
  `CWFTest::Fixtures`. No existing subtest changes.
- `t/pretooluse-planning-write-guard.t`: one new subtest, shaped like the v2.0-sibling one.
- `.cwf/docs/context/state-tracking.md`: one paragraph at the top of "Signal Details".
- `.cwf/security/script-hashes.json`: the module's digest, in the same commit. The doc is not
  recorded there (checked).
- `c-design-plan.md`: "A v2.0 task is never a candidate" becomes "is never chosen", which is
  what the code does (its vote is dropped after ranking). Noted by three design reviewers.

## Implementation Steps
### Step 1: Tests first (red)
- [ ] Write the subtests in e- for the two test files.
- [ ] Run both files. The tests that e- marks "red before" fail; the others, which pin
      behaviour that must not change, pass.

### Step 2: Implementation (green)
- [ ] Add the status set and `_is_cancelled` (see Code Changes).
- [ ] Recency: skip a cancelled task straight after the existing 100% check.
- [ ] Progress: record a task's percentage only when it is above zero and the task is not
      cancelled. A zero was already filtered out after ranking, so leaving it out earlier
      does not change the result.
- [ ] Re-run both files: all pass.

### Step 3: Docs and digest
- [ ] `state-tracking.md`: say that recency and progress leave a cancelled task out before
      ranking, what cancelled means, that branch, worktree and stack still name one, and how
      to settle a task abandoned part-way.
- [ ] Refresh the module's digest by `.cwf/docs/conventions/hash-updates.md`: check the
      file's last commits first, then `sha256sum`, then edit the entry. Leave the file's
      mode as it was: a library module's entry records none.
- [ ] `cwf-manage validate`: OK.

### Step 4: Full suite
- [ ] `prove -rQ -j16 t/` in the background.
- [ ] The comparisons with the old code (output and time) run in g-.

## Code Changes
### Before
```perl
# recency loop
next if defined $done && $done >= 100;

# progress loop
my $progress_pct = _calculate_task_progress($task->{full_path});
$task_progress{$task->{num}} = $progress_pct if defined $progress_pct;
```

### After
```perl
# recency loop
next if defined $done && $done >= 100;
next if _is_cancelled($task->{full_path});

# progress loop
my $progress_pct = _calculate_task_progress($task->{full_path});
$task_progress{$task->{num}} = $progress_pct
    if $progress_pct && !_is_cancelled($task->{full_path});

# The statuses that record no work done.
my %NO_WORK = map { $_ => 1 } ('Cancelled', 'Skipped', 'Backlog', 'To-Do');

sub _is_cancelled {
    my ($task_dir) = @_;
    my $plan = CWF::TaskLayout::plan_file_of($task_dir);
    return 0 unless defined $plan
                 && CWF::TaskState::status_get("$task_dir/$plan") eq 'Cancelled';
    my $cmp = CWF::TaskLayout::compare($task_dir);
    return 0 unless $cmp->{determined};
    my @on_disk = (@{ $cmp->{present} }, @{ $cmp->{off_set} },
                   map { $_->{name} } grep { $_->{reason} ne 'absent' } @{ $cmp->{missing} });
    return (grep { !$NO_WORK{ CWF::TaskState::status_get("$task_dir/$_") } } @on_disk) ? 0 : 1;
}
```
The comment on `_is_cancelled` states why the task is left out before ranking rather than
its vote dropped, and that `status_get` gives `Unknown` for anything it cannot read, which
keeps the task counted.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Done as planned, in 34 production edit-lines against 40 expected. The one change from the
sketch is `List::Util::all` (f-, Step 2).

## Lessons Learned
Nothing further.
