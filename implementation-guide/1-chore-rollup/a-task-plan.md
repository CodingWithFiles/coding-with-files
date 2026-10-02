# rollup - Plan
**Task**: 1 (chore)

## Task Reference
- **Tracker ID**: internal-1
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/1-rollup
- **Baseline Commit**: 9996b6a5699b44891573f75ae3f60d64221ac17e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Hold the three early tasks that all used number 1, so the task tree has one task 1.

**Why (intent):** Task 289 makes a duplicate top-level number a broken tree, which
dies. Three tasks were numbered 1; renumbering them under one parent keeps their
history and makes the tree valid.
**Explicit request:** "renumber the dup 1s as 1-chore-rollup/1.{1,2,3}".

The moves, done by Task 289.1 (the branch named above is never created; the rollup
was created and closed on 289.1's branch):
- `1-feature-cig-commands-implementation` → `1.1-feature-cig-commands-implementation`
- `1-bugfix-cig-command-permissions` → `1.2-bugfix-cig-command-permissions`
- `1-chore-documentation-updates-project-status` →
  `1.3-chore-documentation-updates-project-status`

The rollup holds no work of its own, so b-, d-, e-, f-, g- and j- are Skipped.

## Success Criteria
- [x] The three tasks sit under `1-chore-rollup/` as 1.1, 1.2 and 1.3.
- [x] Each keeps its `git log --follow` history.
- [x] The rollup is closed, with no phase open.

## Original Estimate
**Effort** (active hours): a Planning: 0.1 h · all other phases n/a (Skipped) ·
**Total**: 0.1 h
**Complexity**: Low
**Dependencies**: Task 289.1

## Major Milestones
1. **Tasks moved**: the three renames, done by 289.1.
2. **Rollup closed**: this plan, committed with the rollup.

## Risk Assessment
### High Priority Risks
- None: the rollup has no work of its own.

### Medium Priority Risks
- **An open rollup fails `validate`**: its Branch field names a branch that is never
  checked out.
  - **Mitigation**: created and closed in one commit.

## Dependencies
- Task 289.1 (does the moves).

## Constraints
- No work of its own; history of the moved tasks must be kept.

## Open Decisions
None open — the layout was decided by the owner in Task 289.

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no (its children already exist)

## Status
**Status**: Finished
**Next Action**: None (rollup; later phases Skipped)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Created and closed in Task 289.1's third commit.

## Lessons Learned
*None: no work of its own*
