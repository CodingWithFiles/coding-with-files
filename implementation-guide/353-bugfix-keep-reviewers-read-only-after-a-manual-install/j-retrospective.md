# Keep reviewers read-only after a manual install - Retrospective
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-30

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as asked, by another means than the backlog entry expected. The limit needs no file now, so no install method has to write one
- **Outcome**: however CwF was installed, its reviewers are limited to read-only commands once the hooks are registered. This was the last known security fault that held back a release

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 353` on 2026-12-30 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.2 | 0.2 | 0.0 |
| c Design | 0.2 | 0.1 | -0.1 |
| d Implementation plan | 0.1 | 0.1 | 0.0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.3 | 0.2 | -0.1 |
| g Testing | 0.1 | 0.1 | 0.0 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 1.2 | 0.8 | -0.4 |

- **Variance**: under in most phases. The size of the change was over: 944 production lines against 550 expected, because d- counted the new code and not the text that it replaces

### Scope Changes
- **Additions**: the comparison and the merge, on the owner's requirement that a user who has a list is told what CwF would change and offered the change. An emptied list now refuses every call; this was the plan's choice, and `off` is the one way to switch the limit off
- **Removals**: the install no longer writes the file (owner's decision). The old drift report, and the check after the write, went with it
- **Impact**: a CwF update now reaches every user without a list of their own

### Quality Metrics
- **Test Coverage**: every acceptance criterion has a case. Full suite: 206 files, 4,464 tests, all pass
- **Reviews**: three rounds in b-, two in c- and g-, one in d- and f-. No waiver. The agent closed b-, c-, d- and f- with 5, 4, 7 and 9 fixes that no round of that phase had read, one of b-'s for a security finding. The next reviewed phase's round took each set in. g- closed with one minor finding declined: the help text says that the comparison always exits 0, and outside a git repository it does not
- **Defects**: one, found in f-'s review and fixed: with a malformed list, `seed-agent-scope` offered a merge that would have been refused

### Overrides
None

## What Went Well
- Making the shipped list one more layer let the existing merge, activation and report code do the work
- Running the new tests, and both manual methods, on the old code showed the fault and the fix side by side

## What Could Be Improved
- The tests were written after the code, against the plan's first step
- The fix for a finding on the help text put a new sentence beside an older one that it contradicts

## Key Learnings
### Technical Insights
- A protection that depends on a file which one install method writes is missing for every other method. A default in code has no such gap
- "Nothing configured" and "configured to nothing" need separate meanings: the first takes the default, the second refuses

### Process Learnings
- Count the text and code that a change replaces when giving its expected size

### Risk Mitigation Strategies
- What widens a user's own list stays a command that only the user runs, with the difference shown first

## Recommendations
### Process Improvements
None.

### Tool and Technique Recommendations
None.

### Future Work
- Nothing tells a user unasked that the limit is set to `off` or `observe`; the open backlog entry on the drift report now says so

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
