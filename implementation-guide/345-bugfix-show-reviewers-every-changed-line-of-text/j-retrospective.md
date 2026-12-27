# Show reviewers every changed line of text - Retrospective
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-27

## Executive Summary
- **Duration**: 2.1 active hours to the end of g-, against 1.3 estimated
- **Scope**: as asked, the two backlog entries. Review added four fixes in the same code
- **Outcome**: reviewers now see and count every changed line of text, whatever the repository's settings say. A round that
  is not under a seal stops when a conversion hides a committed change

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 345` on 2026-12-27 (advisory; see `.cwf/docs/glossary.md#active-hours`), before j- was written

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.15 | 0.0 | -0.15 |
| b Requirements | 0.15 | 0.1 | -0.05 |
| c Design | 0.25 | 1.2 | +0.95 |
| d Implementation plan | 0.15 | 0.1 | -0.05 |
| e Testing plan | 0.05 | 0.0 | -0.05 |
| f Implementation | 0.3 | 0.5 | +0.2 |
| g Testing | 0.1 | 0.2 | +0.1 |
| j Retrospective | 0.15 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 1.3 | 2.1 | +0.8 |

- **Variance**: design took most of the excess. Reviewers that stopped without a report were waited for and relaunched
  there. f- ran over for its fix round, and g- for the credit case

### Scope Changes
- **Additions**: replacement objects are ignored by every git call the changeset helper makes; no exclusion rule can spare
  the configuration file from the hidden-change check; `plan-round-resolve` follows the current worktree's history
- **Removals**: none
- **Impact**: production lines over plan, 458 against 280

### Quality Metrics
- **Test Coverage**: 17 planned cases and six added ones pass; the full suite is 206 files and 4391 tests
- **Defect Rate**: review found two security defects in f-, both in this task's own first version of the checks, and both
  fixed with a failing test first
- **Performance**: 4.5 to 4.7 s for a 1973-line changeset, before and after

### Reviews
- **Waivers**: none
- **Agent closes**: b-, c-, d- and f- closed on minor fixes (3, 2, 4 and 8 of them). The next reviewed phase's round covered
  each. Declined: one in c-, one in g-
- **g-**: closed after a round with one minor finding, declined: a test does by hand what two test helpers do

### Overrides
none

## What Went Well
- Both security defects were reproduced as failing tests before the fix
- The empty comparison directory needed no list of settings to keep up to date

## What Could Be Improved
- Four fixtures were guessed at before the decision's input was printed. The first reason written down for the failure was
  wrong, and was in a review answer before it was checked
- Reviewers stopped without a report during planning, probably at a shell command that waited for approval. Asking them to use
  the Read tool ended it

## Key Learnings
### Technical Insights
- git decides what a diff shows from attributes in three places, configuration, file size and replacement objects. Only a
  comparison with none of them is complete
- `check-attr` reads a path from the directory it runs in, and answers for a file that does not exist

### Process Learnings
- After a second failed fixture, trace the code instead of trying a third

## Recommendations
### Future Work
- "Task-tree root differs across helpers in a linked worktree" now also names two file reads in `plan-round-resolve`

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-27
**Sign-off**: privacy round, then the owner's merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `bugfix/345-show-reviewers-every-changed-line-of-text-checkpoints`
