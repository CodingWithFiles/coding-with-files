# Stop the test suite leaving temp files - Testing Execution
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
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

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 | Leftovers of every kind, exit 0 and 3 | all gone, status kept, stderr empty | PASS |
| TC-2 | A near-miss name | stays | PASS |
| TC-3 | Leftovers that cannot be removed | 0 becomes 1, 3 stays 3, each is named | PASS |
| TC-4 | Scratch base absent; not listable | passes; fails and is named | PASS |
| TC-5 | A forked child that exits | the parent keeps its files | PASS |
| TC-6 | The directory has no path | loading dies, nothing removed | PASS |
| TC-7 | `pretooluse-payload-capture.t` | passes; with `/tmp` read-only, two assertions skipped | PASS |

### Non-Functional Tests

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-8 | Full run, empty `TMPDIR`, `/tmp` writable | 0 entries left there, 0 new in `/tmp` and the scratch base | PASS |
| TC-9 | The same tests pass | 206 files; 4,391 tests before, 4,397 after, the six new cases | PASS |
| TC-10 | Assertions of the changed tests | 3,313 before, 3,315 after, the two new ones of TC-7 | PASS |
| TC-11 | Five mutations: no sweep, no second look, no process check, no path check, prefix without its dash | each fails a case | PASS |

`cwf-manage validate`: OK.

### Size against plan
- **Expected size**: -
- **Measured size**: -
- **Outcome**: no comparison: d- not an integer

## Test Failures

None

## Coverage Report

Not measured; TC-11 shows that each part of the clean-up is covered.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All pass, and the three reviewers found nothing.

## Lessons Learned
None beyond e-.
