# Objectives and tradeoffs assessment model - Rollout
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: 655f29bfbb23ee7d715fc49694902c42a0976a42

## Goal
Ship the objectives and trade-offs model with subtasks 312.1–312.4 as one squash on main.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit of this branch, merged to main by the owner. The
  four subtasks are already fast-forwarded in.
- **Rationale**: there is no runtime service. New tasks pick up the new standing-
  requirements block and the template slots from the pool. Tasks already in flight
  keep their own copies.
- **Rollback Plan**: revert the squash commit. No data or file format depends on it.
  Old `dropped` records still read as `declined`.

### Pre-Deployment Checklist
- [x] Code review: each subtask's f- and g- rounds closed; 312 g- Pass 2 had one
  best-practice finding, which was fixed, and the fix round was clean
- [x] `prove -rQ t/` green (180 files, 3793 tests)
- [x] Security: every round's security lens clean. `declined` is still refused for
  security findings by the helper and both gates
- [x] Phase docs, skills, agents and templates updated; hashes refreshed;
  `cwf-manage validate` OK
- [ ] Owner, optional: re-run `cwf-claude-settings-merge` so `cwf-exec-size` runs
  without a permission prompt (settings files are owner-only)

## Rollout Plan
- **This repo**: in effect once the squash reaches main. The first task created after
  that gets the new b- block and the d-/g-/j- slots.
- **Installed projects**: on their next CwF upgrade. Their existing tasks get
  `no comparison` tokens from `cwf-exec-size`, never a failure.

## Monitoring
- Reviewer `Grade:` lines and the `declined` flags in each round's `resolutions`.
- Each g-'s `### Size against plan` and each j-'s `### Overrides`.
- The 1.5 size factor is provisional (BACKLOG: "Revisit the 1.5 size-against-plan
  factor").

## Rollback Plan
### Triggers
- A security finding closes as `declined`, or a closure gate passes a round it
  should refuse.
- `--measure` changes the normal review run's output.
### Procedure
1. Revert the squash commit on main.
2. Record the cause in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ships as one squash with 312.1–312.4. Optional owner step: `cwf-claude-settings-merge`.

## Lessons Learned
None.
