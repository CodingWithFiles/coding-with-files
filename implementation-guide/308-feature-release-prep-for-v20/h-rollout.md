# Release prep for v2.0 - Rollout
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: b4d700df33cde1a8d3a5af124fa05ab01a7735a9

## Goal
Define deployment strategy and rollout plan for Release prep for v2.0.

## Deployment Strategy
### Release Type
- **Strategy**: Tagged release (major bump, v2.0.x), adopted per project by `cwf-manage update`. Each installed project upgrades when its owner chooses, so the rollout is canary by nature.
- **Rationale**: CwF is a single-developer tool installed into sibling repos. There is no shared service to stage; the unit of rollout is one project's upgrade.
- **Rollback Plan**: In an upgraded project, reinstall v1.1.307 (the last release that reads v2.0 phase files; `v1.1.307^{commit}` = `4c2e976c`). In this repo, the squashed task commit reverts as one unit.

### Pre-Deployment Checklist
- [x] Code review completed: f- three rounds (round 3 waived by the owner), g- two rounds (clean)
- [x] All tests passing: `prove -rQ t/` Files=176, Tests=3667, PASS (g-'s record says 3666; that predates the TC-1 subtest added in g-'s fix round)
- [x] Security review: no open security findings in f- or g-
- [x] Performance: none planned (NFR1)
- [x] Documentation updated: README, INSTALL, CLAUDE.md, CWF-PROJECT-SPEC and `.cwf/docs` (f- sweep plus g-'s seven fixes)
- [x] Monitoring: `cwf-manage validate` reports v2.0 tasks as a non-violation line naming the remedy
- [x] Rollback target exists: tag `v1.1.307` (AC12)

## Rollout Plan
### Stage 1: Limited Release
- **Scope**: The owner upgrades one or two CwF projects (sibling repos; sibling project E and sibling project B still hold v2.0 tasks) after tagging.
- **Duration**: Until each upgraded project has run `cwf-manage validate` and at least one phase skill.
- **Success Metrics**: v2.0 tasks are refused with exit 66 and the v1.1.307 message; v2.1/v2.2 tasks work; the `post-checkout` githook on a v2.0 branch prints the refusal rather than failing obscurely. This stage is the validation for TC-4's untested githook path.

### Stage 2: Gradual Rollout
- **Scope**: The remaining sibling installs, at the owner's pace.
- **Success Metrics**: As Stage 1.

### Stage 3: Full Release
- **Scope**: Every install on v2.0.x. The Task 306 old-name aliases stay for one more release.

## Monitoring
### Key Metrics
- **Errors**: unexpected exit 66 on a v2.1/v2.2 task (false refusal); a v2.0 task read without refusal; inference picking a v2.0 task.
- **Integrity**: `cwf-manage validate` clean after `cwf-manage update`.

### Alerting
None automated. The owner reports any failure seen in Stage 1 as a bugfix task.

## Rollback Plan
### Triggers
- A v2.1/v2.2 task refused as v2.0.
- An upgraded project's work blocked by the refusal with no workable remedy.

### Procedure
1. **Immediate**: stop upgrading further projects.
2. **Rollback**: reinstall v1.1.307 in the affected project.
3. **Analysis**: open a bugfix task here with the failing shape as a fixture.

## Success Criteria
- [ ] Owner's Stage 1 upgrade of one or two projects completes without issues
- [ ] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Rollout is owner-run after tagging, which stays human-only. Recorded here: the owner's real-world upgrade of one or two CwF projects is the rollout validation and covers the `post-checkout` githook gap from TC-4. Added the backlog entry "Revisit the .gitignore line for .cig/migration-backup" (owner: keep the line for now; it may become a migration stash point).

## Lessons Learned
*To be captured during retrospective*
