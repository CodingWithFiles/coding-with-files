# Closure gate judges only the latest round chain - Retrospective
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-05
- **Review Anchor**: ca1fb6aa6b57e1ba6e19145b587182eb7a7b3caf

## Executive Summary
- **Duration**: 2.9 active hours against 4.2 estimated.
- **Scope**: as planned. The latest-chain rule (D4–D6), the one `latest_run` ordering, and
  the builders' `latest`/`phase` flags all landed. One owner-approved test edit (TC-4.9).
- **Outcome**: success, with one criterion still to be confirmed in 303. A letter with a
  flagged latest round is judged by that round's chain alone, and window, gate and mark
  share one walk (`_mark_walk`). The 303 g- probe no longer refuses `end-ambiguous`.
  303 g- closing for real is 303's own g- step, after the fast-forward.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.5` on 2026-11-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.2 | −0.3 |
| c Design | 0.7 | 0.2 | −0.5 |
| d Implementation plan | 0.5 | 0.2 | −0.3 |
| e Testing plan | 0.4 | 0.1 | −0.3 |
| f Implementation | 1.0 | 1.8 | +0.8 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.1 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.2 | 2.9 (includes an open phase) | −1.3 |

- **Variance**: the plans came in under their estimates. f- went over by 0.8 h: three
  review rounds, an earlier fixture that refused for the wrong reason (LC-37), and a dry
  run that could not be done in a worktree.

### Scope Changes
- **Additions**:
  - `_mark_walk` (f- round 1, robustness-1). The gate lost the mark that mark mode keeps
    across a whole-letter decline, so the two disagreed (FR7). They now share one walk.
  - The `waived_window_of` test helper (f- round 2).
- **Removals**: none.
  - Robustness-2 is a known limit by owner decision: after a self-loop or revert round,
    an over-cap waiver is dropped, and the gate fails closed (BACKLOG
    `fJCoAA2UMDl8atzq4vKauA`).
- **Impact**: about 0.8 h on f-; no change to quality.

### Quality Metrics
- **Test Coverage**: LC-1 to LC-40 are all asserted. The full suite is 171 files, 3562
  tests, PASS, and `cwf-manage validate` is OK.
- **Defect Rate**: reviewers found 5 issues in f- round 1, 4 in round 2, and 1 (cosmetic,
  waived) in round 3. g- round 1 found 1, a PASS that should have read not met. None was a
  security finding.
- **Performance**: not applicable.

## Success Criteria
- [x] A phase whose earlier rounds were cut off from its mark closes on its latest chain
  (LC-1–13).
- [x] Earlier rounds neither satisfy nor block the gate (LC-1–7, LC-30–35).
- [x] Every existing refusal still fires for the latest chain (LC-20–28).
- [ ] 303 g- closes on its Pass 2 rounds. Not yet done: the probe now gives
  `post-round files 17`, not `end-ambiguous`, and `closure_refusal` closes on the owner's
  waiver. The real `cwf-checkpoint-commit 303 g` runs in 303's g- after the fast-forward.
- [~] The 303.1.4 and 303 c- shapes. The unit cases (LC-8–13) model those shapes. The
  real 303.1.4 and 303 c- files were not re-run.

## Code Review Record (Step 6a)
- **WAIVED b** round `a16614483992-1793495005` (an earlier re-review superseded), **c**
  `ac5f2cf52290-1793496110`, and **d** `0d158dd92cba-1793527509`. Each was a plan-phase
  owner waiver after its rounds. These are owner records, not over-cap waivers; no plan
  phase went over the cap.
- **WAIVED f** round `b06e9b59aa68-1793861547` (round 1's re-review superseded). The
  reason: "two dead test lines, cosmetic". That still holds: the lines are an unused
  `round_record_read` and a guard-only `$wend` in LC-39.
- **g-**: two terminal rounds. Round 2 was clean, with no waiver.
- Every round is terminal. No round is unverified and no flag is absent.
- Four waivers across six reviewed phases. Each one came after the fix rounds had
  converged to cosmetic or settled points, not to get past the cap. Still, a plan-phase
  waiver in every one of b, c and d suggests the plan rounds are turning up diminishing
  findings.

## What Went Well
- The fix was small and mechanical. The latest chain is the latest round's own walk, so
  no ordering of records was needed.
- The fix rounds caught a real mark/gate disagreement (robustness-1) that the design
  missed.
- Fail-closed held throughout: every new exit refuses, and the known limit refuses too.

## What Could Be Improved
- **The dry run could not happen in a worktree.** From a linked worktree the helper reads
  the main checkout's task directory, which e- did not know. It ran in the main checkout
  instead (BACKLOG `izgWZxT_eaWJEPhBG4f5cg`).
- **e- expected `files 0`.** It missed that this change's own commits are post-round
  content for 303 g-. A dry run's expected value should account for the change itself.
- **A first fixture refused for the wrong reason.** LC-37 refused `end-ambiguous`, not
  the reason under test. Pinning exact reasons (best-practice-2) is what exposed it.

## Key Learnings
### Technical Insights
- The builder's decline names differ from the gate's (`run-key-absent` becomes
  `record-absent` through `%DECLINE_OF`). Test plans should name what the gate prints.
- When a refactor moves a loop into a helper, carry its seed values across too: dropping
  the `phase-too-new` seed changed a fallback reason.

### Process Learnings
- Three f- rounds converged quickly: about 300 diff lines, then 190, then a cosmetic
  finding. Round 3's cost was small against its result.

### Risk Mitigation Strategies
- "Fails open" was the top risk. It was handled by keeping every refusal and testing each
  one against the latest chain. Security found nothing in any round.

## Recommendations
### Process Improvements
- A dry-run criterion should state its expected value net of the change's own post-round
  content.

### Tool and Technique Recommendations
- Assert exact refusal reasons, never prefixes or `isnt`.

### Future Work
- BACKLOG `fJCoAA2UMDl8atzq4vKauA`: an over-cap waiver is dropped after a self-loop or
  revert round.
- BACKLOG `izgWZxT_eaWJEPhBG4f5cg`: the helper reads the main checkout's task directory
  from a linked worktree.
- The "`my $why` masks" warning at `t/closure-gate.t:1567` predates this task (`7fc579a7`).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-05
**Sign-off**: Maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review rounds under `plan-reviews/` and
  `changeset-reviews/`.
- Checkpoints branch `bugfix/303.5-closure-gate-judges-only-the-latest-round-chain-checkpoints`.
