# Block releases with known security issues - Rollout
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for Block releases with known security issues.

## Deployment Strategy
It ships with the next release, with no stages. Installed projects get the hook and its part when they next run
`cwf-manage update`, and commit `.githooks/` as for the other hooks.

- **The release that ships this is held by it.** This repository has three medium issues open, so its next release waits until
  they are fixed
- What other projects notice: nothing until an entry records a security impact. After that, a release tag named
  `v<n>.<n>.<n>` is refused, or asks for a `yes`
- A security finding can no longer be deferred to an entry with no impact, and `retire` asks for `--fixed` or `--not-fixed` on
  an entry that has one
- An agent's `git push --no-verify` is denied. The owner's own terminal is not affected

### Pre-Deployment Checklist
- [x] The test cases and the suite pass
- [x] `cwf-manage validate` is OK, with the changed hashes refreshed
- [x] The owner pushed a refused and an accepted release tag to a scratch remote
- [ ] The three medium issues are fixed
- [ ] The owner merges, tags and releases

## Monitoring
See i-maintenance.md.

## Rollback Plan
### Triggers
- A push that publishes no release is refused or slowed
- A release goes out with a medium or high issue that the backlog recorded

### Procedure
Revert this task's commit. The ratings can stay: the version before this task was run on the rated `BACKLOG.md` and
`CHANGELOG.md`, and it validated them and rewrote the backlog with all 41 impacts kept. In an installed project, check after
the downgrade that `.githooks/pre-push.d/17-cwf-release` is gone, and remove it if not.

One release only: the owner can push the tag with `--no-verify`.

## Success Criteria
- [x] The change can be merged as it stands
- [x] It can be undone with one revert

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to merge. A release waits for the three medium issues; merging, tagging and releasing are the owner's.

## Lessons Learned
None.
