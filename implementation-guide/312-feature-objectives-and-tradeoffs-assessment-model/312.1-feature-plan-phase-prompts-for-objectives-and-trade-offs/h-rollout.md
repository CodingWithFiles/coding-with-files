# Plan-phase prompts for objectives and trade-offs - Rollout
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 52a1059dee27e56f2b16ae603e0fc76e3cb527e3

## Goal
Get the new slots and prompts to new tasks in this repo and in installed projects.

## Deployment Strategy
### Release Type
- Ships with the parent 312 through the normal subtask fast-forward and the human-only
  merge and tag. No migration: the change reaches only tasks created after install, and
  existing phase files keep their old shape.
- Installed projects get it on their next `cwf-manage update`. The four phase docs are
  hash-recorded, so `validate` checks they arrived intact.

### Pre-Deployment Checklist
- [x] `prove -rQ t/` passes (g- TC-10)
- [x] `cwf-manage validate`: no sha256 or permission violation (g- TC-9)
- [x] A b- created from the new template passes `plan-mechanical-check` (g- TC-8)

## Rollout Plan
One stage. The first new task created after the merge (312.4, once its a- is written,
or the next top-level task) is the live check that the slots appear and get filled.

## Monitoring
### Key Metrics
- New tasks' a- to d- carry the slots, and authors fill them rather than leaving
  placeholders.
- 312.4's exec-size check can read d-'s `**Expected size**` value.

## Rollback Plan
### Triggers
- A slot breaks a helper's parse of a plan file, or `plan-mechanical-check` reports
  findings on a fresh b-.

### Procedure
- Revert the subtask's squash commit on the parent branch, and re-record the four
  phase-doc hashes in the same commit.

## Success Criteria
- [x] Pre-deployment checks pass
- [ ] Merged by the owner with 312

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to fast-forward into 312; no deployment step of its own.

## Lessons Learned
*To be captured during retrospective*
