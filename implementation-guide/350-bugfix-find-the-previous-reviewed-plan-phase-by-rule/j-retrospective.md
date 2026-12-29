# Find the previous reviewed plan phase by rule - Retrospective
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-29

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned; `plan-review.md`'s steps for the current format were also made to agree with what the script prints
- **Outcome**: a plan's reviewers get the review of the nearest earlier plan phase the task has. A chore's implementation plan, whose reviewers were told there was none, now gets the requirements review

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 350` on 2026-12-29 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.05 | 0.0 | -0.05 |
| b Requirements | 0.1 | 0.0 | -0.1 |
| c Design | 0.1 | 0.1 | 0.0 |
| d Implementation plan | 0.1 | 0.0 | -0.1 |
| e Testing plan | 0.05 | 0.0 | -0.05 |
| f Implementation | 0.1 | 0.1 | 0.0 |
| g Testing | 0.05 | 0.1 | +0.05 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 0.65 | 0.4 | -0.25 |

- **Variance**: the figures round to 0.1 h, so most differences mean nothing. g- held a fix round

### Scope Changes
- **Additions**: the v2.2 list in `plan-review.md` names the script's values and the stderr lines to pass on; both came from reviews
- **Removals**: none
- **Impact**: none on the rule

### Quality Metrics
- **Test Coverage**: every success criterion met. Full suite: 206 files, 4,439 tests, all pass
- **Reviews**: one round each in b-, c-, d- and f-, two in g-. No waiver. Every finding was minor. b-, c-, d- and f- were closed by the agent before their fixes were reviewed; the next reviewed phase's round took those fixes in
- **Size**: 83 production edit-lines against 50 planned; see `g-`

### Overrides
None

## What Went Well
- The owner's one sentence was a better design than the backlog entry's: a rule in place of a table with one more row
- The phase-set library already gave the answer, so the fix is one short function
- The new tests failed on the old script first

## What Could Be Improved
- `b-` first said the owner had named every requirement. The owner gave the rule; the agent proposed the document change and the test. The owner asked, and the line was corrected
- Three rounds each found a fault in the same few lines of `plan-review.md`. The v2.2 list was read only when a reviewer pointed at it

## Key Learnings
### Technical Insights
- A table of what comes before what is a second copy of each task type's phase set, and goes wrong when a type lacks a phase

### Process Learnings
- `plan-review.md` holds two procedures, and its step 0f belongs mostly to the deprecated one. Before changing a step there, check which format's readers reach it

### Risk Mitigation Strategies
- "Cannot tell" was kept apart from "there is none" from the requirements on, so no reviewer is told something nobody checked

## Recommendations
### Process Improvements
- None beyond the learning above

### Tool and Technique Recommendations
- None

### Future Work
- None. The two-procedure problem ends when v2.1 support is removed

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-29
**Sign-off**: the maintainer, at merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- The per-phase commits: the task's checkpoints branch
