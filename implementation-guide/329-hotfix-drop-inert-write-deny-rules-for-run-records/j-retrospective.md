# Drop inert Write deny rules for run records - Retrospective
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-20

## Executive Summary
- **Duration**: 0.7 active hours against 1.8 estimated
- **Scope**: as planned; nothing added or removed
- **Outcome**: Claude Code no longer warns about the six run-record `Write(...)` denies in
  this repo, and the next CwF update removes them from other installs. Run-record paths
  are still refused to the file tools.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 329` on 2026-12-20, with j- still open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.1 | −0.1 |
| b Requirements | 0.2 | 0.2 | 0.0 |
| c Design | n/a | n/a | n/a |
| d Implementation plan | 0.2 | 0.1 | −0.1 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 0.3 | 0.2 | −0.1 |
| g Testing | 0.3 | 0.1 | −0.2 |
| h Rollout | 0.1 | 0.0 | −0.1 |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.3 | 0.1 | −0.2 |
| Unattributed | – | 0.0 | – |
| Total | 1.8 | 0.7 | −1.1 |

- **Variance**: under in every phase but b-, which took three review rounds. The change is
  one generator line and a six-line list, so the fixed cost per phase was overestimated.

### Scope Changes
- **Additions**: none
- **Removals**: none
- **Impact**: none

### Quality Metrics
- **Test Coverage**: every acceptance criterion (AC1–AC7) has a passing test case;
  full suite re-run on the final code at j-: 193 files, 3905 tests, PASS
- **Defect Rate**: none found in g-
- **Performance**: n/a

### Reviews that did not happen
- **Waivers**: none.
- **Agent close**: b- closed at its round limit with two applied fixes unreviewed there,
  one of them a security finding (security-1). d-'s first work commit carried both, so
  d-'s rounds covered them; d-'s second round was clean.
- **Declines**: two in f- round 1, reasons in the reports: improvements-2 (drop TC-6c's
  regex; kept, because it pins the six strings independently of the generator) and best-practice-1 (renaming `%TRUST_FILE_DENY`).

### Overrides
none

## What Went Well
- a- named the orphaned-entry risk before any code, so the merge fix was planned with the
  generator fix.
- The live probe tested the one assumption the protection rests on.

## What Could Be Improved
- b- needed three rounds for a small change, mostly over the probe's path and clean-up.
- d-'s size was prose, not an integer, so the size check could not compare.
- The owner was told that the `Write(**/.privgrep-allow)` deny was not written by CwF. That
  was not checked and is wrong: `CWF::Privacy::TRUST_FILE_DENIES` generates it.

## Key Learnings
### Technical Insights
- Claude Code applies `Edit(path)` denies to every file-editing tool; a path-scoped
  `Write(path)` rule matches nothing.
- Ownership by exact text means that generated text, once shipped, must stay recognised
  until installs are clean of it.

### Process Learnings
- A rule copied in pairs ("Edit and Write") was never tested for effect. Probe a new
  protection when it is introduced.

### Risk Mitigation Strategies
- Literal seeds in the test guard the retired text against later generator changes.

## Recommendations
### Process Improvements
- Write d-'s expected size as a bare integer.

### Tool and Technique Recommendations
- For a deny rule, probe a path that matches the pattern but holds no real record.

### Future Work
- The five other path-scoped `Write(...)` denies are equally inert; recorded in the backlog
  as "Other CwF Write deny rules are inert too". Whether to do it is the owner's decision.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-20
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, execution records and review rounds: this task directory
- Per-phase commits: the task's `-checkpoints` branch
