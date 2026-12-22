# Speed up phase close and test runs - Retrospective
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-22

## Executive Summary
- **Duration**: 2.1 active hours, estimated 2.6
- **Scope**: as planned: the close, `validate` and the test suite. CI was named in the request; the
  repository has none.
- **Outcome**: a close takes 21 s where it took 96 s, `validate` 18 s where it took 93 s, the suite 61 s where
  it took 151 s. Every check is still made and the output is the same. The suite's CPU target was missed.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 334` on 2026-12-22, with j- still open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.3 | 0.2 | -0.1 |
| c Design | 0.4 | 0.4 | 0.0 |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 1.0 | 1.0 | 0.0 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.1 | 0.0 | open |
| Unattributed | – | 0.0 | – |
| Total | 2.6 | 2.1 | -0.5 |

- **Variance**: close to the estimate, which came from Task 333's measured hours. g- was short because f- had
  already made most of the measurements.

### Scope Changes
- **Additions**:
  - `validate` reads a task's headers once per run. The git calls alone left a close at 0.37 of the old time.
  - Three test files' writes outside their own directories, and `validate`'s write to `.git/index`.
- **Removals**:
  - Turning off git's automatic maintenance in the suite: built, measured, no gain, removed.
  - A shared set-up for the scrub tests: measured before building, worth about 2 s per file.
- **Impact**: none on the time planned.

### Quality Metrics
- **Test Coverage**: every reuse rule and failure rule of the design has a test. 197 files, 3,977 tests.
- **Defect Rate**: one important defect found in review (f-, round 1), one warning found in testing.
- **Performance**: three of four targets met. Suite CPU 0.80 of the old figure, target 0.75.

### Overrides
- **Size**: 457 production edit-lines against 220 expected. Correct over Simple: telling a failed git call
  from an answer needed code in each place that keeps one.
- **Declined** (f-, round 2): one minor finding. When a second config read fails in silence, the refusal names
  the first call's exit code. The read still refuses.

No waivers. **Agent close**: b- closed at its round limit with two fixes its own rounds had not reviewed; c-'s
first round covered them.

## What Went Well
- The trace saved from Task 333 meant the cause was known before any design.
- Timing old and new code alternately on an idle machine gave steady figures.
- Measuring an idea before keeping it removed one change and stopped another.

## What Could Be Improved
- The suite's CPU target was a guess. The profile that explained it came in f-, after the target was set.
- A passing suite hid a new warning until its stderr was read for another reason.

## Key Learnings
### Technical Insights
- Asking git less often is not the whole of it: reading the same files again cost 15 s of a close.
- Before an answer is kept, a failure must be told from an answer, or the failure is kept too.
- `git status` writes the index unless told not to.

### Process Learnings
- An estimate copied from the last similar task's measured hours was close.

### Risk Mitigation Strategies
- Each kept answer has a test that changes the thing it depends on and asks again.

## Recommendations
### Process Improvements
- Profile first, then set a performance target.
- After changing production code, compare the suite's stderr with the old code's.

### Future Work
- "The history-scrub tool starts a scanner per string" (backlog, Low): the largest cost left in the suite.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-22
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, results and review reports: this directory
- Per-phase commits: `bugfix/334-speed-up-phase-close-and-test-runs-checkpoints`
