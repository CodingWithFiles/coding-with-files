# Drop inert Write deny rules for run records - Rollout
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
- **Template Version**: 2.2

## Goal
Deliver the Edit-only run-record denies to this repo and to every CwF install.

## Deployment Strategy
### Release Type
- **Strategy**: Single release; no staging. CwF has no server and no gradual channel.
- **Rationale**: each install takes the change when its owner updates CwF. `cwf-manage`
  and `install.bash` already run the settings merge, so there is no extra upgrade step:
  the merge removes the six retired entries from the install's `.claude/settings.json`.
- **Rollback Plan**: see below.

### Pre-Deployment Checklist
- [x] Code review completed (f- two rounds, g- one round; last round of each clean)
- [x] All tests passing (193 files, 3905 tests)
- [x] Security review clean; Write tool still refused (g- TC-9)
- [x] Documentation updated (`security-review.md`)
- [x] Hashes refreshed; `cwf-manage validate`: OK

## Rollout Plan
1. **This repo**: done on the task branch. The owner ran the merge and restarted; the
   warnings are gone (g- TC-8).
2. **Release**: the owner's acts, after the retrospective.
3. **Other installs**: at their next CwF update. A restart of Claude Code shows the result.

## Monitoring
- "Deny rule Write(...) never matches" for a run-record path after an update means the
  merge did not run, or the entry is in a settings file the merge does not own (user
  settings or `settings.local.json`).

## Rollback Plan
### Triggers
- A Claude Code version where an `Edit(...)` deny no longer refuses the Write tool.

### Procedure
1. Revert the task's commit and re-run the settings merge: the earlier generator writes the
   `Write(...)` forms again.
2. Restart Claude Code.

## Success Criteria
- [x] No run-record warnings in this repo after the merge and restart
- [x] Run-record paths still refused
- [x] No extra upgrade step for installs

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Live in this repo on the task branch. Other installs get it through their normal update.

## Lessons Learned
Because updates already run the settings merge, a change to generated settings reaches
installs with no upgrade step.
