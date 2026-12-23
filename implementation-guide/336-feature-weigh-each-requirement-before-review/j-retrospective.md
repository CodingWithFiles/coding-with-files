# Weigh each requirement before review - Retrospective
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-23

## Executive Summary
- **Duration**: 0.9 active hours, estimated 2.5
- **Scope**: as asked, less two requirements the owner struck before the first review round
- **Outcome**: every requirement now says what the purpose and the task would lose without it, the owner
  strikes before review starts, and an answer that adds a guard says how the corner case could go. The
  owner's stop is shown to work. Whether plans get simpler is not known yet.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 336` on 2026-12-23, with j- still open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.2 | +0.1 |
| b Requirements | 0.4 | 0.2 | -0.2 |
| c Design | 0.4 | 0.1 | -0.3 |
| d Implementation plan | 0.3 | 0.1 | -0.2 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.5 | 0.2 | -0.3 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | 0.1 | 0.0 | -0.1 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.2 | 0.0 | open |
| Unattributed | – | 0.0 | – |
| Total | 2.5 | 0.9 | -1.6 |

- **Variance**: estimated as if there were code. It was wording, and two fewer requirements

### Scope Changes
- **Additions**: none
- **Removals**: the owner struck two requirements before b-'s first review round: keeping counts of
  strikes, and emptying the template's stock non-functional headings
- **Impact**: four requirements left, and three rounds of review did not bring either back

### Quality Metrics
- **Test Coverage**: each acceptance criterion has a test case; all pass. 198 files, 3,999 tests
- **Defect Rate**: eight minor findings in f-'s review, all fixed. One slip found by the owner's-stop
  trial and fixed in g-
- **Size**: 68 production lines against 70 expected. The files are 640 bytes longer; the goal was no
  longer than before

### Overrides
- **The pass mark of the main trial was changed by the owner** after the first run missed it. That mark
  also counted a simpler form of a kept requirement as wrong. A run with the old wording missed it too
- **Declined** (d-, round 1): a finding that asked for the template headings to go. The owner had struck
  that from the task. Its evidence is new, so it goes to the owner: Tasks 328–335 kept 3 to 5 of the five
  stock headings each, and Task 328 kept one marked "Not applicable"

No waivers. **Agent close**: b- and c- closed at their round limit with two fixes and one that their own
rounds had not reviewed. The next phase's first round covered each.

## What Went Well
- The new step was used on this task's own requirements before it was written down, and it cut a third
- The control runs with the old wording. Without them, two passing trials would have been reported as
  proof that the new wording is better
- The owner's-stop trial ran the real skill in a scratch clone, and found a wrong pointer that the
  reviews of c-, d- and f- had not

## What Could Be Improved
- The main trial's pass mark was set without trying it on the old wording first. That would have shown
  that it could not tell the two apart
- Changing the mark left old statements in the testing plan, which cost a review round

## Key Learnings
### Technical Insights
- Told to go over every requirement one at a time, a session finds most of the cuts with either wording.
  What the new text adds is that it has to be done and written down, and that the owner sees it

### Process Learnings
- A trial of wording needs a control with the old wording, run before the pass mark is fixed

### Risk Mitigation Strategies
- "The lines become ritual" is the risk still open. i-maintenance.md says how to check for it from git

## Recommendations
### Process Improvements
- Before fixing a pass mark for a prompt change, run the old prompt against it

### Future Work
- "Check whether requirements plans get simpler after Task 336" (backlog, Low)

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-23
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, results and review reports: this directory
- Per-phase commits: `feature/336-weigh-each-requirement-before-review-checkpoints`
