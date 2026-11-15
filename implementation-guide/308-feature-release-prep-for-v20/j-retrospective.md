# Release prep for v2.0 - Retrospective
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-15
- **Review Anchor**: 94be5fc650e99862b37491341f63b899be53e1af

## Executive Summary
- **Duration**: 4.0 active hours against 5.1 estimated
- **Scope**: As planned: v2.0 support removed and refused with exit 66 naming v1.1.307; VersionRouter kept without its v2.0 route; Task 306 aliases kept; docs corrected. Added in f-'s review: task inference no longer resolves to a v2.0 task.
- **Outcome**: All success criteria met; prove 176 files / 3667 tests PASS, validate OK. Ready for the owner's v2.0.x tag.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 308` on 2026-11-15 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.1 | -0.2 |
| b Requirements | 0.4 | 0.5 | +0.1 |
| c Design | 0.5 | 0.7 | +0.2 |
| d Implementation plan | 0.4 | 0.4 | 0.0 |
| e Testing plan | 0.3 | 0.1 | -0.2 |
| f Implementation | 2.0 | 1.9 | -0.1 |
| g Testing | 0.5 | 0.2 | -0.3 |
| h Rollout | 0.2 | 0.0 | -0.2 |
| i Maintenance | 0.2 | 0.0 | -0.2 |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 5.1 | 4.0 (open phase) | -1.1 |

- **Variance**: c- ran four review rounds (one owner re-review), the main overrun. g- came in under because f-'s review rounds already caught the test gaps; h-/i- had no deployable surface.

### Scope Changes
- **Additions**:
  - Inference: a deliberate signal (branch, worktree, state) for a v2.0 task now yields `uncorrelated` with `<signal>(v2.0)` reasons, rather than picking it (f- deviation 7). Found by f-'s robustness review.
  - Shared refusal wording (`$V20_NAMES`, `$V20_UNREAD`, `$V20_REMEDY`, `is_v20_record`), from f- improvements findings.
  - Seven doc lines fixed in g- that the f- sweep missed.
- **Removals**: none. The `post-checkout` githook run on a v2.0 branch has no test; the owner's real-world upgrade covers it (h-).
- **Impact**: about +0.5 h in f- review rounds; no quality cost.

### Quality Metrics
- **Test Coverage**: TC-1–TC-12 each mapped to a test; one gap (TC-4 githook) carried to rollout.
- **Defect Rate**: 23 f- findings over three rounds, all applied; 1 g- finding (an unasserted TC-1 shape recorded as passed), applied.
- **Performance**: not in scope.

## Code review record (Step 6a)
- **b-, c-, d-: AGENT-CLOSED** at the round limit, with fixed-unreviewed counts of 8, 5 and 3 and nothing dropped. The next reviewed phases covered those fixes: c- reviewed b-'s fixes, d- reviewed c-'s, and f- reviewed the code d- planned.
- **c- and d-: RE-REVIEW**, the owner's choice at the third-round stop: c- round 1f93f8457207-1794680309 and d- round 3231909f50f5-1794681342.
- **f-: WAIVED**, round 91495c39fcbe-1794703758, by the owner at the round limit. The round had one finding, which was applied. g-'s two rounds reviewed the code after it (round 1 one finding, round 2 clean), so the waiver still looks right.
- **f-: over-cap route Review.** The owner chose to have the over-cap changeset reviewed, not waived.
- No `unverified`, `UNPARSABLE`, `flags: absent` or `raised` lines.

## What Went Well
- Refusing v2.0 tasks rather than migrating them kept the change small. One exception class with one exit code and one message covers 19 helpers.
- Review rounds caught real defects: the first inference fix was too broad (it blocked every write while a v2.0 task was In Progress), and the g- review caught an untested refusal shape.
- The owner's decisions were settled up front in a- and never re-opened.

## What Could Be Improved
- The f- doc sweep missed seven contrary lines that g-'s recorded greps found. The FR6–FR8 greps should have run in f-, not first in g-.
- The g- record's test count went stale after the g- fix round (3666 recorded, 3667 final). A fix round that adds tests should update the record's totals.
- Three plan phases closed at the round limit. Plan rounds converge slowly on a removal task with many call sites.

## Key Learnings
### Technical Insights
- A removed format still needs its frozen name set (`CWF::WorkflowFiles::V20`) to recognise and refuse it, so "remove support" is not "remove all code".
- In inference, heuristic votes (recency, progress) and deliberate votes need different handling of an unsupported candidate. Dropping the first kind and refusing on the second avoids both false picks and blanket denial.

### Process Learnings
- Run each recorded-check grep in the phase that makes the change, then repeat it in g-.

## Recommendations
### Process Improvements
- For release-prep sweeps, run the FR grep set at the end of f-.

### Future Work
- Remove the Task 306 aliases in the release after v2.0.x (existing backlog entry).
- Revisit the `.gitignore` `.cig/migration-backup/` line (backlog entry added in h-).
- Removing v2.1 format support is the next removal of this kind.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-15
**Sign-off**: The maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoint commits: `feature/308-release-prep-for-v20-checkpoints`
- Review reports: `changeset-reviews/` and the plan-review directories under this task
