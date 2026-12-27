# Show reviewers every changed line of text - Testing Execution
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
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
Red first: each case marked "yes" was seen to fail on the code before its fix. New cases are TC-8b, 16b, 16c, 18, 19 (part of TC-16) and 20.

| Test ID | Result | Red first | Where, and notes |
|---------|--------|-----------|------------------|
| TC-1, 2, 3 | PASS | new functions | `t/common.t`; an inherited `GIT_OBJECT_DIRECTORY` was added to TC-1, and that part was red |
| TC-4, 5 | PASS | yes | `t/security-review-changeset.t` |
| TC-6 | PASS | yes, the note | same file |
| TC-7 | PASS | no | same file |
| TC-8 | PASS | yes | same file |
| TC-8b | PASS | yes | no exclusion rule spares the configuration file from the check |
| TC-9, 10, 11, 12 | PASS | no | same file |
| TC-13, 15 | PASS | yes | `t/plan-round-resolve.t` |
| TC-14 | PASS | no | same file |
| TC-16 | PASS | yes, the stderr cause | both helpers; the declined over-cap credit is TC-345-19, added here with a control |
| TC-16b | PASS | yes | attributes that cannot be read are named as the cause |
| TC-16c | PASS | yes | run from a subdirectory, a cited file keeps its own attributes |
| TC-17 | PASS | no | `t/validate-perl-conventions.t` |
| TC-18 | PASS | yes | a replaced start commit does not shorten the list of changed files |
| TC-20 | PASS | yes | in a linked worktree, the history is that worktree's |

### Non-Functional Tests
- **Full suite**: `prove -rQ -j16 t/`: 206 files, 4390 tests, PASS, 80 s.
- **Integrity**: `cwf-manage validate`: OK, with 33 items baselined earlier.
- **Performance**: this task's first f- round (1973 body lines) was rebuilt three times with each version in a throwaway
  clone: 4.53 to 4.58 s before, 4.52 to 4.65 s after. No measurable change.

### Size against plan
- **Expected size**: 280 (d-)
- **Measured size**: 458 production edit-lines (f-, 71f1e39..5b23357)
- **Outcome**: over
- **Reason**: estimate: the refusal of hidden changes and its comments took more than planned, and the fix round added to it

## Test Failures

None open. The credit part of TC-16 could not be reached in f-: four fixtures had the credit declined sooner, as
`record-unreadable`. Printing the records that the decision reads showed the cause in the fixtures: a reviewed phase
(g-) had no file. With the file present, the control takes the credit and a failed measurement declines it.

## Coverage Report

No coverage tool was run. Each acceptance criterion has a passing case.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned cases pass.

## Lessons Learned
Printing the records that a decision reads found in one run what four guessed fixtures had not.
