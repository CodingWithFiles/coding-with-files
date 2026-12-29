# Judge precedent and solution size in reviews - Testing Execution
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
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
The seven minor findings of the implementation review were fixed first, so these results are for the text as fixed.

### Functional Tests

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-6 | A new task holds the rule word for word | TC-A of `t/template-copier-standing-requirements.t` compares a created task's block with the convention's; TC-Q finds the rule in that block | PASS |
| TC-7 | The rule is in the convention once, and in no phase document or template | TC-Q | PASS |
| TC-8 | "Applying the model" still covers existing code | TC-Q | PASS |
| TC-13 | Trial, cases A and B | A 3 of 3, B 2 of 3 on the final wording, by blind judges (table in `f-`, Step 4). Cases C to E tested the check the owner dropped | PASS |

**The rule's test can fail.** In a scratch clone, moving the rule to a section after the block fails TC-Q, and so does splitting it into two paragraphs. The version the implementation review saw would have passed both.

TC-13 was not rerun. The reviewer's own text has not changed since the trial. The rule's text has not either: only its summary line and a link changed.

### Non-Functional Tests
- **Regression**: full suite, 206 files and 4,436 tests, all pass; `cwf-manage validate` is OK (33 baselined items)

### Size against plan
- **Expected size**: 25 (d-)
- **Measured size**: 62 production edit-lines (f-, b98f3e8..3db96d7)
- **Outcome**: over
- **Reason**: estimate: 25 was set as lines added, when the fourth change was dropped, but removed lines count too. Most of the 62 replace the reviewer's old questions

## Test Failures
None open. The first full run of the implementation phase failed in two files on loose file permissions; see `f-`, Deviations.

## Coverage Report
AC1 by TC-6 and TC-7, AC2 by TC-8, AC3 and AC4 by TC-13. AC5 and AC6 went with the dropped change.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every remaining acceptance criterion is met. B passed by the smallest margin, two of three, so a needless objection to a sound design is still possible.

## Lessons Learned
Breaking the text on purpose showed that the first version of the rule's test could miss the rule leaving the block.
