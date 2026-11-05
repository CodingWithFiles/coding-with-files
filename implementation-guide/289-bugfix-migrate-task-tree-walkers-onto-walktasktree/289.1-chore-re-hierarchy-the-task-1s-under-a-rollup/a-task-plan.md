# re-hierarchy the task 1s under a rollup - Plan
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Baseline Commit**: c7cc87616d70acf99df4a8d4f4ee4221c92890c4
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
re-hierarchy the task 1s under a rollup

**Why (intent):** Task 289 makes a broken task tree, including two sibling task
directories with the same number, stop every CwF command. This repository has three
top-level task 1s. Until they move, the new check would stop every command here. So
this subtask runs first, and carries no code.

**Explicit request (owner, 2026-09-30):** "renumber the dup 1s as
1-chore-rollup/1.{1,2,3}. this way we keep our order and our structure; it's a
re-write of history (not a re-write of the task contents so to speak but a
re-hierarchy)". Order is chronological, by first commit:
- **1.1**: `1-feature-cig-commands-implementation` (2025-08-23);
- **1.2**: `1-bugfix-cig-command-permissions` (2025-08-24);
- **1.3**: `1-chore-documentation-updates-project-status` (2025-09-02).

Parent contract: Task 289 `b-requirements-plan.md` FR9 and AC9, and
`c-design-plan.md` D9.

## Success Criteria
- [ ] The three tasks sit at `1-chore-rollup/1.1-…`, `1.2-…` and `1.3-…`, and no
      two top-level task directories share a number.
- [ ] The moved tasks' contents are byte-identical to before the move.
- [ ] Each moved file's history is still reachable across the move.
- [ ] `1-chore-rollup` is a closed task that explains itself, and `/cwf-status` shows
      it with its three children.
- [ ] `cwf-manage validate` is `OK`, and the committed warning baseline hides the same
      kinds of known warning, under the new paths.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.2 h · c Design: n/a · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.3 h
**Complexity**: Low. There is no code; it is renames plus one new task, but it
touches shared history records.
**Dependencies**: `task-workflow create`, `cwf-set-status`,
`cwf-manage update-phase-baseline` (owner-run, TTY-guarded).

## Major Milestones
1. **Rollup exists**: `1-chore-rollup/` created and closed, explaining itself.
2. **Moved**: the three renames, alone in one commit.
3. **Baseline refreshed**: the owner runs `update-phase-baseline` on this branch.
4. **Verified**: `validate` is `OK`, the tree scan is clean, and `--follow` works.

## Risk Assessment
### High Priority Risks
- **A record keyed on the old paths goes stale unnoticed.**
  - **Mitigation**: the only live record is `phase-baseline.json`, whose 5 entries
    name the old paths (confirmed by a repo-wide search at planning). `validate`
    reports stale entries by name after the move, which a scratch-clone trial showed.
- **The move is recorded as delete-plus-add, losing history.**
  - **Mitigation**: the move commit holds renames only. The trial showed
    `git log --follow` reaching 2025-08-23 from the moved 1.1.

### Medium Priority Risks
- **Visibility of the moved tasks' off-set files drops.** Off-set phase files
  (`f-rollout.md` in 1.2, `g-maintenance.md` in 1.3) are reported only for top-level
  tasks. After the move, `--verbose` stops listing them. They were baselined, so a
  plain run is unchanged.
  - **Mitigation**: recorded as a BACKLOG entry (off-set check ignores subtasks), not
    fixed here.

## Dependencies
- Task 289's plans (a–e), committed at `c7cc8761`.

## Constraints
- No `.cwf/` changes.
- No commit to the parent branch while this subtask is open.
- Contents of the moved tasks are not edited (owner: "not a re-write of the task
  contents"), except the line-2 `**Task**:` header of each `a-plan.md`, which records
  the task's number (owner decision at requirements review; see `b-` FR2).
- `update-phase-baseline` is run by the owner, inside this subtask.

## Open Decisions
None open. The owner fixed the target layout and order. The parent design fixed the
mechanism (D9), and the trial confirmed that no content edits are needed.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? No.

No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
