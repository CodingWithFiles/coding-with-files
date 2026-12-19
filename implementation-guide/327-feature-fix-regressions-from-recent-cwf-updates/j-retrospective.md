# Fix regressions from recent CwF updates - Retrospective
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-19

## Executive Summary
- **Duration**: 2.4 active hours against 3.3 estimated.
- **Scope**: the four fixes and the accepted-risk retirement, as planned. Removing the
  cutover keys also made two further cutover backlog items moot; both were retired.
- **Outcome**: all fixes shipped. After f-'s agent close, `control` printed `continue` and
  the next phase, which is the main fix working in its own task.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 327` on 2026-12-19 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.1 | −0.1 |
| b Requirements | 0.4 | 0.4 | 0 |
| c Design | 0.4 | 0.3 | −0.1 |
| d Implementation plan | 0.4 | 0.2 | −0.2 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 1.0 | 0.9 | −0.1 |
| g Testing | 0.4 | 0.3 | −0.1 |
| h Rollout | n/a | 0.0 | – |
| i Maintenance | n/a | 0.0 | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 3.3 | 2.4 (j- open) | −0.9 |

- **Variance**: under on every phase. The changes were small and well located by the
  backlog entries; three review rounds per reviewed phase took most of the time.

### Scope Changes
- **Additions**: two moot cutover items retired ("cwf-manage validate suggests a later
  preserve-cutover-task than the documented rule", "Preserved-evidence gate: replace the
  task-number cutover with a CwF version stamp"); the checkpoint-subject read-back in
  `cwf-checkpoint-commit`, which f-'s review asked for.
- **Removals**: none.
- **Impact**: none on schedule.

### Quality Metrics
- **Test Coverage**: TC-1–10 pass; `prove -rQ -j16 t/` green.
- **Defect Rate**: no defects found in testing; review findings all minor after b-.
- **Size**: 174 added / 147 deleted under `.cwf/lib` and `.cwf/scripts`; NFR3 missed.

### Overrides
- NFR3 (size cap on added lines): missed and accepted by the owner, who restated size
  NFRs as net goals.

### Code review that did not happen
No waiver seals. Four agent closes at the round limit:
- b- round `1aaa5fb3bbf5-1797684496`: 18 fixes unreviewed in b-, three of them security
  (improvements-1, security-1, security-2).
- c- round `c9948bb32000-1797685625`: 3 fixes unreviewed in c-.
- d- round `5b090dc0fb08-1797686446`: 4 fixes unreviewed in d-, one security (security-1).
- f- round `a00efac3b824-1797690266`: 3 fixes, made as g-'s work and reviewed by g-'s
  rounds (round 2 clean).

f-'s fixes were reviewed in g-. For b-, c- and d-, no record shows a later round reading
the fixed plan text: each plan round reviews its own phase file. The code those plans
shaped was reviewed in f- and g-. No finding was declined.

## What Went Well
- The backlog entries named file and line; no exploration was needed.
- The agent-close fix proved itself live at f-.

## What Could Be Improved
- Three phases hit the round limit. The plan rounds kept finding small wording points;
  the cost was rounds, not defects.
- NFR3 was written as a cap on added lines, which a change that adds tests and deletes
  dead code cannot meet.

## Key Learnings
### Technical Insights
- Squash detection and active hours both match the checkpoint subject; building it in one
  place (`checkpoint_subject`) and reading it back after the commit keeps them aligned.

### Process Learnings
- Size requirements are net goals, a strong guideline: a small overshoot is fine, a large
  one goes to the owner.

### Risk Mitigation Strategies
- Making the closure gate stricter, not adding an agent-close exception, kept the
  "no unreviewed work in a closing commit" rule intact.

## Recommendations
### Process Improvements
- Write size NFRs as net line goals.

### Tool and Technique Recommendations
- None.

### Future Work
- None identified.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-19
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files in this directory; review rounds under `plan-reviews/` and `changeset-reviews/`
- Checkpoints branch `feature/327-fix-regressions-from-recent-cwf-updates-checkpoints`
