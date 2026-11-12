---
name: cwf-design-plan
description: Guide user through design phase
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Agent
---

## Gotchas

1. **Execute every numbered step — do not skip**: Every step in the Workflow section is mandatory, including plan review via subagents. Agents tend to skip steps they judge as low-value (especially ones buried mid-list). Skipping creates rework, which is a form of task failure. If a step genuinely doesn't apply, explain why before skipping.
2. **Do not skip the plan review subagents (Step 8)**: The map/reduce review via 3 parallel Explore subagents catches phase-sequence errors, unchecked assumptions, and other plan defects before implementation. Skipping it has allowed these errors to ship. It is not optional.
3. **Measure twice, cut once — verify assumptions against the codebase**: Before committing to a plan, grep the codebase, read related files, and check memories for relevant prior context. Plans that assume a function, path, or pattern exists without checking tend to propose duplicate code, wrong imports, or non-existent dependencies. Read 2-3 similar existing implementations before designing a new one.

## Scope & Boundaries

**This step**: Complete c-design-plan.md with architecture decisions, component design, and interface specifications.
**Not this step**: Implementation, testing, or deployment.
**If blocked or finished**: Call `.cwf/scripts/command-helpers/workflow-manager control --current-step=c-design-plan --task-num=<task-num>` to determine next action.

## Context

**Task arguments**: {arguments}
**Current task/workflow**: Run `.cwf/scripts/command-helpers/task-context-inference` using the Bash tool.

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Steps 1-4 (Preamble)**: Read `.cwf/docs/skills/workflow-preamble.md` and follow Steps 1-4 (argument parsing, task resolution, parent context, LLM decision).

**Step 5**: Read `.cwf/docs/workflow/workflow-steps/design.md` for detailed design phase guidance.

**Step 6 (Execute)**:
- Open c-design-plan.md (v2.1) or c-design.md (v2.0) or design.md (v1.0)
- **Focus on**: Architecture decisions, component design, API contracts, data models, interface design
- **Avoid**: Detailed implementation code, specific test cases, deployment procedures
- Apply design priorities: Testability → Readability → Consistency → Simplicity → Reversibility — subordinate to the standing requirements `R1`–`R4` in the task's `b-requirements-plan.md`, which rank the outcome. See `.cwf/docs/workflow/workflow-steps/design.md`.

**Step 7**: Check decomposition signals. See `.cwf/docs/workflow/decomposition-guide.md`.

**Step 8**: Plan review. Read `.cwf/docs/skills/plan-review.md` and follow the plan review procedure for plan type `design`. Finish the plan before the round: in a v2.2 task an edit after it refuses closure (`post-round-change`) until a fix round re-reviews it.

**Step 8a — Resolve every finding, then follow `control` (v2.2 tasks; a v2.1 `c-` keeps no rounds and resolves none).** For each finding of a `findings` lens, judge whether it derives directly from a task requirement, and record one flag (the why goes in the report's `# Author Response` block):

```
.cwf/scripts/command-helpers/cwf-record-finding-resolution --task-num=<num> --phase=c --run-key=<run-key> --lens=<lens> --finding=<lens>-<n> --resolution=<applied|backlog|raised|dropped> [--backlog-uid=<UID>] [--security]
```

`--finding` is `<lens>-<n>`, the finding's number in its report — never the reviewer's own text.

`applied` — fix it, and the next round reviews it; `backlog` — create the `BACKLOG.md` entry first and pass its UID; `raised` — only an important, truly ambivalent finding ([flag](../../../.cwf/docs/glossary.md#flag)): the helper prints `ask-user`, so stop and ask the owner. Then run `workflow-manager control --current-step=c-design-plan --task-num=<num>` and do what its two lines say.

**At the round limit** ([round limit](../../../.cwf/docs/glossary.md#round-limit)) no further round opens. Flag every finding: `applied` then means fixed with no further round here, and the next reviewed phase reviews the fix. `dropped` is for a minor finding not worth fixing; write `- <lens>-<n>: dropped — <reason>` in its Author Response block first, or the helper refuses. Never drop an important or security finding, and never argue one down to minor to drop it: fix it. A finding you judge a security one that the reviewer did not mark gets `--security`. `control` then prints `continue` / `agent close: …` (commit the phase) or `ask-user` naming the owner condition. The owner answers only through the owner route (`cwf-record-code-review-disposition --waive|--re-review --round=<run-key> --file=…`), which prompts; never run it on your own judgement.
If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).

**Step 9**: Checkpoint commit. See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `c-design-plan.md`

**Step 10 (Next Steps)**:
- **Primary**: Run the skill `workflow-manager control` names (`Next workflow step: …`) with `<task-num>`; if it names none, report its line to the user — do not guess a successor
- **Alt**: Return to requirements if design reveals gaps
- **Alt**: Create spike/prototype if uncertainty is high

## Success Criteria
- [ ] Design file opened and updated
- [ ] Architecture choice documented with rationale and trade-offs
- [ ] Component overview with clear responsibilities
- [ ] Data flow documented
- [ ] Interface design specified
- [ ] Next steps suggested
