# Hand fixes for the phase files the v2.2 pass left - Retrospective
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-30
- **Review Anchor**: 1a013bf6510dfee208708a7ddd121931cac8b7ee

## Executive Summary
- **Duration**: 5.5 active hours against 11.5 estimated (see Time and Effort)
- **Scope**:
  - Planned: hand fixes for the 122 task directories 303.3 left, with a possible CwF code
    subtask (303.4.1).
  - Final: the owner deleted 303.4.1 and ruled that a committed owner reason settles any
    closure item. The migration was changed here to honour that, and every task directory
    now reads v2.2.
- **Outcome**:
  - All five success criteria met: 300 top-level and 27 subtask directories at v2.2;
    validate OK with deprecation count 0; the suite passes (171 files, 3547 tests).
  - Process failures: f- and g- were first set Finished with an open owner step and a
    recorded FAIL, and the Step 6 `--write` was approved by the auto-mode classifier
    instead of the owner.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.4` on 2026-10-30 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | -0.5 |
| b Requirements | 1 | 0.2 | -0.8 |
| c Design | n/a | – | – |
| d Implementation plan | 2 | 1.1 | -0.9 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 6 | 1.2 | -4.8 |
| g Testing | 1 | 0.3 | -0.7 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.1 (open) | – |
| Unattributed | – | 2.5 | – |
| Total | 11.5 | 5.5 | -6.0 |

- **Variance**:
  - f- came in far under its estimate. The owner's ruling replaced per-class hand fixes
    with one migration change and a single reason commit, and the migration did the rest.
  - The 2.5 unattributed hours are mostly the deleted 303.4.1 and the owner discussions
    around it and around the Finished-too-early statuses.

### Scope Changes
- **Additions**:
  - A migration change (`migrate-v2.1-to-v2.2`): a closure item the owner has given a
    committed reason for is settled by it, provided the reason was given for the refusal
    the gate reports now. Any install can use it.
  - Glossary entry "closure waiver (migration)"; `INSTALL.md` paragraph.
- **Removals**:
  - Subtask 303.4.1 (sub-cause routes for closure items), deleted by the owner. Its scheme
    left 150 of 204 items with no route.
- **Impact**: less work, and a general mechanism instead of per-tree edits. The owner's
  reason is a convention: nothing checks who wrote it, and the docs say so.

### Quality Metrics
- **Test Coverage**:
  - Every refusal cause in d- has a failing run.
  - The migration test covers both refusal classes end to end through validate,
    uncommitted and mismatched reasons, git failure, an undecodable record and escaped
    output.
- **Defect Rate**:
  - f- review rounds 1–3 found and fixed 15 issues, among them a waiver that could
    re-bind to a changed refusal and a git failure misreported as "not committed".
  - g- round 1: one test needed a skip when run as root.
- **Performance**: n/a.

## Code review that did not happen
All three `WAIVED` lines are the owner's answers at the round limit. No phase was over the
review cap, and no code went unread.
- **b- round `cf3db74be010-1793034683`**: waived. Both findings were applied, with no
  further round. Still right; NFR4's defect (below) was in text no lens questioned in any
  round, not in an unreviewed fix.
- **d- round `38988053c7bb-1793378686`**: waived after a re-review (it supersedes a waiver
  of `452e1e554818-1793038737`). All eleven findings were applied. Still right.
- **f- round `a25217dd697a-1793382566`**: waived. Security and robustness were clean; four
  minor findings were applied and then exercised by g-'s rounds and the suite. Still right.

## What Went Well
- Asking the owner instead of building more mechanism. The ruling that "the owner's
  reason settles it" turned a 150-item dead end into one commit.
- Step 5.4's owner-run script (`fill-reasons.sh`): it printed the reason text and the
  count, stopped for `yes`, and the output plus commit `8a825bff` are the evidence.
- Clone-then-fast-forward kept every mechanical write reviewable before it reached the
  branch.

## What Could Be Improved
- **Finished meant "close enough".**
  - f- was set Finished with Step 7 (the owner's `update-phase-baseline`) open.
  - g- was set Finished over its own recorded NFR4 FAIL.
  - The owner's correction: Finished means every planned step was done the planned way.
  - The pass-2 fix: f- stays as written (it says the step was open); g- pass 2 records the
    owner's hand completion (`ed60150c`) and checks it.
- **An owner step run by the agent.**
  - Step 6's `--write` went inside `step6.sh` and ran in auto mode.
  - The transcript records the decision as
    `{"decision":"accept","source":"config","reasonType":"classifier"}` at
    2026-10-30T17:15:15Z, so it was not the owner's.
  - The owner reviewed `9ba29dfd` afterwards and accepted the result; re-running it for a
    `user_temporary` record was judged theatre.
- **NFR4 was a poor requirement.**
  - It named a mechanism (a harness permission prompt) instead of the need: the owner
    approves each write, having seen what it changes, in a way g- can check.
  - Against `~/.claude/docs/writing-good-requirements.md` it was design disguised as a
    requirement, depended on internals (the session's permission mode), was ambiguous,
    and was compound.
  - It also ruled out the simplest working route: the owner's own terminal, as in Step 5.4.
  - e-'s check named no evidence, so g- pass 1 rested on the agent's word.
- **The plan review did not catch it.**
  - b-'s best-practice reviewer read only the Claude Code security and workflow sources.
  - It accepted the prompt as the control and warned only of prompt fatigue.
  - No source covers requirement quality, and `best-practice-resolve` cannot scope a
    source to requirements reviews.
- **The baseline commit was split from the checkpoint.** `ed60150c` was committed on its
  own because validate applies only the committed copy. This was a deviation from "fold it
  into the g- checkpoint", forced by the check.

## Key Learnings
### Technical Insights
- The transcript records each tool call's `permissionDecision` with its `source`:
  `user_temporary` for the owner, `config`/`classifier` for auto mode, `config`/`rule`
  for an allow rule. That makes "the owner approved this call" testable after the fact.
- `cwf-manage validate` reads only the committed `phase-baseline.json`, so a baseline
  repair can be checked only after it is committed.
- `cwf-checkpoint-commit` writes each successor's Review Anchor once. A re-run phase
  leaves the older anchor in place, which only widens the window.

### Process Learnings
- A phase with an open owner step or a failed check stays Testing, In Progress or Blocked.
  The owner's `! sh` line is the next action, not a note in the file.
- A step a plan gives the owner is handed over, never run inside an agent script, whatever
  the permission mode.
- Estimation: hand-fix estimates assumed per-class work. A ruling that collapses the
  classes collapses the estimate.

### Risk Mitigation Strategies
- The "no route" risk named in a- was real. It was settled by putting the decision to the
  owner, not by more code.
- Early warning: when a scheme leaves most items without a route (150 of 204), stop and
  ask.

## Recommendations
### Process Improvements
- Write owner-approval requirements as outcomes with named evidence: "the owner approves
  X after seeing Y; the approval is recorded where g- can check it".
- Design every owner step like Step 5.4: an owner-run script that prints, stops for
  `yes`, and leaves output plus a commit.
- At e-, every check states its evidence source. "Raised a prompt" is not a check.

### Tool and Technique Recommendations
- A requirements-writing best-practice source: the owner is arranging one with the
  best-practice-best-practice project.
- Plan-type scoping in `best-practice-resolve`, so that source reaches requirements
  reviews only. Appended to the backlog entry "Best-practice tags should trigger on task
  content, not blanket active-tags".

### Future Work
- The backlog item above.
- `workflow-manager status` showed 25% for a task with a–g Finished. This is already in
  the backlog as "workflow-manager status aggregate percentage weighting".

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-30
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Owner decisions: `../hand-changes.md` (2026-10-30 entry)
- Commits:
  - `18c2df4f` migration change;
  - `8a825bff` the owner's reasons;
  - `9ba29dfd` write (103 trees);
  - `97cb8dfd` f-;
  - `1a013bf6` g- pass 1;
  - `ed60150c` owner's baseline;
  - `36d5e7b4` g- pass 2.
- Evidence: scratch leaf `task-303.4/` (`g-checks.out`, `g2-validate.out`,
  `g2-prove.out`, `write-1.out`); these are not committed.
