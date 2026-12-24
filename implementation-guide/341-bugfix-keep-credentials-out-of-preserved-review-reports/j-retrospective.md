# Keep credentials out of preserved review reports - Retrospective
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-24

## Executive Summary
- **Duration**: 0.9 active hours before this phase, estimated 4
- **Scope**: as agreed: the question is settled and the control is shipped
- **Outcome**: a review report has any credential of a known shape replaced before it is first written into the task directory,
  on every install. The user is told which kind was removed, so that they can rotate it

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 341` on 2026-12-24 (advisory; see `.cwf/docs/glossary.md#active-hours`), at the start of j-

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.1 | -0.15 |
| b Requirements | 0.5 | 0.1 | -0.4 |
| c Design | 0.5 | 0.2 | -0.3 |
| d Implementation plan | 0.5 | 0.1 | -0.4 |
| e Testing plan | 0.25 | 0.0 | -0.25 |
| f Implementation | 1 | 0.3 | -0.7 |
| g Testing | 0.5 | 0.1 | -0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4 | 0.9 | -3.1 |

- **Variance**: the estimate was about four times too high. Most of the machinery existed, and the design's prototype became
  the module with little change

### Scope Changes
- **Changed**: planning expected new scanner rules. The scanner is optional and its rules reach commits and history, so the
  check became a small module of its own that always runs, on reports only
- **Added by review**: Slack's session cookie, which the general Slack rule would have matched only in part
- **Size**: 354 production edit-lines against 270 expected, within the plan's range

### Quality Metrics
- **Tests**: 204 files, 4,328 tests, all pass. Each of nine rules, removed alone, fails a test
- **False matches**: none in the 4,501 reports of this repository
- **Independent scan** (gitleaks, default rules, this branch): 18 matches, all review run keys, none from a provider's rule
- **Reviews**: 10 rounds, 65 findings; 64 applied and one declined
- **Not reviewed**: no waivers. b-, c-, d- and f- were closed by the agent with 1, 3, 7 and 3 fixes unreviewed in their own
  phase; the next reviewed phase covered each set
- **Declined**: a verdict block whose opening line holds a non-ASCII space does not stop the removal of a key cut short just
  before it. No key text is kept, and the report reads as having no verdict, so the round is run again

### Overrides
- Useful over Correct (b-, "Trade-offs"): a credential with no distinctive shape is missed, so that ordinary reports are never
  altered. A control that misfires on hashes and run keys would be switched off
- Simple over Correct: the declined finding above

## What Went Well
- Measuring first: 5,073 matches from a generic rule over all history, none from a provider rule, before any design, ruled that approach out
- The new code cleaned and sealed its own review rounds from f- on, with no false warning

## What Could Be Improved
- The glossary said that the author's own text is checked. That holds only when the preserve step is run again, and two
  reviewers had to point it out
- Two edit scripts stopped halfway on text that did not match, and had to be finished by a second run

## Key Learnings
- Prefixes are not enough: a cookie with an escape in its first characters slipped past a rule that knew its prefix. The sample
  must have the shape the value has when copied, not the shape the documentation gives
- A kept report is not proof that no secret was quoted, and the glossary says so where it lists what is not covered

## Recommendations
### Future Work
- None from this task. Two medium security issues still hold the next release, both in the backlog:
  - "Trusted tool-check layer is never re-checked at the point of use, and the obvious fix disarms the plugin"
  - "The v2.2 migration's git status runs programs from the target repo's config"

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-24
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- `plan-reviews/` and `changeset-reviews/`: the review rounds
- Branch `bugfix/341-keep-credentials-out-of-preserved-review-reports-checkpoints`: the commit of each phase
