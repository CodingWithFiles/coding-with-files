# Weigh each requirement before review - Implementation Execution
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Put the wording in d-implementation-plan.md in place.

## Step Results

### Step 1: Test first
- **Planned**: record the size; raise the owner-stop count and see it fail
- **Actual**: 166,146 bytes over nine files. `t/owner-question-rule.t` failed in two subtests, both
  naming the requirements skill ("1 short form(s), expected 2")
- **Deviations**: none

### Step 2: The rule and the template
- **Planned**: texts A and B; "Key Questions" go from `requirements.md`, and from `phases.md`
- **Actual**: as planned
- **Deviations**: none

### Step 3: The skills
- **Planned**: text C in the requirements skill; text E in all five
- **Actual**: as planned; `t/owner-question-rule.t` and `t/limit-decision-units.t` pass
- **Deviations**: none

### Step 4: The corner-case answer
- **Planned**: text D in `plan-review.md`
- **Actual**: as planned
- **Deviations**: none

### Step 5: Finish
- **Planned**: check the three tracked files, refresh their hashes, validate, run the suite, size after
- **Actual**: each file matched its recorded hash before the edit, so no earlier change is folded in.
  Hashes refreshed and modes back to 0400. `cwf-manage validate` is OK. 166,725 bytes after: 579 up,
  against about 600 expected. Test suite: 198 files,
  3,999 tests, all pass
- **Deviations**: none

### Step 6: After the first review round
- **Planned**: nothing; these came from the round and from trials run early
- **Actual**: the cost line now says "to build or keep"; the strike choices go weakest purpose first;
  TC-2 needs two passing runs
- **Deviations**: an early run of TC-2 missed its mark by naming simpler forms of FR2 and FR4. A
  control with the old wording missed it the same way. The owner kept the wording and changed the
  mark (AC1, TC-2). An early run of TC-4 met its "Then", and so did its control
- **After these edits**: the suite passes again (3,999 tests) and `cwf-manage validate` is OK
- **Reviews**: three rounds, with 3, 5 and 0 findings. All eight were minor and all were applied

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] The success criteria that needed a trial were met in g-
- [x] No planned work deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
68 production lines in nine files, a test count and three hashes.

## Lessons Learned
Running the trials before the phase closed let a wording problem be settled there.
