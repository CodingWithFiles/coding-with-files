# Review vendored CwF trees by manifest match - Rollout
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: 091ee5da1d156d392b29aaad097e9384c9e179e5

## Goal
Ship the `derived-upstream` set-aside in the next CwF release, so an adopter's upgrade laydown no longer breaches the changeset review cap and needs no path exclusion.

## Deployment Strategy
### Release Type
- **Strategy**: one tagged release, taken up by each adopter on their own upgrade. CwF has no server and no fleet, so canary or blue-green do not apply.
- **Rationale**: the change only removes lines from a review when a check against a kept release commit passes. Any failed check gives the review it gives today, so an adopter who has not upgraded, or whose upgrade was made by a pre-309 installer, sees no change.
- **Rollback Plan**: below.

### Pre-Deployment Checklist
- [x] Code review completed: f- three rounds, all findings resolved; g- two lenses, no findings
- [x] All tests passing: `prove -rQ t/` 178 files, 3,694 tests (g-)
- [x] Security review: no open findings; the forged-orphan residual is stated in `security-review.md` and `INSTALL.md`, and measured by TC-9
- [x] Performance: 12 git calls on a 215-file laydown (NFR1)
- [x] Documentation: `security-review.md` (every cause and note token, with remedies), glossary, `INSTALL.md`
- [x] `cwf-manage validate` OK; `Upstream.pm` registered in `script-hashes.json`
- [ ] Squash to main, tag and GitHub release: the maintainer's actions, not the model's

## Rollout Plan
### Stage 1: This repo
- **Scope**: this repo's own tasks, from the squash on. Here `.cwf/` is source, not vendored, so there is no install record and every review takes the `record-absent` path, byte-identical to before (FR3 AC1).
- **Success Metrics**: no change to any review in this repo.

### Stage 2: First adopter upgrade
- **Scope**: the first sibling repo upgraded to the new tag.
- **What to look for**: the upgrade is made by the old release's `install.bash`, so it writes no keepalive ref. The first reviewed upgrade after the new tag therefore gives the full review (or a `commit-absent` note), as today. From then on, each upgrade made by the new installer is set aside.
- **Success Metrics**: on the second upgrade, the review prints the three `upstream-*` notes and stays under the cap with no `security.review.exclude` entry.

### Stage 3: All adopters
- **Scope**: every sibling repo, on its own schedule. Nothing to coordinate.

## Monitoring
### Key Metrics
- **Set aside**: the `# excluded … derived-upstream` lines and `upstream-*` notes in each upgrade review's `.out`.
- **Fallbacks**: any `upstream-unavailable <cause>` note on an upgrade made by the new installer. `commit-absent` or `release-unreadable` there means the keepalive ref was lost (gc after a manual ref delete, or a clone without `refs/cwf/*`).

### Alerting
- None automated. The review prints the cause token; the remedy for each is in `security-review.md`.

## Rollback Plan
### Triggers
- A set-aside of a file whose content differs from the named release (would be a security defect, not a usability one).
- Any review that runs short because of a classify error rather than falling back to a full review.

### Procedure
1. **Immediate**: there is no switch to turn the set-aside off (by design: no config key). An adopter who needs a full review now reviews the release's laydown by hand from the `.out`'s path list, or stays on the previous release. Deleting `refs/cwf/install/release` is not enough: the commit stays in the object store until gc.
2. **Rollback**: revert the task's squash commit on main and cut a new tag; adopters take it with `cwf-manage update`. The keepalive refs left behind are inert.
3. **Communication**: CHANGELOG entry for the reverting release.
4. **Analysis**: a task with the failing `.out` and the release commit as evidence.

## Success Criteria
- [ ] Squashed to main and tagged (maintainer)
- [ ] An adopter's second upgrade under the new release reviews within the cap with no path exclusion
- [ ] No set-aside of a file that differs from the release

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Nothing is deployed by this phase: merge, tag and release are the maintainer's, and pushes are on hold at the maintainer's request. Stage 1 is already evidenced by FR3 AC1 in g-.

## Lessons Learned
The feature only takes effect from the second upgrade after release, because the installer that writes the keepalive ref is the one being shipped. g-'s TC-14 measured that path, a pre-309 install upgraded by the new installer.
