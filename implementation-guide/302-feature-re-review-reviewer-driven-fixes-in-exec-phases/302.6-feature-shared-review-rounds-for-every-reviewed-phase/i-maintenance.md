# Shared review rounds for every reviewed phase - Maintenance
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.2
- **Review Anchor**: d6280a17755f982608c636f383ff1b2939ff99ce

## Goal
Define ongoing maintenance, monitoring, and support requirements for Shared review rounds for every reviewed phase.

## Monitoring Requirements
- `cwf-manage validate`: `PhaseSetHistory` provenance violations, and the count of
  unmigrated v2.1 trees it reports (275 here until Task 303).
- The D13 deprecation notice on every v2.1 helper run: expected until a tree is
  migrated; a notice on a v2.2 tree is a defect.
- Round counts per phase against the configured limit: the review-convergence data
  (ten f- rounds in this task) feeds the limit's default.

## Maintenance Tasks
- **Task 303**: run the migration on this repository, after the owner decides on the
  78 held trees (g- TC-12).
- **v2.1 path removal**: once no supported install holds a v2.1 tree, remove the v2.1
  round path and the deprecation notice in one task.
- **Shared readers**: `TaskState`, `Common`, `WorkflowFiles` and `TaskPath` gained
  public helpers the migration and validate both use; a change to one changes both.
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using documented methodology.

## Incident Response
### Common Issues
- **Migration holds a tree**: its report names each item. A closure item is resolved
  under v2.1 or the tree is `--exclude`d; a reason does not resolve it.
- **`--write` stopped mid-run**: the tree's record says `State: writing`; run
  `--write` again before committing, which undoes and redoes it.
- **`modified-after-migration` / `not-committed`**: a migrated record differs from the
  commit that raised the tree to 2.2, or is staged or ignored. Restore it from that
  commit; never re-seal by hand.
- **Round limit reached**: the changeset helper exits 3; the owner waives the last
  round or re-reviews (`cwf-record-code-review-disposition`).

## Success Criteria
- [x] Archive ref `refs/archive/302.6-chore` removed (TC-9)
- [x] Monitoring named: validate provenance and the deprecation notice
- [x] Common issues documented with resolutions

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-9: `git update-ref -d refs/archive/302.6-chore 921e3f10ebf85202c628d8eb127e599c1127522b`
succeeded with the old-value guard; `git show-ref --verify` then reports it not a valid
ref. PASS.

## Lessons Learned
None new.
