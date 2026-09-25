<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 283.2
     Review anchor: 687e5cf6d8617c7e6058bc2321744d79e60bc2b9   Run key: 687e5cf6d861-1790344905
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: Task 283.2, implementation-exec changeset. Reviewed whole: 85 files, 2110 production lines, over the cap.**

**What I checked.** I compared each new helper against what already exists: `CWF::Common` (`read_regular`, `read_context_block`, `find_git_root`, `capture_git`), `CWF::ArtefactHelpers::atomic_write_text`, `CWF::TaskPath` (`resolve_path`, `find_ancestors`), the lock in `cwf-manage`'s `acquire_update_lock`, the other hooks' payload parsing, and the `t/lib/CWFTest` fixtures.

**Where the changeset reuses well:**
- `task-stack`, `TaskContextInference::_get_state_file_signal` and delete's check 10 each dropped their own stack parser for `CWF::TaskStack`.
- `hooks_state`, `config_env`, `within`, `MOVED_SUFFIX`, `HOOKS_DOC` and `dispatch_line` were moved out of `cwf-apply-artefacts` into `CWF::GitHooks` instead of being copied.
- `load_template_hashes`, `read_stack` and `_read_copy` build on `read_regular`.
- `task_is_terminal` reuses `_blocking_phases` through an override, not a second terminality rule.
- `_hooks_templates` now takes its expected set from `expected_hook_parts`.
- `_hooks_move_refusal` serves both install modes.

What remains is repetition inside the new code and in the new tests.

**Findings** (advisory; cited against R2/R3):

1. **The "set `DETACHED` aside" code and the line-list comparison are each written out several times (R3).**
   - The `pop @x if @x && $x[-1] eq DETACHED` idiom appears at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskStack.pm:127` (check), `:419` (end_guard), `:438` (delete_check), `:461` (delete_pop) and `:539` (`_pop_frame_top`, a variant). It appears again at `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/delete:84`.
   - One exported `frame_of(\@lines)` would replace all six. `check()` already computes and returns exactly this as `$v->{frame}`.
   - The comparison `join("\n", @a) eq join("\n", @b) && @a == @b` appears three times: the `$same` closure at `:149`, and inline at `:353` and `:465`. A single module-level `_same_lines` would cover them.
   - `delete_pop` also runs its own `git symbolic-ref -q HEAD` (`:463`). That duplicates the detached test `expected_for_head` already makes (`:177`).

2. **Validate re-reads each hook copy and rebuilds data that `cwf_hook_copies` already had (R3).**
   - `cwf_hook_copies` computes each copy's template key and reads its bytes, then throws the key away (`delete $c->{want}`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/GitHooks.pm:410`).
   - `_copy_violation` therefore hashes the file a second time via `copy_sha256`. It also rebuilds the template path with a hand-rolled `_basename` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm:323,328`).
   - Keeping `tmpl` and the actual sha256 on each copy record removes the second read, the rebuilt path and `_basename`.
   - If `_basename` stays, `File::Basename::basename` (core, already used by ten `CWF/` modules) covers it.
   - The second pass in `_githooks_violations` repeats the same "not a regular file, else compare sha256 with review-first advice" verdict for files the manifest does not name. Building copy records for those files and passing them through `_copy_violation` would give one violation path, not two.

3. **The symlink / non-regular classification is decided by matching error text, in two places (R3, R2).**
   - `TaskStack::read_stack` (`TaskStack.pm:91`) and `GitHooks::_read_copy` (`GitHooks.pm:367`) both match `read_regular`'s `$detail` against `/symbolic links|not a regular file/`, i.e. errno message text, to tell a planted link or FIFO from an unreadable file.
   - `read_context_block` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm` already returns a structured `not-regular` reason for exactly this.
   - Giving `read_regular` the same reason (ELOOP or `!-f` → `not-regular`) fixes it once, and drops both regexes and their dependence on the locale.

4. **The new tests copy the same small helpers into every file instead of adding them to `t/lib/CWFTest` (R3).**
   - `stack`, `stack_now` and `lines` are redefined in `t/taskstack.t:47-49`, `t/taskstack-hook.t:34-36`, `t/taskstack-end.t:36-38`, `t/task-workflow-delete-stack.t:24,47-48` and `t/template-copier-stack.t:33`.
   - A `git` wrapper over `run_cmd` is redefined in five new files: `taskstack.t`, `taskstack-hook.t`, `task-workflow-delete-stack.t`, `githooks-state.t` and `sessionstart-hooks-check.t`.
   - The fixture that copies the stub and `10-cwf-task-stack` templates and writes the installed copies is repeated in `t/sessionstart-hooks-check.t:36-49` and `t/taskstack-hook.t:47-53`.
   - These belong beside the fixtures the change already adds or uses: `create_task_chain` in `CWFTest::Fixtures`, and `install_dispatcher` / `write_hashes` in `CWFTest::GitHooks`.
   - Smaller: `create_task_chain` re-implements `create_task_dir`'s per-file writer. A shared private writer would serve both.

5. **Minor, optional: hook payload `cwd` parsing now exists in three hooks.** `sessionstart-hooks-check:87` adds a third copy of the "string `cwd` from the payload" check. The other two are `userpromptsubmit-context-inject:38` and `pretooluse-bash-tool-check:432`. At three copies, one `CWF::Common` payload-`cwd` helper is justified.

**Considered, no finding:**
- `with_lock` versus `cwf-manage`'s `acquire_update_lock`: two copies only, in different layers.
- `_chain` versus `find_ancestors`: `abs2rel` is cheaper and correct here.
- `_write`'s lstat refusal: `atomic_write_text` replaces a link rather than refusing it, so the check adds something.
- The duplicated `.githooks/post-checkout.d/10-cwf-task-stack`: it is the installed copy of the template, which the design requires.

```cwf-review
state: findings
summary: the task stack module repeats its DETACHED-stripping and line-comparison code across six and three sites; validate re-hashes each hook copy and rebuilds its template path because the copy status drops them; symlink detection matches errno text in two places instead of read_context_block's not-regular reason; the new tests copy stack and git helpers into five files instead of CWFTest
```