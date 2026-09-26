# Recorded phase sets self-contained - Retrospective
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-26
- **Review Anchor**: 2fb44213a278a4474316f3330d51d927d705ac50

## Executive Summary
- **Duration**: 1.9 active hours against 9 h estimated.
- **Scope**: The original ask (drop the current-template membership rule, add a
  git-history check) became the two-method model (D-H): a cheap plan-doc record
  (phase set plus a code-written `**Task**: <num> (<type>)` header) and an
  exhaustive git-history check. Neither reads current templates.
- **Outcome**: Success. `cwf-manage validate` on this repository: no violations;
  284 agree, 1 approved (Task 260, by the owner), 0 differ, 5 unverifiable
  (`no-templates`).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 286` on 2026-09-26 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | 1 | 0.3 | −0.7 |
| c Design | 1.5 | 0.4 | −1.1 |
| d Implementation plan | 1 | 0.3 | −0.7 |
| e Testing plan | 0.75 | 0.0 | −0.75 |
| f Implementation | 3 | 0.8 | −2.2 |
| g Testing | 1 | 0.0 | −1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9 | 1.9 | −7.1 |

- **Variance**: Every phase came in well under. Three planning rounds (b–e were
  each committed three times) still cost 1.0 h in total. Estimates for this kind
  of task are running at roughly 4× the measured figure, as in Task 285 (6 h vs
  2.0 h).

### Scope Changes
- **Additions**:
  - The recorded type header, backfilled by code into 46 legacy plan docs (D-H):
    it lets the cheap method check a record without reading current templates.
  - `cwf-manage approve-phase-set` and a HEAD-only approvals store (D-E,
    human-only, TTY-guarded).
  - `validate --verbose` (D-B: widened sets are reported only there).
  - From exec review: git hardening against grafts, replace refs,
    `GIT_GRAFT_FILE` and `GIT_SHALLOW_FILE`; the `partial-clone` token;
    `type_state` `unreadable`; same-number deletes kept apart; `no-type`
    approvable.
- **Removals**: A Baseline cross-check (D-F). The D-G deny rules are the owner's.
- **Impact**: Larger surface than first planned, no schedule cost.

### Quality Metrics
- **Test Coverage**: every c- D5 row has a case; `prove -r t/`: 137 files, 2821
  tests, PASS (baseline 134 / 2775).
- **Defect Rate**: exec reviewers found 3 defects of substance plus several
  duplications; all fixed before the checkpoint. None found after.
- **Performance**: history check adds 2.7 s to `validate` (target ≤ 5 s); status
  aggregator 1.855 s against a 1.98 s threshold.

## Code review that did not happen
None. The status walk printed no `code review:` lines.

## What Went Well
- The two-method model split the problem cleanly: the status path needs no git,
  and history is only read by `validate`.
- Mutation checks confirmed the hardening tests discriminate.
- The census stayed byte-identical after the backfill.

## What Could Be Improved
- I paraphrased the owner's FR15 line and had to revert it.
- The review fixes, like Tasks 284 and 285, passed the f- checkpoint without a
  second review round.
- The census baseline from Task 285 had drifted by the start of exec.

## Key Learnings
### Technical Insights
- A git-history replay must neutralise every object-substitution route
  (replace refs, grafts, the two env vars), not just `--no-replace-objects`.
- Tasks sharing a number can be deleted in one commit; keying by number alone
  loses their origins.

### Process Learnings
- Estimates are consistently about 4× high for this class of task.
- An approval step that is human-only by design needs its acceptance check
  handed over explicitly; that worked here.

### Risk Mitigation Strategies
- Making the header record code-written only (D-H) removed the risk of an agent
  hand-editing a record to pass the check.

## Recommendations
### Process Improvements
- Take census baselines at the start of exec, not from a prior task.

### Tool and Technique Recommendations
- Keep mutation checks for security-relevant wrappers.

### Future Work
- `cwf-manage update-phase-baseline` (BACKLOG, Very High): acknowledge known
  validate warnings by full task-path; `--verbose` always shows them.
- Owner: the D-G deny rules; the hand-made `.git/shallow` residual (FR8).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-26
**Sign-off**: The maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Task docs: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/`
- Exec review reports: `changeset-reviews/implementation-exec/dc36c2e79942-1790440244/`
- Checkpoint commits: the task's checkpoints branch
