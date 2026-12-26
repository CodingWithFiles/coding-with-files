# Finish parent plans first, then subtasks in turn - Plan
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Baseline Commit**: 346636163b40ec1d1e1e05d1658003a689d97741
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make CwF steer every decomposed task through one order: the parent's planning phases, then its
subtasks one at a time, then the parent's exec phases.

**Why (intent):** The parent's plans set what each subtask covers, so a subtask created earlier is
planned against a parent that has no plans yet (Task 323). CwF does not properly support
concurrent tasks, so overlapping subtasks are unsafe. And a parent's exec that starts before all
its planned subtasks exist and are finished works on an incomplete base: in Task 302 the subtask
gate let that through, and only the owner noticed. CwF's shipped guidance currently says the
opposite: it presents decomposition as a way to work in parallel, and offers subtask creation
straight after `a-`.

**Explicit request:** "setting a very strong guideline for the workflow for sub tasks; i.e. in the
absence of a very strong benefit then sub task should be created after all the planning stages for
the parent task, they should be done serially (because CwF doesn't properly support concurrent
tasks at the moment), and once all the subtasks have been finished only then should the parent
exec phases be started." The owner then agreed to a proposal of four parts, "with the check
included":
1. one rule in the decomposition guide, which the skills link to;
2. a fix for the guidance that contradicts it;
3. a check in code: `d-` lists the planned subtasks, and the gate and `control` refuse the
   parent's exec until all of them are finished (this closes the backlog entry "Subtask gate
   passes vacuously before planned subtasks exist");
4. an exception that needs a reason: creating a subtask early warns and asks for a recorded
   reason, and does not refuse.

**Useful?** Yes. It costs a rule to maintain and a check on each parent's exec entry. The alternative
is the present state: the order lives only in the owner's head, and the owner had to step in to
correct it in Tasks 302 and 323.
- "a very strong guideline for the workflow for sub tasks": costs one section of guidance. Without
  it, each agent follows the present text, which says the opposite.
- "in the absence of a very strong benefit": costs a warning and a reason at creation. Without it
  the rule either blocks legitimate cases (a discovery the parent's design depends on) or is
  ignored silently.
- "created after all the planning stages for the parent task": costs nothing beyond the rule;
  it moves work already done.
- "done serially": already enforced by the task stack; the cost is only saying so.
- "only then should the parent exec phases be started": costs a record of the planned subtasks
  and a check. Prose alone has already failed here (Task 302).

**Existing code touched:** the subtask gate (`.cwf/lib/CWF/SubtaskGate.pm`) and its callers
(`workflow-manager gate` and `control`), the subtask creation path (`/cwf-new-subtask`,
`task-workflow create`), the decomposition guide, the phase docs and skills that offer subtasks,
and probably the `d-` template.

## Success Criteria
- [x] A reader of any shipped skill or doc that mentions creating subtasks is told, or linked to, the
      same order, and none suggests parallel subtasks or creating them before the parent's planning
      is finished
- [x] A parent cannot enter its exec phases while any subtask it planned is absent or unfinished, and
      the refusal names those subtasks
- [x] Once a parent's planning is finished, and after each of its subtasks ends, the user is told the
      right next step: the next planned subtask, or the parent's exec when none is left
- [x] Creating a subtask before the parent's planning is finished is possible, but only with a warning
      and a reason that stays in the task's record
- [x] A task that plans no subtasks, and any task finished or under way before this change, behaves as
      it did before

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.4 h
- e Testing plan: 0.1 h · f Implementation: 0.7 h · g Testing: 0.3 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.2 h · **Total**: 2.7 h
**Complexity**: Medium
**Dependencies**: none outside this repository

## Major Milestones
1. **Order stated once**: the rule exists in one place, and nothing shipped contradicts it
2. **Exec entry covers planned subtasks**: the gap Task 302 found is closed and tested
3. **Early creation leaves a reason**: the exception works and is visible afterwards

## Risk Assessment
### High Priority Risks
- **The check blocks tasks it should not**: a parent already under way, or one with no planned
  subtasks, is refused its exec
  - **Mitigation**: a task with no recorded plan behaves as today; test against the existing parents in
    this repository
- **The record is missing or misread, and the gate opens**: the same silent pass as today, now
  trusted more
  - **Mitigation**: a record that is present but cannot be read refuses; test each damaged form

### Medium Priority Risks
- **The plan changes after `d-`**: a planned subtask is dropped, split or added, and the gate holds the
  parent for one that will never exist
  - **Mitigation**: decide in design how the planned set is changed, and say it in the refusal
- **More guidance text for little gain**: the rule is restated in many skills
  - **Mitigation**: one statement, short links; count the lines added and removed

## Dependencies
- None external. The backlog entry "Subtask gate passes vacuously before planned subtasks exist"
  is retired by this task.

## Constraints
- The exception warns; it must not refuse. The owner keeps the last word on when a subtask is worth
  creating early
- Deterministic steps are done by code, not by the agent reading prose
- Subtasks may still be created during the parent's exec, when implementation shows the need; this must
  not deadlock the parent
- Core Perl only; no change to the workflow file format version

## Open Decisions
- How is the planned subtask set recorded in `d-`, so that code reads it reliably and a person can
  edit it?
- How does a parent state that it plans no subtasks: is silence enough, or must it be said?
- How does a planned subtask match a created one: by number, or by number and description?
- How is the planned set changed after `d-` is closed (a subtask dropped, split or added)?
- What counts as "the parent's planning is finished" for each task type, given that types have different
  phase sets, and for a parent that is itself a subtask?
- Where is the reason for an early subtask recorded: in the parent, in the subtask, or both?
- Who gives that reason: the agent, or only the owner?
- Is a subtask created during the parent's exec an exception that needs a reason, or normal?
- What happens to the People and Independence decomposition signals, which argue for parallel work?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, a few active hours
- [ ] **People**: no
- [x] **Complexity**: guidance, the gate, and subtask creation are three concerns, though small
- [ ] **Risk**: no part needs isolation; the gate change is small and tested in place
- [ ] **Independence**: no; the guidance describes what the check and the exception do

One signal: no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 344
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria are met; see the retrospective.

## Lessons Learned
The request named a guideline. Asking what would enforce it brought in the open backlog entry, and the check became most of the work.
