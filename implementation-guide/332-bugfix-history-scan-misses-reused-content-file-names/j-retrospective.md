# History scan misses reused-content file names - Retrospective
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-21

## Executive Summary
- **Duration**: 1.2 active hours against 1.9 estimated
- **Scope**: the backlog entry's fix, widened by the owner before b- to content under every
  path and to submodule names in all three git scans
- **Outcome**: complete. The scanner no longer misses a file name because another path has its
  content, and a repository with submodules can use the commit check

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 332` on 2026-12-21, with j- open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.4 | +0.3 |
| b Requirements | 0.3 | 0.3 | 0.0 |
| c Design | 0.3 | 0.1 | -0.2 |
| d Implementation plan | 0.3 | 0.1 | -0.2 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.4 | 0.2 | -0.2 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.2 | 0.0 | open |
| Unattributed | – | 0.0 | – |
| Total | 1.9 | 1.2 | -0.7 |

- **Variance**: planning took longer, as the probes ran there and the scope was settled there.
  Later phases were shorter for it.

### Scope Changes
- **Additions**: content under every path, submodule names, and the commit check's fault on a
  staged submodule, all by the owner's answers. The design added scans run in a subdirectory,
  which read only part of the repository.
- **Removals**: none
- **Impact**: the four parsers became two, so the scanner grew by 25 net lines only

### Quality Metrics
- **Test coverage**: every acceptance criterion has a case or a recorded result; ten new subtests
- **Defects**: one wrong expectation in a new test, found by the full suite in f-
- **Performance**: 328 s against 331 s, limit 10%, with identical findings
- **Reviews**: two rounds each in b-, c- and d-, one in f-; none in g-, where nothing under
  review changed. No waiver and no close at the round limit

### Overrides
none

## What Went Well
- The plan reviews found two faults before any code: a design that did not cover a scan in a
  subdirectory, and a git id shown where the path belongs, which Perl would not have warned of
- Running the new cases on the unchanged scanner showed that each fails for its own reason

## What Could Be Improved
- `workflow-manager control` says that g- is not committed though it is: a reviewed phase with
  nothing to review has no seal, and only a seal marks it closed. In the backlog.

## Key Learnings
### Technical Insights
- A skip must be keyed on everything the judgement reads. Here that is the path as well as the
  content, since rules and acceptances are scoped by path
- A parser that passes over what it cannot read turns a change in git's output into a clean result
- Git hides submodules from a listing by settings, a tracked `.gitmodules` among them

### Process Learnings
- Declining the two minor findings in f- saved a round of six reviewers for a comment and a
  matter of style

## Recommendations
### Future Work
- "Review changeset can miss a submodule hidden by ignore=all" (in the backlog, from c-)
- "control reports a committed phase as uncommitted when it had nothing to review" (in the backlog)
- The comment above `scan_history` opens with "a fixed number of git processes"; correct it with
  the next change to that script

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-21
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Review reports: `plan-reviews/` and `changeset-reviews/` in this directory
