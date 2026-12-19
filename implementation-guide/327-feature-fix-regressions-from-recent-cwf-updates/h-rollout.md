# Fix regressions from recent CwF updates - Rollout
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for Fix regressions from recent CwF updates.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main (the owner's act).
- **Rationale**: nothing here is a runtime service. The four fixes (agent close carried by
  the next reviewed phase, exec size from the previous closure, cutover remnants removed,
  `control` after a Finished g-) change together with their docs and tests. Removing the
  cutover keys only drops a `cwf-manage validate` note; no config an install has set is
  refused.
- **Rollback Plan**: revert the squash commit. No record format changed; seals and round
  files written under this task read the same to the old code.

### Pre-Deployment Checklist
- [x] Code review: f- three rounds (agent close at the limit, its fixes reviewed in g-);
  g- two rounds, round 2 clean on all three lenses
- [x] `prove -rQ -j16 t/` green; TC-1–10 pass
- [x] Live proof: after f-'s agent close, `control` printed `continue` / `/cwf-testing-exec`
- [x] Hashes refreshed; `cwf-manage validate` OK
- [x] NFR3 (size) over its goal, accepted by the owner
- [x] Retired backlog items in CHANGELOG; BACKLOG removals committed with this phase

## Rollout Plan
### Stage 1: This repository
- **Scope**: live on the task branch; a new session loads the changed skills (skills are
  session-cached).
- **Success Metrics**: the next phase to hit the round limit closes by agent close without
  a refusal; g-'s "Size against plan" reports a figure, not "measurement failed".

### Stage 2: Other CwF installs
- **Scope**: each install picks this up with `cwf-manage update` and a new session. No
  settings merge is needed. Installs that set the two cutover keys see the validate note
  disappear; the keys are ignored, as they already were.
- **Success Metrics**: no install reports a closure refusal it did not get before.

### Stage 3: Full use
- **Scope**: every task closing after the update.
- **Monitoring**: see below.

## Monitoring
### Key Metrics
- **Closure refusals at the round limit**: any `post-round-change` refusal after an agent
  close means the carried fixes were not recognised as the next phase's work.
- **`cwf-checkpoint-commit` subject warnings**: a mismatch means a hook rewrote a checkpoint
  subject, which `_closed_by_squash` and active hours both depend on.

### Alerting
- A closure that passes with unreviewed work: treat as a security defect in the gate.

## Rollback Plan
### Triggers
- The gate passes unreviewed work after an agent close (revert).
- A closure is refused that the docs say passes (fix forward).

### Procedure
1. **Immediate**: the owner's waiver remains the route past any wrong refusal.
2. **Rollback**: revert the squash commit; `cwf-manage update` in other installs.
3. **Analysis**: compare the refused or passed range with its seal chain.

## Success Criteria
- [x] Merge prepared on the task branch; the merge itself is the owner's act
- [ ] Other installs updated (after the owner releases)
- [x] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Rollout prepared: one squash commit for the owner to merge. Other installs follow on
update and a new session; nothing needs a settings merge.

## Lessons Learned
None.
