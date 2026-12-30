# Install and update fixes - Retrospective
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-30

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as asked: the faults that Task 351's trials found in the documented install and update steps
- **Outcome**: followed as written, the steps now commit all of CwF, leave a private hook out, and name the failures a user may meet where they appear

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 354` on 2026-12-30 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.1 | 0.1 | 0.0 |
| c Design | 0.1 | 0.1 | 0.0 |
| d Implementation plan | 0.1 | 0.3 | +0.2 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.2 | 0.3 | +0.1 |
| g Testing | 0.1 | 0.0 | -0.1 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 0.9 | 1.0 | +0.1 |

- **Variance**: d- was over because the text and its tests were drafted and tried in a scratch clone while its rounds ran; f- was over because of its fix round

### Scope Changes
- **Additions**: the undo and removal steps, because links that git holds need other steps than links it does not. The order of Method 1's removal lines, which failed in zsh
- **Removals**: none; the entry on old installs' file permissions needed no change, because the update's own last steps repair them
- **Impact**: the git minimum is 2.31, not the 2.5 that a- first guessed

### Quality Metrics
- **Test Coverage**: every acceptance criterion has a case. Full suite: 207 files, 4,478 tests, all pass
- **Reviews**: three rounds in b-, c- and d-, two in f-, none in g-, which changed nothing under review. No waiver. The agent closed b- with one fix that no round of that phase had read; the next phase's round took it in
- **Defects**: one important, found in f-'s review and fixed: a private hook left untracked made every later code review refuse, and the refusal suggested committing it

### Overrides
None

## What Went Well
- A test that runs the guide's own lines caught faults in the drafts before any review
- Whole installs and updates showed what a single step cannot: the link of a dropped skill left behind in another clone

## What Could Be Improved
- The trials stopped at `git status` and `validate`. One that went on to a code review would have found the important fault before the reviewers did
- Two of the three checks on code broken on purpose failed at first for the wrong reason, a stale hash; the failing assertion's name showed it, not the exit status

## Key Learnings
### Technical Insights
- `git add` stages nothing when one of its patterns matches nothing, so each path that may be absent needs a line of its own
- "Untracked" is not a resting state in a CwF project: a file is committed or ignored

### Process Learnings
- A new state that the text asks for must be tried against every command that reads that state

### Risk Mitigation Strategies
- A file that may be private is named to the user, and the choice stays theirs

## Recommendations
### Process Improvements
None.

### Tool and Technique Recommendations
None.

### Future Work
- The open backlog entry on small first-day faults keeps its other three items

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-30
**Sign-off**: the agent, for the maintainer to merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Review reports: `plan-reviews/` and `changeset-reviews/` in this directory
- The checkpoints branch holds each phase's commits
