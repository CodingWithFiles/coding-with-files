# Stop cancelled tasks blocking task inference - Testing Plan
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Show that a cancelled task no longer affects inference, and that every other disagreement
still does.

## Test Strategy
### Test Levels
- **Integration** (`t/taskcontextinference.t`): real inference over a temporary git repo, so
  branch, stack, recency and progress all vote.
- **Integration** (`t/pretooluse-planning-write-guard.t`): the installed guard hook, run as
  Claude Code runs it.
- **Comparison** (run once in g-, not kept): old and new code against this checkout.

### Test Coverage Targets
- Every branch of `_is_cancelled`, and both loops that call it.
- Every case AC3 lists, one assertion each, so a failure names the case.
- Regression: no existing subtest changes.

## Test Cases
**Common fixture**, unless a case says otherwise: task 9 is current (on its branch and on the
stack), with `a-` to `d-` Finished and its other phases at Backlog. Task 3 is lower-numbered
and touched more recently. "Red" cases must fail before the fix; "pinned" cases must pass
both before and after it.

### Functional Test Cases
- **TC-1** (AC1, red): the reported case
  - **Given**: task 3 holds only an `a-` that reads Cancelled
  - **When**: inference runs
  - **Then**: conclusive on 9, and the phase is 9's newest phase file
- **TC-2** (AC2, red): a full cancelled task
  - **Given**: task 3 has all its phase files: `a-` Cancelled, the rest a mix of Backlog,
    To-Do, Skipped and Cancelled
  - **When**: inference runs
  - **Then**: conclusive on 9
- **TC-3** (AC3, pinned): recorded work still counts
  - **Given**: task 3's `a-` reads Cancelled and one other phase reads, in turn, Finished,
    In Progress, Testing and Blocked; then a Finished `a-` with a later phase Cancelled
  - **When**: inference runs
  - **Then**: inconclusive each time, naming 3 and 9
- **TC-4** (AC3, pinned): doubt still counts
  - **Given**: task 3's `a-` reads Cancelled beside, in turn, a symlinked phase file, an
    unreadable one, one with no recognised status, and an In Progress one outside the task
    type's set
  - **When**: inference runs
  - **Then**: inconclusive each time, naming 3 and 9
- **TC-5** (AC4, pinned): other stray tasks still show
  - **Given**: task 3 is, in turn, started and not ended, and never started
  - **When**: inference runs
  - **Then**: inconclusive, naming 3 and 9
- **TC-6** (AC4, red): the task ranked second shows
  - **Given**: task 3 is a cancelled stub, and started task 5 ranks between it and 9
  - **When**: the signals are read and inference runs
  - **Then**: recency and progress name 5, not 3, and the result is inconclusive, naming 5
    and 9
- **TC-7** (AC5, pinned): a chosen cancelled task still votes
  - **Given**: the branch of cancelled task 3 is checked out
  - **When**: the signals are read
  - **Then**: the branch signal names 3
- **TC-8** (AC9, red): same as if it did not exist
  - **Given**: the common fixture with a cancelled task 3, with and without the branch and
    stack
  - **When**: inference runs, then runs again with task 3's directory removed
  - **Then**: the two outputs are identical each time
- **TC-9** (AC7): `state-tracking.md` states the rule once (search and read).

### Non-Functional Test Cases
- **TC-10** (AC9, pinned): the guard still refuses
  - **Given**: the guard enforcing, task 9 in exec, and a started unrelated task that wins a
    heuristic signal
  - **When**: an edit under `.cwf/` is attempted
  - **Then**: denied. With that task replaced by a cancelled stub, allowed (red)
- **TC-11** (AC9, pinned): a FIFO phase file beside a Cancelled `a-` does not block inference
  (run under an alarm), and the task still counts.
- **TC-12** (AC10, pinned): a task with no recognised status, an empty task directory and an
  unreadable one behave as before. The existing TC-17 covers the last.
- **TC-13** (AC6): the status output for every task in this repo is the same under the old and
  new library, both run on this checkout; the changeset names neither the gate, the guard
  nor `TaskState.pm`.
- **TC-14** (AC8): 10 runs each of the old and new library, alternating, on this checkout;
  the medians differ by no more than 10%.
- **TC-15** (AC11): `prove -rQ t/` passes and `cwf-manage validate` shows no violation.

## Test Environment
### Setup Requirements
- Temporary git repos from `CWFTest::Fixtures`. File times are set explicitly, so recency
  does not depend on how fast the test runs.
- The unreadable-file cases skip where permissions are not enforced (running as root), using
  the fixtures' own check.
- For TC-13 and TC-14, the old library is taken from the task's baseline commit into the
  scratch directory.

### Automation
- TC-1 to TC-8 and TC-10 to TC-12 are kept in the suite. TC-9 and TC-13 to TC-15 are run in
  g- and recorded there.

## Validation Criteria
- [ ] Each "red" case seen to fail before the fix and pass after it
- [ ] Each "pinned" case passes before and after the fix
- [ ] TC-13 output identical; TC-14 within 10%
- [ ] Full suite passes; validate shows no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 15 cases pass. One case was added to TC-4 in g-.

## Lessons Learned
The plan asked for every branch to be covered but listed no case for an undeterminable phase
set. Listing a case beside each branch would have shown the gap.
