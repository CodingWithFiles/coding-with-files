# Stop cancelled tasks blocking task inference - Implementation Execution
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Tests first (red)
- **Planned**: the e- subtests for both test files; "red" ones fail, "pinned" ones pass.
- **Actual**: before the fix, TC-1, TC-2, TC-6, TC-8 and the second half of TC-10 failed, and
  TC-3, TC-4, TC-5, TC-7, TC-11, TC-12 and the first half of TC-10 passed. The bug is
  reproduced: a lone Cancelled `a-` made the result `task_nums: 3,9` through both recency
  and progress.
- **Deviations**:
  - TC-2 has a second case, a task with every phase but one Cancelled.
  - TC-6's cancelled task has all its phase files, not a stub alone.
  - TC-12: an empty task directory makes the result inconclusive, because progress scores it
    as a fresh task. That is how it was before, so the test pins it.

### Step 2: Implementation (green)
- **Planned**: the status set, `_is_cancelled`, and one condition in each collecting loop.
- **Actual**: as planned. Both test files pass.
- **Deviations**: the last line of `_is_cancelled` uses `List::Util::all`, not the `grep` in
  d-'s sketch, as promised when d-'s best-practice finding was declined. The module now loads
  `List::Util` (core, and already used by four other modules here).

### Step 3: Docs and digest
- **Planned**: one paragraph in `state-tracking.md`; the module's digest; validate.
- **Actual**: done. The module's recorded digest matched the file before the edit, and its
  last commit was Task 308's. `cwf-manage validate`: OK.
- **Deviations**: the paragraph also says a missing phase file counts as not started. Trying
  the settling advice showed that a part-done task with a missing phase file cannot be
  settled by status alone.

### Step 4: Full suite
- **Planned**: `prove -rQ -j16 t/`.
- **Actual**: passed: 193 files, 3916 tests, 144 s.
- **Deviations**: none

### Extra check: do the tests notice a broken rule?
Eight one-line breakages, each in its own copy of the repo, were all caught: the rule removed
from recency; removed from progress; the plan's status ignored; the other phases ignored;
off-set files ignored; non-regular files ignored; `Unknown` treated as no work; `Backlog`
treated as work.

### Changes from the first review round
Tests only. The guard test's decision closure, by then in three subtests, is one
`crown_decision` sub; that touches two older subtests (d- and e- said none would change) but
none of their assertions. The guard fixture is simpler, and TC-11 reads the signals directly,
so a timeout fails the assertion that names it. The eight breakages above are still caught.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, bar those g- measures
- [x] All requirements from b-requirements-plan.md addressed; AC6, AC8 and AC11 are recorded in g-
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
A cancelled task no longer affects recency or progress. Every other disagreement still makes
the result inconclusive.

## Lessons Learned
Trying the documented way to settle an abandoned task showed a limit the doc had missed: a
missing phase file counts as not started.
