# Shared review rounds for every reviewed phase - Retrospective
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-13
- **Review Anchor**: d6280a17755f982608c636f383ff1b2939ff99ce

## Executive Summary
- **Duration**: 8.0 active hours against 15.0 estimated
- **Scope**: re-scoped at c- from a d-only chore to shared review rounds for b/c/d/f/g,
  format v2.2, a configurable round limit and the v2.1→v2.2 migration. Running the
  migration on this repository is Task 303.
- **Outcome**: delivered. `prove -rQ t/` 164 files, 3441 tests; `validate` OK. The
  dry run holds 78 of 275 trees, which needs an owner decision before Task 303.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.6` on 2026-10-13 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 1.5 | +1.0 |
| b Requirements | 1.0 | 0.2 | −0.8 |
| c Design | 2.0 | 0.7 | −1.3 |
| d Implementation plan | 2.0 | 0.9 | −1.1 |
| e Testing plan | 1.0 | 0.0 | −1.0 |
| f Implementation | 6.0 | 4.5 | −1.5 |
| g Testing | 1.5 | 0.1 | −1.4 |
| h Rollout | 0.25 | 0.1 | −0.15 |
| i Maintenance | 0.25 | 0.0 | −0.25 |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 15.0 | 8.0 | −7.0 |

- **Variance**: a- ran over with the re-scope. Active hours count attended time only;
  the review rounds (7 at d-, 10 at f-) ran mostly unattended, so the low figures
  understate wall-clock.

### Scope Changes
- **Additions**: the re-scope at c- (owner, 2026-10-13); the migration tool.
- **Removals**: the migration's run on this repository, moved to Task 303.

### Quality Metrics
- **Test Coverage**: every AC1–AC5 case has a passing test (TC-9 in i-).
- **Defect Rate**: f- rounds 1–4 found real defects in the migration and validate
  provenance; all fixed in f-.
- **Performance**: NFR1 producer run 608 ms.

## Code review that did not happen
- **d- WAIVED, round `09c64b5747e9-1791893003`** (owner): "waived after 7 rounds;
  round-7 fixes applied, security clean; remaining refinements are checked by f- exec
  reviews against code". The five earlier rounds were re-reviews (`superseded:
  re-review` ×5). It still looks right: f-'s ten rounds reviewed the code the plan
  described.
- No over-cap halt, deferral or unverified record in any phase.

## What Went Well
- The scratch-clone dry run (TC-12) tested the migration on real history and found
  the held-tree question before Task 303, not during it.
- Shared readers: the migration and validate use the same header and record readers,
  so they cannot disagree on a tree's format.

## What Could Be Improved
- f- ran ten rounds; from about round 6 the fixes were hardening past the design and
  fixes to earlier fixes. 302.6 is itself v2.1, so it had no round limit.
- Historical v2.1 phases fail today's closure gate; the migration's design assumed
  committed Finished phases would pass it.

## Key Learnings
### Technical Insights
- Re-checking a gate over history is a different question from checking it at
  closure: rules added later fail records that predate them.

### Process Learnings
- Past about four fix rounds with only minor or self-caused findings, stop and ask
  the owner rather than run another round.

## Recommendations
### Future Work
- **Task 303**: owner decides on the 78 held trees (exclude, or let a reason resolve a
  closure refusal on an already-committed Finished phase), then migrates.
- Round-10 declined advisories are in the f- checkpoint commit message; none is a
  defect.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-13
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/302.6-shared-review-rounds-for-every-reviewed-phase-checkpoints`
- Review records: `changeset-reviews/` and `plan-reviews/` under this task directory
