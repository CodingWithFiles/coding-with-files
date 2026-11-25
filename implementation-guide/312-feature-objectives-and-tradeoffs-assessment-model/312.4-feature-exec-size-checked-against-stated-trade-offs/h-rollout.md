# Exec size checked against stated trade-offs - Rollout
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 6d4e690e9ed369d8338d2b5d9a4b709333f82e72

## Goal
Ship the measure mode, `cwf-exec-size` and the g-/j- slots with the parent task 312.

## Deployment Strategy
### Release Type
- **Strategy**: one release with parent task 312. This subtask fast-forwards into 312's
  branch, and 312 reaches main as one squash.
- **Rationale**: nothing here is a runtime service. New tasks pick up the g-/j- slots
  from the template pool; tasks already in flight are unchanged.
- **Rollback Plan**: revert the squash commit. No data or file format depends on it.

### Pre-Deployment Checklist
- [x] Code review: f- three rounds, closed with no findings; g- two rounds, clean
- [x] `prove -rQ t/` green (180 files, 3793 tests)
- [x] Security: every round's security lens clean, the round-2 env regression fixed
- [x] NFR1 timed at 2000 lines (0.095 s)
- [x] Phase docs and templates updated; hashes refreshed; `cwf-manage validate` OK
- [ ] Owner, optional: re-run `cwf-claude-settings-merge` so `cwf-exec-size` runs
  without a permission prompt (settings files are owner-only)

## Rollout Plan
- **This repo**: in effect once 312 merges; the first task to use it is the next task
  that reaches g-.
- **Installed projects**: on their next CwF upgrade. Older tasks get `d- missing` or
  `f- not closed`, never a failure.

## Monitoring
- Each g-'s `### Size against plan` and each j-'s `### Overrides` are the record.
- Watch for `measurement failed: helper error`, which means the helper broke, and for
  `over` results with an unfilled reason slot.
- The 1.5 factor is provisional: retrospectives compare outcomes and revisit it.

## Rollback Plan
### Triggers
- `--measure` changes the normal review run's output, or `helper error` on a sound task.
### Procedure
1. Revert the squash commit on main.
2. Record the cause in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ships with 312 as one squash. Optional owner step: `cwf-claude-settings-merge`.

## Lessons Learned
None.
