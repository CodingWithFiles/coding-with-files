<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 283
     Plan revision: f07bb256cb298a3c8892e7a015d0f5754d0fe7be   Run key: f07bb256cb29-1790319365
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 derive the stack on read: rejected by the owner — the stored stack records intent ("I'm in this state because I explicitly intended to be"); deriving from the branch would follow git-internal HEAD moves and collapse the state signal into the branch signal. FR3 now changes the stack only on deliberate branch switches.
- 2 create's push is done by the checkout: applied — FR2 is refusal only; its checkout puts the task on top via FR3.

**Improvements review: b-requirements-plan.md, Task 283 (round 3)**

**Inputs**
- I read the plan and `a-task-plan.md` in full.
- The supplied `prior_round_lens_review` (run `0c47898c…`) is labelled `improvements`, but it is two rounds old. The plan's own review section records a later round, `7aafb4ca…`. I read that round's improvements report (an in-repo path cited by the plan). I checked its three author responses against the current file, and all three are applied:
  - the rule is now one derive-and-compare;
  - Cancelled was added, together with FR3 and NFR2's repair text;
  - FR1 now exempts `list`.
- The committed-history artefact holds only the first-round content (commit `ad3f290c`). I read its header. I read the worktree diff whole.
- I did not read the three source-history artefacts, because no finding here turns on them. The unsupplied paths were not needed.

**Codebase check**
- `/cwf-new-task` and `/cwf-new-subtask` both run `git checkout -b '<branch>'` (`.claude/skills/cwf-new-task/SKILL.md:127`, `cwf-new-subtask/SKILL.md:104`). That checkout fires the FR3 hook.
- `TaskContextInference.pm` already has a `branch` signal (`_get_branch_signal`, line 286), next to `state`.

**Findings**

1. **FR3 makes the stack file a cache of a value that can be worked out on demand. Put "derive it, don't store it" to the owner before design (R3).**
   - **The cache:** FR3 defines the stack as the task-path of HEAD's branch task, cut after its deepest unended task. That definition is a pure function of the checked-out branch plus retrospective statuses.
   - **Where file and function can differ:**
     - Create: the skill's own checkout already runs FR3.
     - End (FR4) and delete (FR5): re-running the same function gives the same cut.
     - Manual push and pop: the only real difference.
   - **What exists only to keep the copy in step:** FR1's corruption detection, FR2's push, FR4 and FR5's pops, FR6's push rule, NFR5's lock, and most of NFR4's rules for stack lines.
   - **Named alternative:** the `state` signal (or one shared helper) computes that function when it is read. No file is written, so the file cannot be corrupt. There is also no lock, no hook, and no pop point to miss (the plan's Risk 2 disappears). `/cwf-current-task list/peek` print the same function.
   - **Trade-off:**
     - Loss: manual push and pop can no longer set a current task that differs from the branch. Removing that is removing an installed feature.
     - Loss: `state` then carries the same evidence as `branch`. It would become a confirming signal, or could be dropped.
     - Gain: the ongoing cost (every future create, end or delete path has to remember to push or pop, which is the original defect) goes away.
   - **Goal integrity:** the owner explicitly directed "the workflow itself must do the push and the pop" and the dispatcher. That makes this an owner decision, not a cut I am proposing. If the owner keeps the stored stack, finding 2 applies.
   - **Dispatcher:** under this alternative, 283.1 no longer has a consumer in this task. Whether to ship it anyway is also the owner's call.

2. **If the stack stays stored, FR2's push is already done by FR3 and should not be built twice.**
   - Both creation skills check out the new branch, so the post-checkout hook already leaves the new task on top.
   - **What to do:** reduce FR2 to its refusal (check before anything is created) and let FR3 deliver "after creation the new task is the top".
   - **Trade-off:**
     - Gain: one fewer write path.
     - Cost: a create that stops before its checkout leaves the stack without the new task. A rerun or the checkout repairs that (NFR2 already names checkout as the repair).

**No change needed:** FR1's exemptions, FR7, FR8's contract, FR10's list, NFR1–NFR5, and AC1–AC3. The earlier rounds' findings have been applied.

```cwf-review
state: findings
summary: with the checkout hook the stack is fully derivable from the checked-out branch plus retrospective statuses, so storing it creates the corruption, locking and push/pop points the plan must then police — owner decision on deriving at read time; failing that, drop create's push, which the creation skills' own branch checkout already performs via the hook
```