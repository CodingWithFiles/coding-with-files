# Keep launch ledger readable on reviewer resume - Testing Execution
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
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

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | The first line stands | First run kept, others unaffected | As expected | PASS | Same, later and earlier run |
| TC-2 | A bad second line | `malformed` | As expected | PASS | Held before the task too |
| TC-3 | Resume through the real start hook | First report held under its launch run, second captured | As expected | PASS | |
| TC-4 | Clearing keeps the launch line | Launch run kept | As expected | PASS | |
| TC-5 | Clearing drops a reviewer whole | Only the live reviewer left | As expected | PASS | |
| TC-6 | The oversize path | Same as TC-4 | As expected | PASS | The fixture is checked to read as oversize |
| TC-7 | The capture record by line | Unchanged | As expected | PASS | Existing test |
| TC-8 | Each failed read has its own value | `ledger-malformed`, `-oversize`, `-unreadable`, verdicts still print | As expected | PASS | |
| TC-9 | The documents agree | Each mention matches the table or points to it | As expected | PASS | Read in f-; the reviews found four passages that did not, now corrected |

TC-1, TC-3, TC-4, TC-6 and TC-8 failed on the code as it was before this task.

### Non-Functional Tests
- **Security**: a planted second line moves no reviewer (TC-1), and nothing of a damaged ledger is printed (TC-8)
- **Regression**: `prove -rQ -j16 t/`: 206 files, 4436 tests, all pass. `cwf-manage validate` is OK

### Size against plan
- **Expected size**: 150 (d-)
- **Measured size**: 193 production edit-lines (f-, 750c58d..71dd1c6)
- **Outcome**: within

## Test Failures

None after the change.

## Coverage Report

Every acceptance criterion of b- has at least one test case above.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All nine test cases pass, and so does the full suite. Three comments and passages were corrected in this phase: the two from the last f- review, and one in `Common.pm` that had been wrong since Task 318.

## Lessons Learned
A comment next to an edit is worth checking even when the edit does not touch it: one had been wrong since Task 318.
