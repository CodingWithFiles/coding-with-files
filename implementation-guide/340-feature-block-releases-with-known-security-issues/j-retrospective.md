# Block releases with known security issues - Retrospective
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-24

## Executive Summary
- **Duration**: 2.1 active hours, estimated 2.8
- **Scope**: as agreed at the start; nothing dropped
- **Outcome**: a release tag is refused while the backlog holds a known medium or high security issue, and low ones are listed
  for the owner to confirm. This repository's own next release is refused until three medium issues are fixed

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 340` on 2026-12-24 (advisory; see `.cwf/docs/glossary.md#active-hours`), at the start of j-

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.6 | +0.4 |
| b Requirements | 0.5 | 0.3 | -0.2 |
| c Design | 0.4 | 0.2 | -0.2 |
| d Implementation plan | 0.2 | 0.2 | 0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.8 | 0.6 | -0.2 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | 0.1 | 0.0 | -0.1 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.8 | 2.1 | -0.7 |

### Scope Changes
- **Changed**: a- wanted a release refused over an issue with no rating. There is no such state: an entry without an impact is
  not a security issue, and a security finding cannot be deferred to one. A value that is not one of the three reads as High
- **Added by review**: finishing the task looks up every deferred finding again, so one cannot be deferred to a rated entry that
  is then deleted
- **Size**: 1210 production edit-lines against 900 expected, within the plan's range

### Quality Metrics
- **Tests**: 203 files, 4,318 tests, all pass
- **Reviews**: 10 rounds with findings and one clean, 126 findings, all applied, none declined, deferred or raised. The first
  requirements round gave 35 of them
- **Not reviewed**: no waivers. b-, c-, d- and f- were closed by the agent with 8, 3, 3 and 6 fixes unreviewed in their own phase;
  the next phase's review covered each set

### Overrides
Both from b-, "Trade-offs":
- Useful over Correct: below the round limit a security finding may be deferred without asking the owner, by the owner's word
- Simple over Correct: the check stops a mistake, not someone set on getting past it

## What Went Well
- The owner's live push worked at the first try, on both paths
- Trying the previous version on the rated backlog settled whether a revert is safe, in under a minute

## What Could Be Improved
- The first draft of the ratings said that 82 entries had been read in full, which was not true. It was corrected to 79 after
  reading the ones missed, before the owner saw the list
- Four test files failed in one suite run, three through mistakes in the new tests or a plan count
- The live test used invented version numbers without saying so, and the owner had to ask

## Key Learnings
- Git has no hook for making a tag. The push is the only place to stop one, and it is where a release becomes public
- A typed `yes` cannot prove that a person typed it, because an agent can make a terminal. The documents say so
- No impact is no signal: the check knows only what the backlog records, so an issue nobody marks passes it

## Recommendations
### Future Work
- Fix the three medium issues; the next release waits for them. All are in the backlog already:
  - "Trusted tool-check layer is never re-checked at the point of use, and the obvious fix disarms the plugin"
  - "The v2.2 migration's git status runs programs from the target repo's config"
  - "Inspect what a preserved review report quotes before it is committed"
- Work down the 38 low ones. A list that long will be confirmed unread

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-24
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- `security-ratings.md`: the outcome for every backlog entry
- `plan-reviews/` and `changeset-reviews/`: the review rounds
- Branch `feature/340-block-releases-with-known-security-issues-checkpoints`: the commit of each phase
