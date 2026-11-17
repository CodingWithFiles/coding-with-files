# Review vendored CwF trees by manifest match - Maintenance
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: 091ee5da1d156d392b29aaad097e9384c9e179e5

## Goal
Keep the `derived-upstream` set-aside correct as git, the install layout and the release scheme change.

## Monitoring Requirements
### System Health
- `t/upstream-classify.t`, `t/upstream-pins.t` and `t/install-bash-read-tree.t` in every `prove -rQ t/` run. The pins fail when a path set or the cause vocabulary changes without the docs.

### Application Metrics
- Per upgrade review: the `upstream-*` notes, or the `upstream-unavailable <cause>` note, in the `.out`.

### Alerting Rules
- None automated. A cause token is printed per review, and `security-review.md` gives its remedy.

## Maintenance Tasks
### Regular Maintenance Schedule
- None scheduled. The items below are triggered by a change, not by time.

### Preventive Maintenance
- **A new path that gives code execution or config** (a hook dir, a settings file, a new install record): add it to the never-set-aside set in `CWF::Upstream`, with its pin. A path missing there is set aside when it matches the release, so a planted release could carry it.
- **Release tag scheme changes**: `ref_ok` accepts only `v<n>.<n>.<n>`. A new scheme means the `upstream-ref` note is omitted, not wrong: safe, but update it.
- **git 2.44 or later on the test host**: `--no-lazy-fetch` is then accepted, so TC-11(b) takes the set-aside path instead of the silent full review recorded in g-. Re-read that test's expectation when the host git moves.
- **Install layout changes** (`install.bash` stops writing `refs/cwf/install/release`, or `.cwf/version` changes shape): the set-aside stops, falling back to a full review. `t/install-bash-read-tree.t` covers the ref.

## Incident Response
### Common Issues
| Cause | Meaning | Resolution |
|---|---|---|
| `record-absent` | no `.cwf/version` at the window's end (this repo, or not an install) | none needed |
| `commit-absent` | the named release commit is not in the object store | first upgrade from a pre-309 installer, or the keepalive ref was lost; the next upgrade by the new installer restores it |
| `release-in-history` | the named commit is an ancestor of HEAD | a hand-made or edited "release"; review in full |
| `partial-clone` | the repo is a partial clone | full review; by design, to avoid a fetch |
| `git-failed-<step>` | a git call failed | rerun; investigate the named step |

### Troubleshooting Guide
- Run the helper and read the `# note` and `# excluded` lines in its `.out`. `security-review.md` lists every cause with its remedy.

### Escalation Procedures
- A file set aside whose content differs from the named release is a security defect: open a task at once and treat it as a security finding.

## Performance Optimisation
### Optimisation Areas
- None needed: 12 git calls on a 215-file laydown (g-).

### Scaling Strategy
- Measured, not modelled: 12 calls on 215 paths (g-, NFR1). Re-measure if a laydown review becomes slow.

## Documentation
### Runbooks
- `.cwf/docs/skills/security-review.md`: causes, notes, remedies, the stated residual.
- `INSTALL.md`: what the review trusts after an upgrade.

### Knowledge Base
- Glossary entry `derived-upstream`.

## Owner revisit point
The maintainer chose to keep `cwf-manage` and `CWF::Validate::Security` independent of `CWF::Upstream` "for now and see how we get on". Revisit when a second consumer of the install record appears, or when the two parsers of `.cwf/version` disagree.

## Success Criteria
- [x] Monitoring through the test suite and per-review notes
- [x] Change-triggered maintenance items listed
- [x] Every cause documented with a resolution

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Nothing to run in this phase; the items above are triggered by future change.

## Lessons Learned
Every maintenance item here is change-triggered; a time-based schedule would have been filler.
