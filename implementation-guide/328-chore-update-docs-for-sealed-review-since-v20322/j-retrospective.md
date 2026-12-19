# Update docs for sealed review since v2.0.322 - Retrospective
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-19

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the docs audit's ~35 stale passages plus extras E1–E7, less `cwf-claude-settings-merge` (excluded by the owner). Three more stale passages found by the AC sweep were added.
- **Outcome**: every item fixed after checking it against the code; none refuted. One code change: `validate` reports a retired `workflow.closure` block (warning, never a violation). Suite and validate green.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 328` on 2026-12-19 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.4 | 0.2 | -0.2 |
| b Requirements | 0.4 | 0.2 | -0.2 |
| c Design | n/a | – | – |
| d Implementation plan | 0.6 | 0.2 | -0.4 |
| e Testing plan | 0.3 | 0.0 | -0.3 |
| f Implementation | 3.0 | 0.4 | -2.6 |
| g Testing | 0.5 | 0.1 | -0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.2 (open) | -0.1 |
| Unattributed | – | 0.0 | – |
| Total | 5.5 | 1.4 (open) | -4.1 |

- **Variance**: f- was estimated as serial reading of ~30 files; parallel agents, each told to verify an item against code before editing, did it in a fraction of that.

### Scope Changes
- **Additions**: `central-template-pool.md`, `Upstream.pm` comments and `security-review-changeset` text (AC2(b) judgement read); 22 hash refreshes instead of 19.
- **Removals**: none. `cwf-claude-settings-merge` was out of scope from the start.
- **Impact**: ~485 production lines against 600 planned.

### Quality Metrics
- **Test Coverage**: new subtest in `t/validate-config.t` and an FR4c extension in `t/cwf-manage-section-refs-guard.t`, both red first. `prove -rQ -j16 t/`: 193 files, 3903 tests, pass.
- **Defect Rate**: review found 15 findings in f- (9, 2, 4), 1 security; 3 in b-; none in g-.
- **Performance**: n/a.

### Overrides
none

### Code review that did not happen
- **Waivers**: none (`git log --grep='^CwF-Seal: waiver'` from 788ddfac: empty).
- **AGENT-CLOSED b-** (round b8a245dbebf2-1797699572): 3 fixes unreviewed in b-; d-'s three rounds reviewed the plan after them. Declined 0.
- **AGENT-CLOSED f-** (round f9a3fb6add88-1797703927): 4 fixes unreviewed in f-; g- round 8e6fa2e1e016-1797704389 reviewed them, no findings. Declined 0.

## What Went Well
- Verifying each audit claim against code before editing: no audit item turned out false, but the check was cheap insurance against model-written audits.
- The AC2(b) judgement read caught stale text the grep patterns could not.
- The hash refresh helper refused any path whose recorded hash differed from HEAD, so only this task's edits were signed.

## What Could Be Improved
- f- needed all three rounds; round 3 fixed defects round 2's fix introduced (a positional pointer to "the paragraph above").
- `BACKLOG.md` missed the f- checkpoint because `cwf-checkpoint-commit` does not stage it; caught and committed at g-.

## Key Learnings
### Technical Insights
- Suite failures seen before a hash refresh are stale hashes, not regressions; run the suite after the refresh.

### Process Learnings
- An audit-derived file list is a floor; plan a sweep for what the audit missed.
- Cross-references should link their target, never describe its position.

### Risk Mitigation Strategies
- Risk 1 (wrong audit claim) mitigated by verify-before-edit; it did not materialise.

## Recommendations
### Process Improvements
- None beyond the follow-up below.

### Tool and Technique Recommendations
- Keep the pre-refresh check (recorded hash equals HEAD blob) as the standard before any hash refresh.

### Future Work
- `cwf-checkpoint-commit` should stage `BACKLOG.md` when it changed, matching the documented staging set (new backlog entry).
- Remove the unreachable migration closure-waiver branch (already in BACKLOG).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-19
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files in this directory; review rounds under `plan-reviews/` and `changeset-reviews/`.
- Checkpoints branch: `chore/328-update-docs-for-sealed-review-since-v20322-checkpoints`.
