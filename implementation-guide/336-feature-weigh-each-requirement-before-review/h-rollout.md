# Weigh each requirement before review - Rollout
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Get the new wording to every project that uses CwF.

## Deployment Strategy
It ships with the next release. There is no code, setting or data to migrate, so there are no stages.
Installed projects get it when they next upgrade.

- A task whose requirements phase is still open gets the new step when the phase is next run from a
  session started after the upgrade. A closed requirements phase isn't touched
- What users notice: one question from the agent before the first review of a requirements plan, and a
  "Dropped" line under each requirement

### Pre-Deployment Checklist
- [x] All test cases pass, and so does the suite
- [x] `cwf-manage validate` is OK, with the three changed hashes refreshed
- [ ] The owner merges, tags and releases

## Monitoring
The first few tasks after this one are the check. See i-maintenance.md for what to look at.

## Rollback Plan
### Triggers
- The question costs the owner more time than the strikes save
- The "Dropped" lines are filled in by rote, with no requirement ever deleted or struck

### Procedure
Revert this task's commit. That restores the old wording and the matching hashes together. Plans
already written with the new lines stay valid, as no program reads them.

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
