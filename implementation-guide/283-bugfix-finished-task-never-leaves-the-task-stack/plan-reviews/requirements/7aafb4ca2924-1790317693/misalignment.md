<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 283
     Plan revision: 7aafb4ca2924ffdcf1909a4e2c51b6e259ebe236   Run key: 7aafb4ca2924-1790317693
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 "finished" names no predicate: applied — "ended" is the j-retrospective status Finished or Cancelled, read through the existing status reader; the ending event is that status change (FR4).
- 2 conflict with the task-nesting metaphor: applied as an owner decision — Cancelled pops an abandoned or superseded task; the metaphor's restore row and "Returns are not guaranteed" join FR10.
- 3 doc set too narrow: applied — FR10 adds the new-task, new-subtask and delete-task skills, COMMANDS.md and decimal-hierarchical-numbering.md.

This is a misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/b-requirements-plan.md` (requirements, second round).

**Inputs.** I read the prior-round report; its marker names the misalignment lens. The worktree diff shows a full rewrite: the goal moved from a fix that only reads the stack to a strict call-stack rule enforced on every operation that writes it. The prior findings do not carry over as-is:
- Prior finding 1 (the module POD was left out of the doc fix) is applied, now as FR7.
- Prior finding 2 (pin "finished" to one predicate) was applied and then dropped in the rewrite, with no reason given. See finding 1 below.

The alignment set has `defects: 1` (central-template-pool, truncated applies-when). That entry does not apply here. I did not need the source-history artefacts.

**Checked and aligned:**
- **Stack identity.** Stack entries are exact dirnames resolved through the task resolver, never reduced to a number. That matches the glossary's task-path and `resolve_any`'s exact match.
- **NFR4.** "Do not echo a line that fails to resolve" matches `resolve_any`'s input-free reason contract (`.cwf/lib/CWF/TaskPath.pm:455-484`).
- **Stack rule.** The ancestor-chain rule fits `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`: parentage is derived from the number, and `get_parent`/`find_ancestors` already exist.
- **FR4.** It extends the existing topmost check in `task-workflow.d/delete:242-263`. NFR3 (one implementation of the rule) correctly implies that inline copy gets folded into the shared one.
- **Standing requirements** are verbatim. **Constraints** cover `hash-updates.md` and `perl.md`.

**Findings:**

1. **"Finished" again names no existing predicate. This is a regression of the applied prior finding.** The plan now says finished "means the task's retrospective has completed", and the Constraints mention "whatever the finished predicate inherits" without ever naming that predicate. CwF already has three different judgements that can disagree:
   - `CWF::TaskState::state_done` ≥ 100, the recency gate;
   - the j-file `**Status**: Finished` marker, read through `status_get`/`status_is_terminal`;
   - the `closure_refusal` gate.

   Nothing deterministic marks "retrospective completed" today: `/cwf-retrospective` is skill prose plus `cwf-set-status`. FR3's refusal ("not marked finished") and the stack rule's "finished task on top" check both depend on this. **Fix:** name the existing predicate the rule uses, and name the existing event FR3 hooks into, for example `TaskState::status_set` on the j-file, or `cwf-checkpoint-commit` for phase j. The alternative leaves design to invent a fourth definition.

2. **The plan does not cite the task-nesting system metaphor, and conflicts with the limits that metaphor states.** `.cwf/docs/system-metaphors/task-nesting.md` applies, because FR2 and FR3 are its call and return. Its "Where the metaphor breaks" section says returns are not guaranteed: a subtask can be abandoned, superseded or left Blocked while the parent carries on. It also warns against using the metaphor "to argue that CWF must behave like a CPU".

   Under FR2 and FR3, a Blocked or abandoned child on top stops the parent from creating another subtask and from finishing. The only exit is a manual pop, and FR5 frames manual pop as corruption repair, not normal flow. The CPU-stack goal is the owner's, so this goes back to the owner as a decision, not a cut. **Fix:** either
   - state how a Blocked, abandoned or superseded child legitimately leaves the stack, or
   - record the departure from the metaphor on purpose and update its `restore` row and "Returns are not guaranteed" bullet to match (add it to FR7).

3. **FR7's doc set is narrower than the behaviour that changes.** FR7 covers `state-tracking.md`, the inference POD and `/cwf-current-task`. But FR2 makes creation refuse on a non-empty stack, which users will see in `/cwf-new-task` and `/cwf-new-subtask`. FR4 refuses deleting a task that is not on the stack, which `.claude/skills/cwf-delete-task/SKILL.md:94-95` and COMMANDS.md need to reflect. FR5 constrains the manual push that `COMMANDS.md:47-49` describes without limits. `decimal-hierarchical-numbering.md:25` describes the stack as relying on the number "to place them", which the rule now makes exact. **Fix:** add these places to FR7, or have each point to the one place that states the rule.

```cwf-review
state: findings
summary: "finished" is redefined as "retrospective completed" without naming which of the existing done/Status-Finished/closure predicates or which deterministic event implements it; strict push/pop conflicts with task-nesting metaphor's stated boundary (Blocked/abandoned children); doc-sync set misses new-task, delete-task skills and COMMANDS.md
```