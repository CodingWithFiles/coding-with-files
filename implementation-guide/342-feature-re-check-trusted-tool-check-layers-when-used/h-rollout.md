# Re-check trusted tool-check layers when used - Rollout
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for Re-check trusted tool-check layers when used.

## Deployment Strategy
- **Strategy**: with the next CwF release, by `cwf-manage update`. No setting switches it on.
- **Rationale**: a hook script is read again at each call, so an updated project has it at once,
  with no new session and no change to its hook registration.

### What changes for a user
- A layer file that its group or others can write to, or that another account owns, no longer
  counts. While it is a trusted `agent-scope` layer, CwF's own subagents cannot run Bash.
- The same holds for a trusted `agent-scope` layer that is damaged. Before, it left them unbounded.
- `tool-check-seed on`, `off` and `seed` refuse such a file. `off` used to overwrite a broken one.
- Rules in the user's own layers are judged before the repository's.
- `--check` has new messages. `LOAD ERROR` and `TRUSTED LAYER DROPPED` are gone.

Who meets this without an attack: a user with umask `0002` who made a layer by hand, and a container
whose user does not own the mounted file. Both are in `tool-check-rules.md`, with the repair.

### Pre-Deployment Checklist
- [x] Code review completed: two rounds in f-, two in g-, the last one clean
- [x] All tests passing
- [x] `cwf-manage validate` reports no violation
- [x] Time limits measured on the real hook
- [x] Documentation updated
- [x] This repository has run the changed hook since the first edit

## Rollout Plan
1. The owner fast-forwards `main`. This repository's host is then covered; its one layer file is
   already private.
2. The release that follows carries it to other projects. The backlog entry blocked that release.

## Monitoring
None is automatic. `pretooluse-bash-tool-check --check` shows the state of each layer and exits
non-zero when one cannot be used. A user of an affected host sees CwF's reviewers report that they
could not run a check, with the layer and its state named.

## Rollback Plan
- **Trigger**: subagents denied on a host whose layer files are sound, or the hook slower than its
  limit on ordinary calls.
- **For one project, at once**: `"activation": "observe"` in the project-local `agent-scope` layer.
- **For everyone**: revert the task's one commit on `main`. It changes no stored data and no file
  format.

## Success Criteria
- [x] Deployment path and its effect on users stated
- [x] Rollback stated
- [x] The two hosts that meet it without an attack are documented

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The changed hook ran on this repository throughout f- and g-, the review rounds included.

## Lessons Learned
The change reaches a host with the update itself, so what users will notice had to be written before the release.
