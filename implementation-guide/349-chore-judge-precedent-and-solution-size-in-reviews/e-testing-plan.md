# Judge precedent and solution size in reviews - Testing Plan
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Template Version**: 2.2

## Goal
Show that the rule reaches every new task, and that the improvements reviewer acts on the new instructions.

## Test Strategy
### Test Levels
- **Text**: the rule is where its readers look, and in one place. These tests check presence, not effect
- **Trial**: AC3 and AC4 on the cases the implementation plan fixes. It is the only test of effect, and is not part of the suite

### Test Coverage Targets
- Every place that must hold the rule, and every place that must not restate it

## Test Cases
### Functional Test Cases
TC-1 to TC-5 and TC-9 to TC-12 tested the change the owner dropped, and went with it.

**The rule (`t/template-copier-standing-requirements.t`)**
- **TC-6**: a new task's `b-requirements-plan.md` holds the rule word for word (AC1)
- **TC-7**: TC-Q's third pattern is "Precedent does not change this": found in the convention, and in no phase document or template (AC1)
- **TC-8**: "Applying the model" is still a heading, and its first rule still covers judging and removing existing code (AC2)

**The trial (AC3, AC4)**
- **TC-13**: cases A and B of the implementation plan, with its pass marks, rerun rule and blind judge. C to E were run before the owner's decision, and are its evidence

### Non-Functional Test Cases
- **Regression**: the full suite and `cwf-manage validate`
- **Security, performance**: none. No code changes

## Test Environment
### Setup Requirements
- TC-13 needs the copies built in Step 1 of the implementation plan, and a reviewer model. Each run's model is recorded

### Automation
- `prove -rQ -j16 t/` for TC-6 to TC-8
- TC-13 is run by hand in the implementation phase, since a miss changes the wording. The testing phase checks its record

## Validation Criteria
- [ ] TC-6 and TC-7 fail before the change for the reason they name, TC-8 holds already, and all pass after it
- [ ] TC-13 passes, or the owner has decided on each miss
- [ ] The full suite passes and `cwf-manage validate` is OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-6, TC-7, TC-8 and TC-13 pass; the other cases went with the dropped change.

## Lessons Learned
A pass mark needs testing on a report or two before it judges any.
