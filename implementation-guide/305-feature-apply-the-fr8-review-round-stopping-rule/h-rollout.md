# Apply the FR8 review-round stopping rule - Rollout
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: 418f961b6f5932f1193c36828507d234e3ace826

## Goal
Define deployment strategy and rollout plan for Apply the FR8 review-round stopping rule.

## Deployment Strategy
### Release Type
- **Strategy**: git. The owner merges 305 to main after its retrospective. No service is
  deployed.
- **Rationale**: the rule lives in the review helpers, the closure gate and their docs.
  It applies to any v2.2 phase reviewed after the merge. v2.1 phases are unaffected
  (TC-14), so no phase file needs migrating. Other installs get it with the next release.
- **Rollback Plan**: revert the squash commit on main, then re-review through the owner
  route any phase an agent close ended (see Procedure). How the reverted gate reads an
  agent-close record is not tested.

### Pre-Deployment Checklist
- [x] Code review: f- closed by an agent close at round 7; g- round 2 clean
- [x] All tests passing: `prove -rQ t/` 3596 tests PASS (g-)
- [x] `cwf-manage validate` OK; no sha256 or permission drift
- [x] Security: no open security finding; every security-lens finding in f- went to the
  owner or was applied before the limit
- [x] Docs updated: glossary, `security-review.md`, `checkpoint-commit.md`,
  `plan-review.md`, `retrospective-extras.md` and the skill text; hashes refreshed
- [x] Live use: f- of this task is the first agent close (`AGENT-CLOSED (round
  72a414c8e6c9-1794476532; fixed unreviewed 0, dropped 1)`)

## Rollout Plan
### Phase 1: This repository
- **Scope**: every task started after the merge.
- **Success Metrics**: a phase at the round limit with only minor findings closes without
  an owner question; a security finding still reaches the owner.

### Phase 2: Sibling CwF installs
- **Scope**: on the next release; they run v2.1 phase files until they upgrade, so the
  rule does not act there until then.

## Monitoring
### Key Metrics
- Owner questions per task at the round limit, against the Task 304 baseline.
- Agent closes, with their `fixed unreviewed` and `dropped` counts, from the status walk.
- The FR14 inversion conditions, checked in i-.

### Alerting
- None automated. The retrospective's Step 6a reports every agent close by name.

## Rollback Plan
### Triggers
- A security finding closed without the owner.
- An agent close that a later round shows hid a defect of the important class.
- An FR14 inversion condition met (see i-).

### Procedure
1. Revert the squash commit on main.
2. Re-review any phase closed by an agent close since the merge, through the owner route.
3. Record the cause in BACKLOG.md.

## Success Criteria
- [x] Merge-ready: tests and validate green
- [ ] Owner merges to main
- [ ] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Merge-ready; the owner merges.

## Lessons Learned
None.
