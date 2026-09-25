<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 283
     Plan revision: 4d6675d66d88a15930d1bc02640f5d4d6f8c02a7   Run key: 4d6675d66d88-1790321415
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 out-of-step disagrees with the hook: applied — one derivation, expected_for_head(), for the hook and for out-of-step (D2).
- 2 no fallback without the dispatcher: applied as an owner decision — `task-stack sync` run by the creation skills after checkout (FR6, D6).
- 3 project hooks on older branches, move ordering, undefined inputs: ordering applied (copy → config → remove); symlinked hooks left with a warning; existing 50-repo-default, already-.githooks and inside-repo via realpath/common-dir defined (D11); older-branch loss is a stated limit by owner decision.
- 4 lock-hold deadlocks: applied — env check before any open, lock only around status_set, non-blocking lock in hook context (D4, D5, D8).
- 5 end_guard second rule: applied — SubtaskGate override; re-check on disk before popping (D3, D5).
- 6 crash mid-rewrite: applied — separate lock file, temp + rename (D4).
- 7 minor: corrupt stack replaced on branch switch warns what was replaced; DETACHED pushed even over a corrupt stack; delete's final step pushes DETACHED (D7, D8); pre-.githooks commits covered by the stated limit; an unreadable manifest refuses CwF parts (D10).

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/c-design-plan.md` (design).

**Inputs.** The prior lens review (requirements phase) is marked `robustness`, so I used it. All six of its findings were applied in `b-requirements-plan.md`, and the design carries them through: D7 handles delete's detach, D8 the `DETACHED` frame, D5 the end rerun, D10 the part-name rule, D2 the corruption classes. This is the first round on this plan file, and only one of the plan's cited source files had history supplied. I did not need the ones that were missing.

**What I checked.** I read these against the design:
- `task-workflow.d/delete` (Check 10 and steps A–E, lines 243–330)
- `task-stack`
- `cwf-set-status`
- `cwf-checkpoint-commit` (lines 40–140)
- the `git checkout -b` step in the `/cwf-new-task` and `/cwf-new-subtask` skills (so subtasks get their own branches)
- FR1–FR9 and NFR5 in `b-requirements-plan.md`

**Findings.**

1. **The out-of-step check disagrees with the stack the hook writes (D2, D8, D5).**
   - D2 compares the stack's top with HEAD's task. D8 builds the stack as HEAD's task-path cut after the deepest task that has not ended.
   - So checking out an ended subtask's branch (a FR3 acceptance case) gives the parent on top, and D2 then reports it out of step.
   - After D5 pops a finished subtask, the user is still on that subtask's branch. Every later operation warns until they switch branch.
   - The clean-return case has the same gap: `DETACHED` over an empty frame, with HEAD on `main` after `rebase --abort`.
   - D8's post-rewrite "frame beneath is not HEAD's task" warning has it too.
   - **Fix:** define out of step as "the stack differs from what `sync_head` would build for HEAD", with one shared derivation. Add acceptance cases for "ended subtask branch checked out → no warning" and "abort over an empty frame → clean return".

2. **No fallback when the dispatcher is not installed (D6, D5, D11).**
   - D6 makes post-checkout the only thing that puts a new task on the stack. D5 refuses to end a task that is not on the stack.
   - The hook will be absent in several cases: a project where install stopped at step 2 (husky, the `pre-commit` framework, a path outside the repo), this repo before 283.1 lands, or `core.hooksPath` overridden.
   - In each case, every created task stays off the stack and every retrospective's final status write is refused.
   - D6's own repair, "check out its branch", does not work when the `checkout -b` never ran (the branch does not exist) or when hooks are absent.
   - **Fix:** after the skill's checkout, `/cwf-new-task` should confirm the new task is on top. If it is not, fail loudly and say that the hook is not installed and how to repair it. Also state what happens when the dispatcher is not installed; the stack failing open with a warning is one option.

3. **Where the project's own hooks go after the move (D11 steps 3 and 5).**
   - `core.hooksPath` is repo-wide config, but `.githooks/` is per-branch tracked content. Once step 3 moves a hook out of `.git/hooks`, any branch or worktree whose commit predates the install has no `.githooks/`. Git then silently runs no hooks there, so the project's pre-commit check is lost. That breaks FR9's "still runs exactly once per event".
   - Step 3 runs before step 5 with no rollback, so a failure in between leaves the hooks moved while `core.hooksPath` still points at the old place. The project's hooks stop running until a rerun.
   - Undefined inputs:
     - `50-repo-default` already exists.
     - `core.hooksPath` is already `.githooks`, so tracked files would be moved.
     - It is not stated whether "inside the repository" covers an absolute path to `.git/hooks`, which is this repo's setting, or a linked worktree's common dir.
   - **Fix:**
     - Copy the hooks first, set the config, then remove the originals.
     - Keep the originals, or state the loss on older branches as a limit.
     - Define the three cases above.

4. **Lock-hold deadlocks through hooks (D4, D5, D7, D8).**
   - D7 holds the lock from Check 10 to the final pop, across `git checkout --detach`. D8 must test `CWF_STACK_OP` before it opens or locks the file, otherwise the hook part blocks on its grandparent's lock. The design does not state that order.
   - Any project part (slot 50) that runs under that hold waits forever if it calls a CwF helper that takes the lock. D12's inference and D4's `list` both take it. The same happens with `end_guard` if its `$write` covers `cwf-checkpoint-commit`'s `git commit`.
   - **Fix:**
     - State that the env check happens before any open.
     - Keep `$write` to `status_set` only; the commit runs after the lock is released.
     - Use a timed or `LOCK_NB` acquire in hook context, so a deadlock becomes a named failure.

5. **`end_guard` predicts terminality with a second rule (D5 vs D3, NFR3).** "Every other expected file already terminal, and the new status terminal" re-derives SubtaskGate's rule outside SubtaskGate: the expected set, the legacy `b-` carve-out, and unreadable files counting as not ended. That is exactly the drift NFR3 forbids.
   - **Fix:** have `task_is_terminal` take an override (`$file => $new_status`) so the prediction is SubtaskGate's own rule. After `$write`, re-check on disk and pop only if the two agree.

6. **A crash mid-rewrite can leave a valid-looking wrong stack (D4).** An in-place truncate-and-rewrite that is interrupted leaves an empty stack or a shorter one ending at an ancestor. Both pass the rule, so the loss is silent unless the out-of-step warning happens to catch it.
   - **Fix:** take the lock on a separate lock file and replace the stack with temp-then-`rename`. Or, for a pop, write nothing and just `truncate` to the new length.

7. **Minor gaps to define or record as stated limits.**
   - D8 on a corrupt stack: an attached checkout's rebuild silently replaces it. FR1 wants the offending line named, so warn with what was replaced. Also state whether a `DETACHED` push goes on top of a corrupt stack.
   - D10/D8: checking out, bisecting or rebasing onto commits that predate `.githooks/` fires no hook. The stack then shows as out of step (warned), not updated. A missing or unparseable `script-hashes.json` refuses every CwF part.
   - D7: because the hook is suppressed, a delete from the task's own branch always ends with HEAD detached and the parent on top with no `DETACHED`. The next operation warns about that state. Either push `DETACHED` in delete's final step or state that this outcome is expected.

```cwf-review
state: findings
summary: the out-of-step check disagrees with the stack the checkout hook writes, so ending a subtask triggers out-of-step warnings; with no dispatcher installed tasks never reach the stack and every task-ending status write is refused; moving hooks into branch-tracked .githooks loses project hooks on older branches; holding the lock across git calls can deadlock through hooks; the end-guard re-derives terminality outside SubtaskGate
```