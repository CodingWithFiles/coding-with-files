<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 283
     Plan revision: 7aafb4ca2924ffdcf1909a4e2c51b6e259ebe236   Run key: 7aafb4ca2924-1790317693
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 only the top is independent: applied (a) — the rule is one derive-and-compare; the examples are no longer normative; a-task-plan's "interrupted" wording now says parent. Owner confirmed nesting only.
- 2 an unfinished task blocks top-level creates: applied — owner added Cancelled as an ending, and a checkout hook that rebuilds the stack from the branch (FR3, FR4); NFR2 names the repair.
- 3 FR1 scope vs acceptance: applied — FR1 lists the checking operations; pop, clear and list are exempt, and list reports corruption.

**Improvements review: b-requirements-plan.md, Task 283 (round 2)**

**Inputs.**
- I read the plan and `a-task-plan.md` in full.
- The prior-round report's marker names `improvements`. Its four findings targeted the old reader-side filter design. That design has now been replaced wholesale (see the worktree diff), so none of them carries over, and none was dropped without a reason.
- I read the worktree diff in full. I did not read the committed-history artefact: its content is the prior revision, which is the left side of that diff.
- I did not read either source-history artefact (the history of `state-tracking.md` and of `workflow-steps.md`). The current code settled every question this lens raised.
- `.cwf/task-stack` and `.cwf/current-task` were not supplied, and I did not need them.

**Codebase check.**
- `.cwf/scripts/command-helpers/task-stack` already locks and pushes resolved dirnames. Today it has no validation.
- `task-workflow.d/delete` (lines 243–294) already refuses a task that is on the stack but not topmost, then pops through the helper. FR4 extends this; it does not add a new path.
- `TaskContextInference.pm` `_get_state_file_signal` (339–384) reads the last five lines by regex. FR6 replaces this.
- The plan's reuse of these is sound.

**Findings**

1. **Under the rule, the stack stores only one independent fact: its top (R3). Settle whether the owner meant that before design.**
   - **What the rule does:** it makes every line except the last the ancestor chain of the last. FR2 forbids pushing a top-level task onto a non-empty stack. So everything below the top can be derived from the top through the task-path hierarchy.
   - **The cost:** four of the five corruption classes FR1 must detect and report (missing ancestor, non-ancestor, duplicate, wrong order) exist only because derivable data is stored. They are also why repair (FR5) needs one manual push per nesting level.
   - **Conflict with `a-task-plan.md`:** it says finishing restores "the task it interrupted" and speaks of a CPU call stack. FR2 does not allow interruption, only nesting.
   - **Named alternatives, by the owner's intent:**
     - (a) **Nesting only** (the plan's intent): state the rule as "valid iff the lines equal `ancestors(top) + top`, and top is not finished". Design then implements it as one derive-and-compare, not a set of per-class checks. Drop the list of examples as normative text. NFR1 becomes one resolution plus one ancestor derivation plus one completion check. Keep the file as a list so that `list`, `peek`, the skills and the docs stay unchanged.
     - (b) **Interruption** (the goal's "task it interrupted"): FR2's "top-level requires empty stack" is wrong and should be removed. The rule becomes "each line is either a child of the line beneath it or a top-level task".
   - **Trade-off:** (a) keeps the file format and the owner's stack metaphor, and removes most of the detection surface. (b) keeps suspend/resume but brings back non-derivable state. Either is smaller than the current text, which reads as (a) but keeps (b)'s wording. Put it to the owner as a decision.

2. **FR2 makes an abandoned or paused task a permanent blocker, and the plan does not weigh that ongoing cost.**
   - Every later `task-workflow create` for a top-level task refuses until the user runs `clear` + `push`. That is a recurring manual step, and it cuts against User Story 1 ("follow my work without my managing it").
   - A-task-plan's open decision on "does anything else start, resume or end a task?" is not answered here. The project already records the lack of a `superseded` terminal state as the in-scope residue (Task 251 gap).
   - **What to do:** state explicitly that a task left unfinished blocks new top-level creates, and that the repair is `/cwf-current-task clear`. Alternatively, if option (b) above is chosen, this finding goes away.

3. **FR1's scope differs between its text and its acceptance.**
   - The text says "any operation that reads", which includes `list`, `peek` and `size`. The acceptance covers only FR2–FR6. FR5 exempts `pop` and `clear` as repair tools.
   - `list` is the diagnostic that a user needs *on* a corrupt stack, so refusing it adds friction for no gain.
   - **What to do:** exempt `list` along with `pop` and `clear`, or narrow FR1's text to the operations its acceptance names. Low priority.

**No change needed:**
- The "top is not finished" clause. It is the reported symptom itself, and it costs one completion check.
- FR3's coupling of pop to finishing.
- FR4, which reuses the existing delete check.
- NFR3, NFR4 and NFR5.
- AC1–AC3 and the one-off criterion.

```cwf-review
state: findings
summary: the rule makes every stack line but the top derivable (ancestor chain), so most corruption classes exist only because redundant data is stored — state it as one derive-and-compare, or, if the owner meant interruption (a-task-plan wording), drop FR2's empty-stack rule; also an unfinished task blocks every later top-level create, a cost not stated
```