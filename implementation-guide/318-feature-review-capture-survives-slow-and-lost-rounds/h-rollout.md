# review capture survives slow and lost rounds - Rollout
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: 17e7bdca4f39ff5802032a0aa86a4c910ecd68b1

## Goal
Ship review capture that keeps a slow round's verdict and never shows one round's
verdict or summary as another's.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main.
- **Rationale**: nothing here is a runtime service. The capture hooks, the preserve
  helper and the closure gate change together; rounds opened after merge use them.
  Closure verdicts on the phase files of Tasks 310–317 are unchanged (AC3), so
  existing records need no migration.
- **Rollback Plan**: revert the squash commit. Rounds recorded in the meantime keep
  their reports and records; the reverted gate reads them as before 318.

### Pre-Deployment Checklist
- [x] Code review: f- four rounds (owner re-reviewed round 3, waived round 4); g- two
  rounds, nothing open on security or privacy
- [x] `prove -rQ -j16 t/` green (192 files, 4016 tests)
- [x] AC1 (new tests fail on pre-318 code) and AC3 (equal closure verdicts) measured
- [x] Docs and hashes refreshed; `cwf-manage validate` OK
- [x] Eleven backlog entries retired under 318; `backlog-manager validate --all` clean
- [x] Agents, skills and settings are installed by the owner; nothing for the agent
  to merge

## Rollout Plan
1. **Merge** (owner): squash the task to main. The f- checkpoint's stale message is
   replaced by the squash message.
2. **This repository**: the next task's review rounds run on the new code.
3. **Installed projects**: arrive on their next CwF upgrade.

## Monitoring
- Each round: any `held:` line from `review-report-preserve`, any `capture-absent`
  lens, and whether a late report enters its round through `--refresh`.
- Each closure: a refusal that names the wrong round, or a summary shown under
  another round's block.

## Rollback Plan
### Triggers
- A round that ran is recorded `capture-absent`, or a report is held and cannot be
  refreshed in.
- Closure accepts a round whose verdict came from another round.
### Procedure
1. Revert the squash commit on main.
2. Re-run the affected phase's round on the reverted code.
3. Record the cause in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to merge. The merge is an owner step after the task.

## Lessons Learned
None.
