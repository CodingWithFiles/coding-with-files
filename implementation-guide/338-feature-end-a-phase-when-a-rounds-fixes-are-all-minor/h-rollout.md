# End a phase when a round's fixes are all minor - Rollout
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for End a phase when a round's fixes are all minor.

## Deployment Strategy
It ships with the next release. There is no setting or data to migrate, so there are no stages. Installed projects get it
when they next upgrade.

- A task in progress follows the new rule from its next review round. Closed phases are not touched
- What users notice: a phase often ends one review round sooner, and its small fixes are made after its commit, where the
  next phase's reviewers check them
- When a phase stays open, `control` and a refused commit now give the reason

### Pre-Deployment Checklist
- [x] All test cases pass, and so does the suite
- [x] `cwf-manage validate` is OK, with the changed hashes refreshed
- [x] A phase has closed early through the real commit hook, in a test
- [ ] The owner merges, tags and releases

## Monitoring
The next few tasks are the check. See i-maintenance.md for what to look at.

## Rollback Plan
### Triggers
- Later phases keep finding important defects in fixes that an early close left unreviewed
- `control` says to commit a phase and the commit is refused

### Procedure
Revert this task's commit. That restores the old rule and the matching hashes together. Finish any task in progress first:
under the old rule, a phase that closed early may read as having unresolved findings.

## Success Criteria
- [x] The change can be released as it stands
- [x] It can be undone with one revert


## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to release; the owner merges, tags and releases.

## Lessons Learned
None.
