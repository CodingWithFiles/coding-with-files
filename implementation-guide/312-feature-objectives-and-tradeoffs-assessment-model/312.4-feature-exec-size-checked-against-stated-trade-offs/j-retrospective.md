# Exec size checked against stated trade-offs - Retrospective
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-25
- **Review Anchor**: 6d4e690e9ed369d8338d2b5d9a4b709333f82e72

## Executive Summary
- **Duration**: 1.3 active hours against 2.3 estimated (see Time and Effort).
- **Scope**: as planned. Two of b-'s choices changed: the record moved from f- to g-,
  and one token was added (see Scope Changes).
- **Outcome**: g- now compares f-'s size with d-'s estimate, and j- has an Overrides
  section. This task's own comparison was 455 measured against 400 expected,
  `within`.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 312.4` on 2026-11-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | – | 0.0 | – |
| b Requirements | – | 0.2 | – |
| c Design | – | 0.2 | – |
| d Implementation plan | – | 0.2 | – |
| e Testing plan | – | 0.0 | – |
| f Implementation | – | 0.4 | – |
| g Testing | – | 0.1 | – |
| h Rollout | – | 0.0 | – |
| i Maintenance | – | 0.0 | – |
| j Retrospective | – | 0.0 | – |
| Unattributed | – | 0.0 | – |
| Total | 2.3 | 1.3 (j- open) | −1.0 |

- **Variance**: a- estimated the task as a whole, so there are no per-phase figures.
  Most of the time went to review rounds: three in each of b-, c-, d- and f-, and two
  in g-.

### Scope Changes
- **Additions**:
  - `no comparison: phase set undeterminable`, so that an undeterminable phase set
    does not read as `d- missing` (f- round 1).
  - `--help` on `cwf-exec-size`.
- **Changes from b-**:
  - c- moved the record from f- to g-, because closure refuses an edit to f- after
    its round.
  - `git error` became `helper error`.
  - A `-`-leading anchor gives `anchor missing`, not `anchor rejected`.
- **Removals**:
  - The end-equals-start test, because that state cannot be reached. The guard
    stays.
  - Re-measuring 312.1, because its anchor is unreachable after the squash.

### Quality Metrics
- **Tests**: `t/exec-size.t` (10 subtests) and a new refusal case. Full suite: 180
  files, 3793 tests, PASS.
- **Defects found in review**: one regression, introduced by a round-1 fix and fixed
  in round 2. Moving the f- read onto `CommittedStore` had dropped the git
  location-variable unset.
- **Performance**: 0.095 s on a 2000-line window, against a 5 s target.

### Size against plan
455 measured against 400 expected, `within` (g-). The refactor's moved block cost
less than d- feared.

### Overrides
- Agent closes at the round limit (Step 6a). The status walk reports three, each
  with its fixes applied after the last round:
  - b-: round `52b22265bb56-1795608375`, 6 fixes. c- reviewed them.
  - c-: round `a021d5390b8d-1795609222`, 4 fixes. d- reviewed them.
  - d-: round `05c61a621bf4-1795610087`, 2 fixes. These were the `cat-file -e`
    mapping and a stub test, both built in f- and reviewed by f-'s rounds.
- Declined: f- best-practice-7 (`List::Util::any` in the floor loop). It was declined
  so that the moved code stays verbatim, putting Simple ahead of the reviewer's
  style point.
- No `bought:` line: the outcome was `within`.

## What Went Well
- The design step-back in d- round 2 made `match_end` measure-only. The normal
  review run's matching is unchanged, and the existing suites passed unedited.
- Three lenses independently caught the round-2 environment regression.

## What Could Be Improved
- A round-1 "reuse the library" fix silently dropped a property that the old code
  had (the env unset). When swapping in a shared helper, list what the old call
  guaranteed.
- NFR1 was first argued rather than measured. Time a requirement under its stated
  condition the first time.

## Key Learnings
### Technical Insights
- A measure that reads two commits needs no index and writes nothing. That is why
  it can run before the scratch directory, the private index and the run boundary.
- After a squash, f-'s anchor is unreachable, so the size check belongs in g-.

### Process Learnings
- The d- estimate (400) was close (455). Counting the block to be moved was the
  right basis.

## Recommendations
### Future Work
- Revisit the 1.5 factor once several tasks have outcomes (i-).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-25
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoint commits: `feature/312.4-exec-size-checked-against-stated-trade-offs-checkpoints`
