# status view onto the walker - Retrospective
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-01
- **Review Anchor**: 7e01831662b15641de8ae7b62b3f928c2718ca6f

## Executive Summary
- **Duration**: 1.4 active hours against 2.3 estimated.
- **Scope**: as planned, plus one shared function (`view_scope`) that d- had not planned.
- **Outcome**: both status views walk through `enumerate_tasks`. Unreadable parts are
  reported (exit 3), broken trees stop at any depth, output is clamped, and valid-tree
  output is byte-identical to before.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289.3` on 2026-10-01 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | −0.1 |
| b Requirements | 0.2 | 0.1 | −0.1 |
| c Design | 0.2 | 0.1 | −0.1 |
| d Implementation plan | 0.2 | 0.1 | −0.1 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 1.0 | 0.9 | −0.1 |
| g Testing | 0.3 | 0.1 | −0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.3 | 1.4 | −0.9 |

- **Variance**: under across every phase. The parent's D8 had already chosen the
  approach, so the plan phases only restated it. f- carried nearly all the work, as
  estimated.

### Scope Changes
- **Additions**:
  - `CWF::StatusAggregator::Core::view_scope` and `unreadable_text`: two f- reviewers
    found the new block copied in both scripts; reuse outranks a second copy.
  - TC-2b and the exit-255 case: a non-guard and a robustness finding.
  - TC-19d in `t/phase-set-consumers.t` updated to S5's `null` clamp.
- **Removals**: none.
- **Impact**: small; the shared function shortened both scripts.

### Quality Metrics
- **Test Coverage**: every AC and design-added case has a named passing test; no
  line-coverage tool.
- **Defect Rate**: none found in g-; f- review findings applied or dispositioned.
- **Performance**: status +0–3.4% against 289.1 (AC11).

## What Went Well
- Golden literals captured from the unchanged scripts kept AC6 green through every edit.
- Fail-first discipline per case (red recorded in f-) caught that TC-2 at depth 0 was
  not a guard.
- The parent AC10 script checked exits and non-empty output before comparing, which
  exposed the clone's permission drift instead of comparing two failures.

## What Could Be Improved
- d- listed `t/phase-set-consumers.t` as unchanged though S5 contradicted TC-19d.
- c- named a race (`VanishAfterResolve`) that S4's own order made unreachable.
- The duplicated block was written twice before review caught it; "v2.0 keeps its own
  script" was read as "keeps its own code".

## Key Learnings
### Technical Insights
- `return` inside `eval {}` must return true, or the eval reads as failed with empty `$@`.
- Clear `$!` and `$?` before rethrowing so `die` exits 255, not a leftover errno.
- A hiding shim must use a dot-name; `<dir>.hidden` still parses as the task.

### Process Learnings
- Check each planned guard green on unchanged code before calling it a guard.
- When a plan changes an output contract, grep the tests asserting the old one.

### Risk Mitigation Strategies
- Byte-identity against captured literals plus a whole-repo comparison against the prior
  task's `.cwf/` covered the regression risk from two sides.

## Recommendations
### Process Improvements
- In d-, derive "regression-unchanged" test lists by grepping for the changed output,
  not by file name.

### Tool and Technique Recommendations
- Reuse the `ac10.pl` shape (clone, clamp, run both sides, check exits first) for 289.4.

### Future Work
- BACKLOG: TC-18's stale comment in `t/subtask-gate.t`.
- BACKLOG: one shared `new_repo` and task fixture builder for tests.
- 289.4, then the parent's f-, g- and j-.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-01
**Sign-off**: CwF retrospective

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Commits `5ff9ad25`..`7e018316` (preserved on the checkpoints branch).
- f- review reports: `changeset-reviews/implementation-exec/aa61051226d7-1790843311/`.
