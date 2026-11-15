# Release prep for v2.0 - Maintenance
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: 94be5fc650e99862b37491341f63b899be53e1af

## Goal
Define ongoing maintenance, monitoring, and support requirements for Release prep for v2.0.

## Monitoring Requirements
- **Integrity**: `cwf-manage validate` in each install. A v2.0 task appears as a reported line naming the remedy, not a violation.
- **Error signal**: an exit 66 on a task that is not v2.0, or a v2.0 task read without refusal. Both come from the owner's use; there is no automated alerting.

## Maintenance Tasks
### Scheduled by release
- **Next release**: remove the Task 306 old-name aliases. Backlog: "Remove the Task 306 old-name aliases at the next minor release". The owner kept them for one more release past v2.0.x, so that entry's timing now reads as the release after this one.
- **v2.1 format**: still deprecated and read. Its removal is a later task, sized like this one; `migrate-v2.1-to-v2.2` stays until then.
- **`.gitignore:24`**: backlog "Revisit the .gitignore line for .cig/migration-backup".

### Preventive
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`): `CWF::WorkflowFiles::V20` stays on purpose. TaskLayout and phase-set history read it to recognise v2.0 tasks, so it is not dead code.

## Incident Response
### Common Issues
- **A v2.0 task blocks work** (exit 66, message names v1.1.307). Resolution, as the message says: keep it as history, read it with CwF v1.1.307, or `git rm -r` its directory.
- **Inference returns `uncorrelated` on a v2.0 branch.** This is intended (f- deviation 7). Name the task explicitly, or check out a v2.1/v2.2 task's branch.
- **A v2.0 subtask under a v2.2 parent**: the parent works; the child refuses. Remove or keep the child as history.

### Escalation
Single developer: open a bugfix task here with the failing shape as a `t/unsupported-layout.t` fixture.

## Success Criteria
- [ ] No false refusals reported after the owner's Stage 1 upgrades
- [ ] Alias removal scheduled for the release after v2.0.x

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Maintenance needs no new tooling: the refusal message carries its own remedy, and `validate` reports v2.0 tasks. Follow-ups are tracked in two backlog entries (alias removal; `.gitignore` line).

## Lessons Learned
*To be captured during retrospective*
