# Find the previous reviewed plan phase by rule - Testing Plan
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Find the previous reviewed plan phase by rule.

## Test Strategy
Each case runs the real script in a scratch repository. TC-1, TC-2 and TC-3 are written first and must fail on the present code; TC-4 to TC-6 must pass before and after.

### Test Coverage Targets
Every answer of the new function (a phase, none, unknown) and both lookups.

## Test Cases
### Functional Test Cases
- **TC-1** (AC1): a v2.2 chore, in `t/v22-rounds.t`
  - **Given**: a chore with no `c-`, whose `b-` has a sealed round with a security finding
  - **When**: `plan-round-resolve` runs for the implementation plan
  - **Then**: the security reviewer is given the path of `b-`'s report, and a lens that round did not launch is told so
- **TC-2** (AC1): a v2.1 chore, in `t/plan-round-resolve.t`
  - **Given**: a v2.1 chore whose `b-` has a review block with findings and its report
  - **When**: the same command runs
  - **Then**: the security reviewer is given that report's path
- **TC-3**: a leftover design file
  - **Given**: the chore of TC-1, with a `c-design-plan.md` it should not have
  - **When**: the script runs for the design plan, and then for the implementation plan
  - **Then**: the design's reviewers are told `predecessor state unknown`; the implementation plan's still get `b-`'s report
- **TC-4** (AC2): a design phase with a review
  - **Given**: a v2.2 feature whose `c-` has a round
  - **Then**: `d-` gets `c-`'s report (the present test TC-20)
- **TC-5** (AC2): a design phase with no review
  - **Given**: a v2.2 feature whose `b-` has a round and whose `c-` has none
  - **Then**: `d-` is told there is no previous reviewed phase, with `c-`'s file there and with it deleted; `c-` gets `b-`'s report
- **TC-6** (AC3): the first reviewed phase
  - **Then**: `b-`'s reviewers are told there is no previous reviewed phase, in TC-1's chore

### Checks by reading
- **TC-7** (AC4): no "fixed table" describing the lookup, and no list of which phase precedes which, in `plan-review.md` or the script; the v2.2 item names the stderr lines to pass on

### Regression
- The full suite, and `cwf-manage validate`

## Test Environment
Core Perl and git, as for the present tests.

## Validation Criteria
- [ ] TC-1 to TC-3 fail before the change; all cases pass after it
- [ ] The full suite passes, and `validate` reports no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven cases pass.

## Lessons Learned
The case for a leftover file was as useful as the one for the reported fault.
