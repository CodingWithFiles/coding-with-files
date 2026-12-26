---
name: cwf-task-plan
description: Guide user through planning phase
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
---

## Scope & Boundaries

**This step**: Complete a-task-plan.md with goals, success criteria, milestones, risks, and decomposition check.
**Not this step**: Requirements gathering, design, implementation, testing, or deployment.
**If blocked or finished**: Call `.cwf/scripts/command-helpers/workflow-manager control --current-phase=a-task-plan --task-num=<task-num>` to determine next action.

## Context

**Task arguments**: {arguments}
**Current task/workflow**: Run `.cwf/scripts/command-helpers/task-context-inference` using the Bash tool.

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Steps 1-4 (Preamble)**: Read `.cwf/docs/skills/workflow-preamble.md` and follow Steps 1-4 (argument parsing, task resolution, parent context, LLM decision).

**Step 5**: Read `.cwf/docs/workflow/phases/planning.md` for detailed planning phase guidance.

**Step 6 (Execute)**:
- Open a-task-plan.md
- **Focus on**: Goals, success criteria, milestones, risks, decomposition signals
- **Avoid**: Implementation details, code specifics, detailed design decisions
- Key questions: Does the goal capture **both** the "why" and the user's explicit request (every named deliverable, verbatim)? 3-5 measurable success criteria? Major milestones? Top 3-5 risks? Dependencies? Constraints?

**Step 7**: Check decomposition signals (5 universal signals). See `.cwf/docs/workflow/decomposition-guide.md`. If 2+ triggered, strongly recommend subtasks.

**Step 8**: Checkpoint commit. See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `a-task-plan.md`

**Step 9 (Next Steps)**:
- **Primary**: Run the skill `workflow-manager control` names (`Next phase: …`) with `<task-num>`, or do as its `Next subtask: …` line says; if it names none, report its line to the user — do not guess a successor
- **Alt**: If decomposition triggered, go on planning, and list the subtasks in `d-implementation-plan.md`: [parent first, then subtasks in turn](../../../.cwf/docs/workflow/decomposition-guide.md#parent-first-then-subtasks-in-turn)
- **Alt**: Request clarification if planning reveals missing context
- **Alt**: Recommend spike if risks too high

## Success Criteria
- [ ] Planning file opened and updated
- [ ] Goal records **both** the "why" and the user's explicit request faithfully — every named deliverable preserved verbatim, no lossy paraphrase ("none stated" if none)
- [ ] Goals, success criteria, and milestones defined
- [ ] Any scope change (narrowing **or** widening) or goal/why tension surfaced to the owner as a decision — not resolved silently
- [ ] Risks identified with mitigation strategies
- [ ] Open decisions captured — every open surface/mechanism/constraint choice is named as a question, or an explicit "None open — <justification>" is given (not a bare token)
- [ ] Success criteria are outcome-shaped — none is named after a not-yet-chosen mechanism (see `planning.md`)
- [ ] Decomposition check completed
- [ ] Next steps suggested with clear reasoning
