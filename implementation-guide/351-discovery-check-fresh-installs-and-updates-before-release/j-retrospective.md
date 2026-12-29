# Check fresh installs and updates before release - Retrospective
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-29

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned. The owner chose the two earlier releases, v2.0.328 and v1.1.307
- **Outcome**: installs and updates work, but they are not clean. Two security faults should be fixed before a release, and CwF's release check refuses to publish until they are. Three smaller faults do not block it. All five are in the backlog

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 351` on 2026-12-29 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.2 | 0.3 | +0.1 |
| c Design | 0.2 | 0.2 | 0.0 |
| d Implementation plan | 0.2 | 0.1 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 1.0 | 0.4 | -0.6 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 2.3 | 1.2 | -1.1 |

- **Variance**: the trials ran side by side, each in its own box, and needed no code change, so `f-` took less than half its estimate

### Scope Changes
- **Additions**: a fresh clone was tried, because a reviewer pointed out that one fault reaches clones too
- **Removals**: none
- **Impact**: that fault's entry now asks for a fix that reaches clones

### Quality Metrics
- **Test Coverage**: every success criterion met. Each comparison was shown to fail on a planted difference. Full suite: 206 files, 4,439 tests, all pass
- **Reviews**: three rounds each in b-, c-, d- and f-, two in g-. No waiver. b-, c- and d- were closed by the agent at the round limit, with 5, 1 and 1 minor fixes that no round of that phase had read; the next reviewed phase's round took them in. f- closed on a clean round
- **Size**: no shipped file changed

### Overrides
None

## What Went Well
- The box: no real home and no network, so an installer could do no harm and nothing had to be checked before each owner command
- Comparing the user's settings before and after, apart from `validate`, found the deleted deny rules. `validate` says OK there
- The owner's four confirmations took one sitting

## What Could Be Improved
- The missing read-only limit on CwF's reviewers was measured and then left out of the record. A reviewer found it in the trial's own output
- The first wording of three backlog entries pointed at fixes that the code rules out on purpose. The code had been read for the cause, not for the remedy
- One answer to a finding was drafted saying that a clone had been tried, before it had been. A check stopped the draft, the clone was tried, and the answer was then written from the result
- The record of one fault left out a step, and only the second run showed it

## Key Learnings
### Technical Insights
- `validate` OK means that CwF's own files are right. It says nothing about the user's settings or about protections kept in the user's home
- What an install keeps in the user's home does not travel with a clone

### Process Learnings
- Go through every check's output line by line when writing the tables, not from memory of what failed
- Before a backlog entry names a remedy, read what that code says about why it is as it is

### Risk Mitigation Strategies
- Copies taken before and after each owner command meant that no confirmation had to be asked for twice

## Recommendations
### Process Improvements
- None beyond the learnings above

### Tool and Technique Recommendations
- The box is worth using again when the two security faults are fixed: the same trials then show whether the fixes hold

### Future Work
- First, before a release: "Installing or updating CwF deletes the user's own Read deny rules and sandbox settings" and "A manual install leaves CwF's reviewer agents without their read-only Bash limit"
- After that: the other three entries from `f-`

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-29
**Sign-off**: the maintainer, at merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- The per-phase commits: the task's checkpoints branch
