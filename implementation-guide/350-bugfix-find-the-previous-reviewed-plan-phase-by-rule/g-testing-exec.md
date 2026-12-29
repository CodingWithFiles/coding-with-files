# Find the previous reviewed plan phase by rule - Testing Execution
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps

## Test Results

### Functional Tests

| Test ID | Test Case | Before the change | After | Status |
|---------|-----------|-------------------|-------|--------|
| TC-1 | v2.2 chore: `d-` gets `b-`'s report | failed: told there is no previous phase | given the report; a lens not launched is told so | PASS |
| TC-2 | v2.1 chore: the same | failed | given the report | PASS |
| TC-3 | leftover `c-` in a chore | failed | `c-` told `predecessor state unknown`; `d-` still gets `b-`'s report | PASS |
| TC-4 | feature with a reviewed `c-` | passed | `d-` gets `c-`'s report | PASS |
| TC-5 | feature with an unreviewed or missing `c-` | passed | `d-` told there is no previous reviewed phase | PASS |
| TC-6 | `b-` is the first reviewed phase | passed | unchanged | PASS |
| TC-7 | document and script read | - | the lookup is no longer called a fixed table; the v2.2 list names the stderr lines | PASS |

The implementation review's two points were fixed in this phase: the v2.2 list names `not supplied: <why>` among the values, and TC-2 also covers the v2.1 "unknown" answer.

### Regression
Full suite: 206 files, 4,439 tests, all pass. `cwf-manage validate` reports no violation.

### Size against plan
<!-- See `testing-execution.md`, "Size against plan". -->
- **Expected size**: 50 (d-)
- **Measured size**: 83 production edit-lines (f-, e22f88d..b71dbf2)
- **Outcome**: over
- **Reason**: estimate: the count takes in each comment line rewritten and each line removed; the code itself is one short function and two changed callers

## Test Failures
One, in a new test: it expected the wrong wording for a lens that was not launched. The test was corrected (see f-).

## Coverage Report
Each answer of the new function is reached through both lookups, except "none" by way of an empty phase list, which only an old task with no `b-` reaches.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
A reworded sentence that excludes "the rest" can exclude too much; name what is excluded.
