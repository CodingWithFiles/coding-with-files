# Stop cancelled tasks blocking task inference - Plan
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Baseline Commit**: 276401552df93f52d9e336dafb5b854d90e96489
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop cancelled tasks blocking task inference

**Why (intent):** In a project that uses CwF, the status line showed "no task" while the
owner was working on task 77: its branch was checked out and it was the only task on the
stack. Inference was inconclusive between 77 and 43.14.3, a cancelled stub holding only an
`a-task-plan.md`. A task nobody is working on was offered as the current one.
**Explicit request:** "we need to make a bugfix for this"; then, asked whether to cover
cancelled tasks only, or also let an agreeing branch and stack outrank the other signals:
"both parts;
`Any single signal that names an unrelated task makes the result inconclusive,`; and yes,
we want this behaviour, otherwise we wouldn't pick up on bugs / history artefacts without
this."
**Useful?** Yes: "no task" while a task is plainly active makes the status line useless,
and the planning-write guard reads the same result. The alternative is to delete or finish
old stubs by hand in every project.
- "both parts": the first, cancelled tasks, is this task. The second fell away: the same
  reply keeps the agreement rule, and the owner later chose that a never-started stub must
  still give inconclusive, because that points at a problem.
- "Any single signal that names an unrelated task makes the result inconclusive … we want
  this behaviour": costs nothing; the agreement rule is not touched.
**Existing code touched:** task inference (`.cwf/lib/CWF/TaskContextInference.pm`), and
possibly the completion measurements it reads (`state_done`, `state_achievable` in
`.cwf/lib/CWF/TaskState.pm`), with their tests and `script-hashes.json` entries.

**Amended in b-:** this plan first read "both parts" as cancelled tasks and never-started
stubs. Asked directly, the owner kept stubs as a reason for inconclusive, so the task covers
cancelled tasks only (b-, "Owner decisions").

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The reported case is reproduced by a test that fails before the fix: a task between
      phases on its own branch and stack, beside a cancelled stub, gives that task.
- [ ] A signal naming any other unrelated task, started or not, still makes the result
      inconclusive, and the result still names both tasks.
- [ ] Progress and completion figures shown for existing tasks are unchanged, or each change
      is listed and wanted.
- [ ] `prove -rQ t/` passes; `cwf-manage validate` is clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.4 h
**Complexity**: Medium
**Dependencies**: None

## Major Milestones
1. **Reproduced**: a failing test for the reported case.
2. **Fixed**: no heuristic signal offers a cancelled task; every other disagreement still shows.
3. **Confirmed**: the owner sees the right task in the status line of the affected project
   once that project has the fix.

## Risk Assessment
### High Priority Risks
- **Real disagreement hidden**: excluding too much would turn a genuine conflict into a
  confident answer, and the planning-write guard allows some writes only on a confident
  answer.
  - **Mitigation**: exclude only cancelled tasks; tests pin that a started or a never-started
    unrelated task still gives inconclusive.
- **Wrong layer changed**: the completion measurement is also read by the subtask gate and
  the status display. Changing it could let a parent close over an unfinished subtask.
  - **Mitigation**: settle the layer in c-; compare the gate and status output before and
    after over this repo's tasks.

### Medium Priority Risks
- **A cancelled phase is not a cancelled task**: one phase may be cancelled in a live task.
  - **Mitigation**: b- defines a cancelled task precisely; a test covers the mixed case.

## Dependencies
- The affected project gets the fix through its normal CwF update.

## Constraints
- Signals are combined exactly as today (owner's decision).
- Hash-tracked files refresh their `script-hashes.json` entries in the same commit.

## Open Decisions
- What makes a task cancelled: its a- phase alone, or every phase file it has?
- Should the change be made in inference only, or in the completion measurement it reads?
- Two started tasks between phases tie on progress, and the lower number wins. Is that a
  real disagreement to keep showing, or should a tie name no task?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The first, second and fourth success criteria are met, and the third: no progress or completion
figure changed. Milestone 3, the owner seeing the right task in the affected project, waits for
that project's CwF update.

## Lessons Learned
"Both parts" was read as two kinds of stub, and the owner meant something narrower. A quoted
answer that can be read two ways is worth one direct question before it goes in the goal.
