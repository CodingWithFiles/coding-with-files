# Stop cancelled tasks blocking task inference - Testing Execution
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
"Before" is the result without the fix (see f-, Step 1).

| Test ID | Test Case | Before | After | Status |
|---------|-----------|--------|-------|--------|
| TC-1 | a cancelled stub | inconclusive (3, 9) | conclusive on 9, at its newest phase file | PASS |
| TC-2 | a full cancelled task, two status mixes | inconclusive | conclusive on 9 | PASS |
| TC-3 | a cancelled plan beside recorded work, five cases | names 3 and 9 | same | PASS |
| TC-4 | a task or phase file that cannot be judged, five cases | names 3 and 9 | same | PASS |
| TC-5 | started, and never started | names 3 and 9 | same | PASS |
| TC-6 | started task 5 ranked below cancelled 3 | both signals name 3 | both name 5; inconclusive (5, 9) | PASS |
| TC-7 | branch of a cancelled task | names 3 | same | PASS |
| TC-8 | cancelled against removed, with and without branch and stack | outputs differ | identical | PASS |
| TC-9 | `state-tracking.md` states the rule once | – | one paragraph, under "Signal Details"; no other statement in `.cwf/docs` | PASS |

### Non-Functional Tests

| Test ID | Test Case | Result | Status |
|---------|-----------|--------|--------|
| TC-10 | guard enforcing | a started unrelated task: denied. The same task cancelled: denied before the fix, allowed after | PASS |
| TC-11 | FIFO phase file | does not block; the task still counts | PASS |
| TC-12 | no status; empty; unreadable directory | as before: the first two still count, and the existing TC-17 covers the last | PASS |
| TC-13 | status output for every task here, old and new code | identical, 4405 lines. The changeset names no gate, no guard hook and not `TaskState.pm` | PASS |
| TC-14 | 10 alternating runs each | medians 2.496 s old, 2.511 s new: +0.6% (limit 10%) | PASS |
| TC-15 | full suite and validate | 193 files, 3916 tests, all pass in 150 s, run again after the test added in this phase; validate OK | PASS |

TC-13 was run twice. The first pair of runs differed in two lines, because task 330's own review
rounds were recorded between them. The result above is from a pair run side by side on a
checkout that did not change.

### Size against plan
- **Expected size**: 40 (d-)
- **Measured size**: 34 production edit-lines (f-, 2764015..7babf2d)
- **Outcome**: within

## Test Failures
None.

## Coverage Report
Both loops that call `_is_cancelled`, and every branch of it, are covered: nine one-line
breakages were each caught. Eight are listed in f-. The ninth, an undeterminable phase set, had
no test until this phase added one to TC-4; it passes with and without the fix.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 15 test cases pass.

## Lessons Learned
A comparison of two versions over a live checkout needs the checkout still: the first one
differed only because this task's own records changed between the runs.
