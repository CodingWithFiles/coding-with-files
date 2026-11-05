# task stack rule - Implementation Execution
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.2
- **Review Anchor**: 687e5cf6d8617c7e6058bc2321744d79e60bc2b9
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–9 of `d-implementation-plan.md`, in that order. Each red run named below is
saved in scratch (`task-283.2/red/`); g records the fail-first evidence per case.

## Step Results

### Step 1: Self-hosting setup
- **Actual**: inference's output before any change is in scratch
  (`task-283.2/stack-before.out`: `uncorrelated`, candidates 275.2 and 283.2). The live
  stack was not touched: after Step 9 it still equals 283's `task-stack.at-planning`
  byte for byte. No early repair was needed, so g's one-off is intact.

### Step 2: The gate
- **Actual**: `CWF::SubtaskGate::task_is_terminal($task, \%override)`; `_blocking_phases`
  reads an override status per basename. TC-H1 and H1b red first (undefined sub), then
  green; `nonterminal_children` unchanged.

### Step 3: The module
- **Actual**: `.cwf/lib/CWF/TaskStack.pm`: `read_stack`, `check`, `checked`,
  `expected_for_head`, `with_lock`, `describe_line`, `push_task`, `pop_task`,
  `clear_stack`, `sync_head`, `create_allowed`, `end_guard`, `delete_check`,
  `delete_pop`. `t/taskstack.t`: A1–A5, A7, F1/F2 at the module, NFR4 (links,
  control bytes, overlong lines never echoed), NFR5 (failed write, held lock in hook
  context within the bound, `end_guard` rollback and re-check).
- **Deviations**:
  - **D9: the stack is anchored at the worktree top, not the cwd.** `git rev-parse
    --show-toplevel` of the cwd. Still one stack per worktree (hooks run at the root,
    so their path is unchanged), but a helper run from a subdirectory no longer reads
    or locks the wrong path. Found when creation from a task subdirectory (an existing
    `template-copier-branch.t` case) could not open the lock there.
  - **`checked`, `delete_check`, `delete_pop` are extra exports.** `checked` is the
    checking operation's check (corrupt refuses, out of step warns, clean return drops)
    so the helper's `peek`/`size` use the one copy; the two delete functions keep
    Check 10 and the final pop in the module (NFR3) rather than in delete.
  - `with_lock` creates `.cwf/` (0700) when absent, as `atomic_write_text` already does
    for the stack file.

### Step 4: Hooks state
- **Actual**: `CWF::GitHooks`: `config_env`, `hooks_state` (the six-step order, the
  `githooks` flag), `stranded_hooks`, `hook_blocked`, `within`, `HOOKS_DOC`,
  `MOVED_SUFFIX`. The install's resolve phase reads `hooks_state`; its own reads, `%env`
  filter, manager test, `_within` and `$HOOKS_DOC` are gone. `t/githooks-state.t`
  (J1–J4, J6) red first, then green; `t/cwf-apply-artefacts-hooks.t`'s 283.1 cases
  (TC-I1–I18) pass unedited (J5).
- **Deviations**:
  - `hooks_state` returns one more field, `githooks` (the path is `.githooks`), so the
    install can tell `unknown/unlistable` in re-install mode from the same cause in the
    manager listing (first install then refuses in collect, as 283.1 did).
  - The `rev-parse` reads run scrubbed, not with `%env`: once `env_override` is ruled
    out they cannot disagree, so `effective_hooks_path`'s invariant did not need
    widening.

### Step 4a: Stranded hooks moved on re-install
- **Actual**: `_hooks_move_refusal` (`hook_blocked` first, then a differing
  `50-repo-default`, then a `.githooks/<hook>` that is not CwF's stub) serves both modes;
  `_hooks_move` builds the move. Re-install candidates are `hooks_state`'s stranded list.
  The dry-run rename report moved into `_hooks_remove` for both modes; a refused rename in
  re-install mode is a per-hook warning; the per-move warning gains "other worktrees and
  clones will not run it until it is committed" when the new `50-repo-default` is
  untracked. TC-N1, N2, N4, N6, N7, N8 red first; N3 and N5 green before and after.
- **Deviations**: N8's refused rename is a read-only `.git/hooks` (both renames refused),
  not one of two: rename cannot be refused per file within one directory. The per-hook
  warnings, exit OK and the finishing rerun are all asserted.

### Step 5: Callers
- **Actual**:
  - `task-stack`: every subcommand a call into the module; new `sync`; `list` shows
    every line and reports what is wrong. Red first: F1, F2, B3 through the helper.
  - `template-copier-v2.1`: `create_allowed` after the template and argument checks,
    before any write; refusal is exit 4. `t/template-copier-stack.t` (B1, B2, corrupt)
    red first.
  - `cwf-set-status`, `cwf-checkpoint-commit`: `end_guard` around `status_set` only.
    `t/taskstack-end.t` (C1–C6, both writers) red first; C4, C5 green before and after.
  - delete: Check 10 through `delete_check`; `CWF_STACK_OP=1` before step A; step B
    removed; new step F `delete_pop` (pop, then `DETACHED` when HEAD is detached); a
    rerun after the directory went (the task no longer resolves) finishes the pop when
    the stack's top names it. `t/task-workflow-delete-stack.t` (E1–E3) red first.
  - inference: `_get_state_file_signal` over `check()`; a corrupt or unreadable stack
    is an `error` on the signal and `infer_task_context` returns `confidence: error`
    with an `error:` line. A6 red first (the planning snapshot's three lines in a
    fixture tree); the planning write guard denies a crown write on a corrupt stack and
    allows it once repaired.
  - The part template `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`
    (0400, hash recorded when written). `t/taskstack-hook.t` (G1–G10, K1–K5) green
    against real git operations through the dispatcher.
  - Creation skills: judge the checkout by `symbolic-ref`, then `task-stack sync`.
- **Deviations**:
  - End tests are one sibling file, `t/taskstack-end.t`, for both writers, rather than
    additions to `t/cwf-set-status.t` and `t/checkpoint-anchor.t`.
  - Existing tests changed because they assert behaviour this task changes (AC2):
    `template-copier-branch.t` (a subtask now needs its parent on the stack),
    `template-copier-baseline-default.t` (ran the copier inside this checkout, so it
    now depended on this checkout's stack: moved to a throwaway repo), and the
    `cp -a .cwf` fixtures in `template-copier-standing-requirements.t`,
    `template-copier-symlink-refusal.t` (drop the copied live stack);
    `cwf-claude-settings-merge.t` TC-M4b used `SessionStart` as its unsupported example
    (now `Notification`); `validate-security.t` TC-V8 asserted that no `.githooks/` is
    clean (FR13 makes it one `missing` per copy).
  - `git worktree add` exits non-zero when post-checkout fails (seen in a fixture with no
    dispatcher). Measured properly at g, per plan.

### Step 5a: CwF hook copies
- **Actual**: `CWF::GitHooks`: `expected_hook_parts` (the expected set, from validated
  manifest keys only), `cwf_hook_copies`, `copy_sha256` (over `read_regular`,
  `HOOK_COPY_MAX` 64 KiB), `dispatch_line`; `load_template_hashes` reads through
  `read_regular` bounded at 1 MiB. `_githooks_violations` reports each expected copy
  first (missing → `existence` naming `cwf-manage update`; mismatch → `sha256` with the
  review-first advice; link, special or unreadable → `githooks`/`file`; conflict →
  `githooks` naming `INSTALL.md`), then scans only what the expected set cannot name.
  The install's template set comes from `expected_hook_parts`; an unrecorded CwF part in
  the template directory still refuses. `t/githooks-copies.t` (O1–O5) and O6 red first;
  O7 green before and after.
- **Validate window** (FR13 working): from here until Step 8's install, `cwf-manage
  validate` reported `existence` for `.githooks/post-checkout` and
  `.githooks/post-checkout.d/10-cwf-task-stack`, as b's Constraints expect. No checkpoint
  ran in the window.
- **Deviation**: `expected_hook_parts` is exported so the install reads the same
  definition; D19 named only `cwf_hook_copies`.

### Step 6: The session warning
- **Actual**: `.cwf/scripts/hooks/sessionstart-hooks-check` (0500): payload `cwd` →
  `rev-parse --show-toplevel` → `hooks_state`; when `on` or `stranded`, the copies.
  Fixed text for the user, counts only. `cwf-claude-settings-merge` accepts
  `SessionStart` in its regex, header and usage. `t/sessionstart-hooks-check.t` (L1–L8)
  and TC-M1 red first. Registered through the merge (through the permission gate, as
  `.claude/settings.json` is sandbox write-denied); the merge also added the missing
  `cwf-active-hours` allowlist line it already owed.

### Step 7: Documentation
- **Actual**: `.cwf/docs/context/state-tracking.md` § "The Task Stack" holds the one
  statement (and the `error` output, exit 2, the state row). Pointers:
  `/cwf-current-task`, `/cwf-delete-task`, `/cwf-init`, `/cwf-new-task`,
  `/cwf-new-subtask`, `COMMANDS.md`, `task-nesting.md` (`restore` row, "Returns are not
  guaranteed"), `decimal-hierarchical-numbering.md`, `stop-hooks-framework.md`
  (`SessionStart`), `INSTALL.md` § 4 (the part, `validate` of missing copies, the
  session warning, re-install moves, fresh clones: `cwf-manage update` only, TC-N9).
  `.cwf/task-stack.lock` in `.gitignore` and the `gitignore-entries` artefact.

### Step 8: Hashes, then install into this repo
- **Actual**: verified no commit since 283.1's hash set touched any hashed path, so every
  difference was this task's; 14 entries refreshed, 2 added (`CWF::TaskStack`,
  `sessionstart-hooks-check` 0500), the part template's added at Step 5. `validate` then
  flagged a bare-newline `split` in `read_stack` (perl conventions): changed to
  `split /^/`, rehashed. Installed by 283.1 E5's route (scratch source root with only the
  `git-hooks` entry, the templates and the real `script-hashes.json`): stub and part
  written, nothing stranded, the "not committed" warning given. `.githooks/` is committed
  with this phase, as FR9 intends. **No branch checkout since**: g's one-off is the
  part's first run.

### Step 9: Validation
- **Actual**: `prove -r t/`: 131 files, 2691 tests, the one known failure
  (`t/backlog-roundtrip-live.t`). `cwf-manage validate` OK with the copies installed.

### Step 10: Review fixes (run 687e5cf6d861-1790344905)
The owner chose six findings to fix before g; the rest are left as reported.
- **Worktrees (robustness)**: `CWF::TaskStack::_base` resolves lines against the current
  worktree's `implementation-guide/`, as the stack file already is; `find_base_dir`
  answered the main tree's, so `end_guard` matched no task in a linked worktree and
  wrote the end unguarded, with no pop. Test: `t/taskstack-end.t` C7.
- **A project's own `.githooks/<hook>` (robustness)**: on re-install only that stub is
  left out, with a warning giving the dispatch line; stranded moves and part updates
  still run. First install still skips. `CWF::GitHooks::calls_cwf_parts` is shared with
  `_copy_verdict`. INSTALL.md §4 says so. Test: `t/cwf-apply-artefacts-hooks.t` TC-N10.
- **Inference while detached (robustness, D12)**: `DETACHED` on top with HEAD detached
  gives a null state signal. Test: `t/taskcontextinference.t` A6.
- **Branch lookup (misalignment)**: `expected_for_head` resolves the branch with
  `resolve_any`, not `parse_branch` + `resolve_num`. Test: `t/taskstack.t` A8.
- **`CWF_STACK_OP` (security)**: `sync_head` honours it only in hook context; delete sets
  it with `local` around its own checkout. Test: `t/taskstack.t` B4.
- **Delete's rerun path (robustness, best-practice)**: `read_stack` in
  `finish_removed_task` is inside an eval, so an unreadable stack leaves the resolve
  error; the partial warning carries one prefix on one line. Tests:
  `t/task-workflow-delete-stack.t` E4, E5.
- **Result**: five hashes refreshed; `prove -r t/`: 131 files, 2697 tests, the one known
  failure; `validate` OK. The new tests were written after the fixes, so there is no red
  run for them. The fixes were not re-reviewed.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (the one-off and merge gate are g's)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable), deviations above
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–9 done; deviations recorded per step. The rule is one module used by every
reader and writer; the checkout part is installed here and has not yet run.

## Lessons Learned
The manual five-lens round found six defects that the tests had missed. The fixes were
not re-reviewed.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/implementation-exec/687e5cf6d861-1790344905/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/implementation-exec/687e5cf6d861-1790344905/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/implementation-exec/687e5cf6d861-1790344905/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/implementation-exec/687e5cf6d861-1790344905/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/implementation-exec/687e5cf6d861-1790344905/misalignment.md`

## Review: Owner Choice (Reviewed)

**State**: reviewed

five reviewers ran on the full changeset (run 687e5cf6d861-1790344905); the six findings the owner chose were fixed (Step 10), not re-reviewed

```text
window 687e5cf6d8617c7e6058bc2321744d79e60bc2b9 phase f production 2110 cap 2000 files 85
digest 62bcefd143d9
```
