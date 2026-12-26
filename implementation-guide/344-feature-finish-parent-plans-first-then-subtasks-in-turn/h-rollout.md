# Finish parent plans first, then subtasks in turn - Rollout
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Define how the parent-first order reaches CwF's users, and how it is undone.

## Deployment Strategy
- **Strategy**: with the next CwF release, by `cwf-manage update`. No setting switches it on.
- **Rationale**: scripts and docs are read at each use. A changed skill may need a new session to be seen.

### What changes for a user
- A new task's `d-` has a `## Planned Subtasks` section. It must be filled in, with `none` for most tasks:
  while it still holds the template's text, the task cannot enter `f-`.
- A parent that lists subtasks cannot enter its exec phases until each has ended and been merged.
- Creating a subtask before the parent's planning is closed, or beside another that is not finished, exits 5
  until a reason is given. `/cwf-new-subtask` says how.
- After a subtask's squash, `control` now says that the task is complete. Before, it asked for a commit
  that already existed.
- A task made before this change has no such section, and nothing holds it that did not hold it before.

### Pre-Deployment Checklist
- [x] Code review completed: two rounds in f-, one in g-, the last one clean
- [x] All tests passing
- [x] `cwf-manage validate` reports no violation
- [x] The gate's answers compared for every task directory of this repository: no difference
- [x] Documentation updated

## Rollout Plan
1. The owner fast-forwards `main`. This repository then uses it from its next task on.
2. The next release carries it to other projects.

## Monitoring
None is automatic. Signs to look for: `Out-of-order Reason` lines in new subtasks, which show how often the
order is left and why; and tasks stopped before `f-` because the section was not filled in.

## Rollback Plan
- **Trigger**: a parent held although its subtasks have ended, or its exec let in although one has not.
- **For one task, at once**: correct the list in its `d-`, by the route that the refusal prints. A section removed
  whole gives back the old rule.
- **For everyone**: revert the task's one commit on `main`. Sections already written are then plain text.

## Success Criteria
- [x] Deployment path and its effect on users stated
- [x] Rollback stated, for one task and for everyone

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
This task ran its own exec phases through the changed gate, with `none` in its `d-`.

## Lessons Learned
The section that every new plan must fill in is the one change that every user meets, so it comes first above.
