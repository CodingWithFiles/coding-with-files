# Stop the test suite leaving temp files - Retrospective
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-27

## Executive Summary
- **Duration**: 0.7 active hours to the end of g-, against 1.0 estimated
- **Scope**: as asked. One leftover outside the temp directory was found on the way and fixed too
- **Outcome**: a full run of the suite leaves no temp files, and a test that starts leaving some fails

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 346` on 2026-12-27 (advisory; see `.cwf/docs/glossary.md#active-hours`), before j- was written

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.1 | 0.2 | +0.1 |
| c Design | 0.2 | 0.1 | -0.1 |
| d Implementation plan | 0.1 | 0.1 | 0.0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.2 | 0.2 | 0.0 |
| g Testing | 0.1 | 0.1 | 0.0 |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 1.0 | 0.7 | -0.3 |

- **Variance**: small in every phase

### Scope Changes
- **Additions**: `t/pretooluse-payload-capture.t` removes what its hook writes to `/tmp`
- **Removals**: none
- **Impact**: two assertions added

### Quality Metrics
- **Test Coverage**: all eleven planned cases pass; the full suite is 206 files and 4,397 tests
- **Defect Rate**: review found none in the finished code
- **Performance**: 83 to 84 s for the suite, 81 s before

### Reviews
- **Waivers**: none
- **Agent closes**: b-, c- and f- closed on minor fixes (4, 4 and 3 of them). The next reviewed phase's round covered each.
  Declined: three in f-, each with its reason in the report
- **g-**: no findings

### Overrides
none

## What Went Well
- One block in the test library replaced thirteen hand-written lists
- Five mutations of the clean-up each fail a test

## What Could Be Improved
- The first draft of the new cases would have removed the shared temp directory, had it run before the library was changed. A
  permission check stopped it, not the author
- The first clean result came from a sandbox where `/tmp` is read-only, which hid a leftover

## Key Learnings
### Technical Insights
- A forked child inherits `END` blocks, so a clean-up there must check which process it is in
- `-w` says a directory on a read-only mount is writable, unless `use filetest 'access'` is on

### Process Learnings
- A test that deletes needs its own sandbox before it is run to see it fail

## Recommendations
### Future Work
- None. What earlier runs left is still there, and is the owner's to remove

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-27
**Sign-off**: privacy round, then the owner's merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `bugfix/346-stop-the-test-suite-leaving-temp-files-checkpoints`
