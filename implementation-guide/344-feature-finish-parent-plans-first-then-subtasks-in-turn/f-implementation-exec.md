# Finish parent plans first, then subtasks in turn - Implementation Execution
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Before any change
- **Actual**: the gate let in all 375 task directories of this repository. The output was kept.

### Step 2: The gate
- **Actual**: `planned_subtasks`, `_branch_nums`, the two new kinds of item, the separate message block and
  `out_of_order`, as planned.
- **Deviations**: the code was written before its tests, not after. The new tests found one defect, in Step 4.

### Step 3: Creation
- **Actual**: as planned: exit 5 without a reason; with one, a warning and the line in `a-`.
- **Deviations**: the shared fixture (`close_planning`) marks a parent's planning phases Skipped, which counts
  as closed, in place of real commits. It is enough for the four existing creation tests, which are about
  other rules. The new test closes a planning by real commits and seals.

### Step 4: The next step
- **Actual**: as planned.
- **Deviations**: `CWF::Seal` changed too. After a subtask's squash, `control` said "Finished but not yet
  committed": the squash was recognised only for a top-level directory, so no subtask's was. The reading
  of a closed phase now names the task's own directory. The check of where a review starts passes no
  directory and is as strict as before.

### Step 5: Template, skills and docs
- **Actual**: the template section, the guide's section, the links, and the shared line in nine skills.
- **Deviations**: `phases/implementation-planning.md` named `/cwf-implementation-exec` as the step after `d-`; it
  now names the testing plan. `/cwf-new-task` now points to `/cwf-new-subtask` for a subtask.
- **AC1's search**: `grep -rniE` over `.claude/skills`, `.claude/rules`, `.cwf/docs`, `.cwf/templates`,
  `COMMANDS.md`, `README.md`, `INSTALL.md`, `DESIGN.md` and `CLAUDE.md` for
  `(creat|decompos|split|break|parallel|concurren|simultan)…subtask`, `subtask…(first|parallel|concurren|simultan)`
  and `parallel (work|progress)`, and over `.cwf/scripts`, `.cwf/lib`, `.githooks` and `.claude/agents` for
  printed messages. No mention goes against the order. Each file that suggests a subtask while the parent
  is being planned links to the rule.

### Step 6: Validation
- **Actual**: hashes refreshed after checking that each file's recorded hash matched its committed copy;
  `cwf-manage validate` OK. The gate's answers for the 375 directories are identical to Step 1's. Full suite:
  206 files, 4366 tests, pass.
- **Deviations**: the new cases are in one new file, `t/planned-subtasks.t`, and not spread over the existing
  ones, because most of them cross the gate, `control` and creation.

### Size
550 production lines changed in the first round's changeset, against 330 expected. The code is most of
the overshoot: the wording of each cause and the documentation of the gate were not counted in the estimate.

### After the first review round
Eleven findings, all applied; none from the security or privacy reviewer. The important one: a forgotten
closing fence above the list was closed by a later code block, so the list read as absent and the gate
opened. Any fenced heading with no real section is now damaged. A checkpoints branch alone now counts as
the subtask's branch. `c-`, `d-` and `e-` were changed to match.

### After the second review round
Four minor findings, about two stale sentences in `c-` and one row of the Markdown reader's reference. The phase closes on
them; the fixes are made in g-'s work, whose review sees them.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Step Results.

## Lessons Learned
The test for a forgotten fence had no block after it, so it missed the way the shipped template closes one. Build such a test from the real template.
