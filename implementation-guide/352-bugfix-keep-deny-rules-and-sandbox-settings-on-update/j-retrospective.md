# Keep deny rules and sandbox settings on update - Retrospective
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-29

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as asked. The way CwF tells its entries from the user's changed in b-, on the owner's suggestion: git is the record, and no new file is kept
- **Outcome**: an install, an init and an update keep the user's own `Read(...)` deny rules and `sandbox` settings, and what is removed is printed. One of the two security faults that hold back a release is fixed

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 352` on 2026-12-29 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.2 | 0.4 | +0.2 |
| c Design | 0.2 | 0.1 | -0.1 |
| d Implementation plan | 0.1 | 0.0 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.4 | 0.2 | -0.2 |
| g Testing | 0.1 | 0.1 | 0.0 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 1.3 | 1.0 | -0.3 |

- **Variance**: b- took twice its estimate, because who wrote an entry could not be told from its form and the first answers did not hold. The later phases then went faster than planned

### Scope Changes
- **Additions**: none
- **Removals**: none
- **Impact**: one success criterion changed. a- said that an entry that could be either's is kept. The owner chose that an entry both wrote is removed with CwF's, with a line that says so and how to keep it

### Quality Metrics
- **Test Coverage**: every acceptance criterion has a case, or a trial by hand in `g-`. Full suite: 206 files, 4,451 tests, all pass
- **Reviews**: three rounds each in b- and c-, one each in d-, f- and g-. No waiver. The agent closed b-, d- and f- with 6, 6 and 9 fixes that no round of that phase had read, one of b-'s for a security finding. The next reviewed phase's round took each set in, and the security reviewer of f- checked that finding by name. g- closed with one minor finding declined
- **Defects**: one, a false message for a mistyped setting, found by two reviewers of f- and fixed in `g-` with a test

### Overrides
None

## What Went Well
- The owner's question, whether git could keep the record, replaced a file that CwF would have had to write, protect and migrate
- Writing the tests first showed the fault in eleven of twelve cases
- The trial that installs the release before the fix, then updates from it, shows the fault and the fix side by side

## What Could Be Improved
- One question was put to the owner on a wrong account of what a first install does. It was corrected and asked again
- The size expected in d- was written as a sentence, so the tool that compares it with the result could not read it
- The first form of the new tests took one expected list from the result it was checking

## Key Learnings
### Technical Insights
- An entry's form does not say who wrote it. A tool that edits a user's file needs a record of what it wrote, and git may already be one
- In Perl, a failed match among a call's arguments is no argument at all, not a false one

### Process Learnings
- Check the premise of a question to the owner against the code before asking it

### Risk Mitigation Strategies
- When the record is missing or unreadable, everything is kept. The worst case is a leftover entry and a line about it, not a lost protection

## Recommendations
### Process Improvements
- None beyond the learnings above

### Tool and Technique Recommendations
- None

### Future Work
- Before a release: "A manual install leaves CwF's reviewer agents without their read-only Bash limit"
- Known limits, stated in `sandboxing.md`: entries merged but never committed stay when the feature is turned off again, and a user's exact copy of CwF's entries can be taken for CwF's if the settings file is committed without `cwf-project.json`

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-29
**Sign-off**: the maintainer, at merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- The per-phase commits: the task's checkpoints branch
