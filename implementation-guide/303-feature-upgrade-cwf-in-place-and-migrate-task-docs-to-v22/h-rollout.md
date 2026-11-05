# Upgrade CwF in place and migrate task docs to v2.2 - Rollout
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 669804802637800d36daa5d34b13152faeb1e995

## Goal
Define deployment strategy and rollout plan for Upgrade CwF in place and migrate task docs to v2.2.

## Deployment Strategy
### Release Type
- **Strategy**: git. 303.1–303.5 are fast-forwarded into this branch; the owner merges
  303 to main after its retrospective. No service is deployed.
- **Rationale**: the change is to this repository's phase files and to the migration and
  closure gate it exercised. Other installs get the code with the next release and run the
  migration on their own phase files.
- **Rollback Plan**: revert the squash commit on main; the owner also holds a backup of
  the repository.

### Pre-Deployment Checklist
- [x] Code review: subtask f-/g- rounds; 303 g- closed on the owner's waiver of its
  latest round (303.5)
- [x] All tests passing: `prove -rQ t/` 3562 tests PASS at `6698048`
- [x] `cwf-manage validate` OK; one permission drift (`security-review-changeset` 0700
  over recorded 0500) clamped with `fix-security` before g-; no sha256 drift
- [x] Every phase file reads v2.2: 300 top-level, 27 subtasks, 0 not v2.2 (g- TC-13)
- [x] Hand changes recorded in `hand-changes.md`
- [x] Migration defects fixed in a subtask or recorded in BACKLOG.md

## Rollout Plan
### Phase 1: This repository
- **Scope**: every task opened or resumed after the merge runs under v2.2 rules only
- **Success Metrics**: `validate` OK with no deprecation count; closure gates on the
  latest round chain

### Phase 2: Sibling CwF installs
- **Scope**: each install upgrades, then runs the migration (all are v2.1, some v2.0)
- **Success Metrics**: migration exits 0; held phase files listed for hand fixes, as here

## Monitoring
### Key Metrics
- **Errors**: `validate` violations; closure refusals that name no real defect
  (`end-ambiguous` was one, fixed by 303.5)

### Alerting
- None automated; a refusal or validate violation surfaces in the session that hits it

## Rollback Plan
### Triggers
- The migration corrupts or misreads a phase file in another install
- The closure gate refuses a phase whose latest round is clean
- Any sha256 violation

### Procedure
1. Stop and surface the failure to the owner
2. Revert the squash commit on main, or restore the install's phase files from git
3. Record the defect in BACKLOG.md and fix it in a task

## Success Criteria
- [x] Every phase file v2.2; validate OK; suite PASS
- [ ] Owner merge to main (owner step, after j-)

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Ready for the owner's merge; nothing deployed beyond this branch.

## Lessons Learned
See j-retrospective.md.
