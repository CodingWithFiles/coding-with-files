<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 283.2
     Review anchor: 687e5cf6d8617c7e6058bc2321744d79e60bc2b9   Run key: 687e5cf6d861-1790344905
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Robustness review: Task 283.2 implementation-exec changeset**

I reviewed the whole changeset (2110 production lines). Line references like "≈L1435" are line numbers in the changeset file. I checked the diff against the code it calls: `CWF::Common::read_regular`/`capture_git`/`find_git_root`, `CWF::TaskPath::find_base_dir`/`parse_branch`, `CWF::GitHooks::file_has_line`/`dir_entries`, and the live `cwf-apply-artefacts` hooks phases.

**What holds up:**
- **Lock.** The lock file is opened without following a link, and a FIFO there is refused. A nested lock in the same process doesn't block itself. Hook context gives up on the lock after about 2s and names `task-stack sync`. Checkpoint-commit releases the lock before running any git command.
- **Stack reads and writes.** The stack is read with a size bound and never through a link; writes are atomic.
- **Ending a task.** `end_guard` writes the status first and pops the task only once the file on disk shows it has ended. A rerun of an interrupted end finishes the pop.
- **Delete.** The pop is the last step, and the checkout part stands aside while delete moves HEAD.
- **Create.** The stack check refuses before anything is created.
- **Checks elsewhere.** `validate` fails closed. The session-start hook stays silent when it can't tell. The manifest read is bounded, the `unknown` states in `hooks_state` are handled, and the dry-run guard for renames sits in one place.
- **Upgrade.** Old stacks will read as corrupt and block create, end, delete and inference until `task-stack sync` is run. This fails closed and the message names the repair. Advisory only: `cwf-manage update` or the session-start note could run or flag `task-stack sync` once.

**Findings**

1. **A project's own hook file still skips the whole hooks step on re-install (moderate).** In the live `cwf-apply-artefacts` `_hooks_collect`, the stub-slot loop (about lines 1118–1124) skips the entire step in both modes. That contradicts:
   - the new mode comment (≈L1737–1742): "one unmovable file must not block every later update";
   - INSTALL.md's heading, now "When the step is skipped. On a first install…" (≈L2975).

   Before this change the step shipped no parts, so it rarely hit this. `post-checkout.d/10-cwf-task-stack` is the first part CwF ships. Any project with its own `.githooks/post-checkout`, such as a git-lfs hook written into the configured path, now has every update skip the hooks step. Stranded-hook moves (FR12) and part updates both stop.

   Meanwhile the session note (missing part, ≈L2613–2616) and validate's `_copy_violation` for a missing copy (≈L1667–1670) both say `cwf-manage update` restores it, so the advice loops back to a step that skips. Suggested fix: in re-install mode, warn about and skip only that hook. Also drop the "update restores" advice for a hook whose stub slot is a conflict or a project file.

2. **The stack is per-worktree, but tasks are resolved in the main tree (moderate).** `_at` anchors the stack at `--show-toplevel` (≈L1455–1462, deviation D9). `find_base_dir` resolves through `find_git_root`, which is the main worktree (`TaskPath.pm:38–49`, `Common.pm:92`). In a linked worktree, `check`, `expected_for_head` and `task_is_terminal` therefore judge that worktree's stack against the main tree's tasks and statuses. Consequences:
   - The `_task_of_file` realpath comparison (≈L1475–1483) fails for a workflow file under a linked worktree. `end_guard` then runs the write unguarded and never pops, which is the Task 283 bug coming back silently.
   - The "no task in this checkout matches it" warning is wrong there.
   - Test G3 passes only because the main checkout in its fixture holds the same tasks.

   Suggested fix: resolve both from the same root. At minimum, have `end_guard` refuse rather than pass through when the file sits in a task-shaped directory that fails to resolve.

3. **Inference differs from D12 when HEAD is detached (low–moderate, R1).** D12 and the function's own comment (≈L836–840) say a `DETACHED` top with HEAD detached gives no state signal. But `return \%null unless $v->{top}` doesn't achieve that, because `top` is set whenever the frame below `DETACHED` is non-empty. So after deleting a subtask (stack is parent then `DETACHED`, HEAD detached), and during a rebase or bisect, inference reports the frame's task at weight 85. A6 doesn't test this case. Either fix the code or update D12 and the comment.

4. **The delete rerun path can crash on an ordinary typo (low).** `finish_removed_task` (≈L2418–2438) runs for every argument that fails to resolve, before the resolver's error is shown. Its `read_stack()` call is outside any `eval`. With a symlinked, unreadable or oversized stack, a mistyped task id becomes an uncaught `die` (exit 255, showing a stack error instead of "no such task"), which breaks delete's 1/2 exit contract. Suggested fix: wrap it in `eval` and fall through to `die_err($rerr)`. Cosmetic: `die_partial("task-stack: $@; …")` puts `$@`'s trailing newline mid-message and repeats "task-stack: task stack:".

5. **The checkout part's exit 1 breaks `&&` chains (low).** `.cwf/docs/skills/retrospective-extras.md:191` suggests `git checkout <parent-branch> && git merge --ff-only …`. If the part fails (lock held, symlinked stack), git switches branch but exits 1, and the merge silently doesn't run. The new-task and new-subtask skills got "judge the checkout by the branch" guidance (≈L204–214, 227–237); the retrospective merge suggestion did not.

6. **The checkpoints branch triggers a misleading warning (low).** `<task-branch>-checkpoints` looks like a task branch to `parse_branch` but fails the `format_branch` round-trip. `sync_head` then empties the stack (which is correct) and warns that "no task in this checkout matches it" (≈L1254–1257). That warning fires on a routine archaeological-main step. Recognise the suffix, or reword the warning.

7. **Refusal messages steer toward destructive fixes (low).**
   - `_placement_refusal` (≈L1435–1436) tells a top-level create to "end or delete it first". It leaves out the non-destructive options the rule allows: switch to a non-task branch, or `task-stack clear`.
   - `end_guard`'s refusal (≈L1311–1316) describes `$v->{lines}` rather than the frame, so it can say "the top is DETACHED" when the line it actually compared was the frame's top.

Relevant paths:
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskStack.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskContextInference.pm
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-apply-artefacts
- /home/matt/repo/coding-with-files/.cwf/scripts/hooks/sessionstart-hooks-check
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/delete
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm
- /home/matt/repo/coding-with-files/.cwf/docs/skills/retrospective-extras.md

```cwf-review
state: findings
summary: a project's own .githooks/post-checkout now makes every update skip the whole hooks step, while validate and the session note say update fixes it; the stack is per-worktree but tasks resolve in the main tree, so ending a task in a linked worktree never pops it; inference keeps a task while HEAD is detached, against its design
```