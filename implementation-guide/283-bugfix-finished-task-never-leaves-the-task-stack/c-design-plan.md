# finished task never leaves the task stack - Design
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.1
- **Review Anchor**: ad3f290cc4aa90b19d54a76d86fa79c4ffac4d42
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for finished task never leaves the task stack.

Carried from `b-requirements-plan.md`: a stored stack that records intent (FR1–FR7,
subtask 283.2) and a git-hook dispatcher shipped to every project (FR8–FR9, subtask
283.1), with docs (FR10). The definitions there (task-path lines, **ended** =
SubtaskGate terminality, empty, valid, corrupt, out of step, `DETACHED`) bind this
design and are not restated.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — One module owns the stack: `CWF::TaskStack` (283.2)
- **Decision**: A new library module holds the file format, the rule, the lock and every
  mutation. Every consumer calls it: the `task-stack` helper, `template-copier-v2.1`
  (create), `cwf-set-status` and `cwf-checkpoint-commit` (end),
  `.cwf/scripts/command-helpers/task-workflow.d/delete`, `CWF::TaskContextInference`,
  and the git-hook part. The helper's own file handling and delete's Check 10 read loop
  are deleted in favour of it.
- **Rationale**: NFR3 makes a second copy of the rule a defect. Today the stack is read
  in three places with three parsers (`task-stack`, delete Check 10,
  `_get_state_file_signal`), which is how they drifted.
- **Trade-offs**: One more `lib` module (hash-recorded, no `permissions` key).

### D2 — One derivation, used for the rule, for "out of step" and by the hook
- **Decision**: Two pure functions.
  - `expected_for_head()` answers "what should the stack be for HEAD?": on a detached
    HEAD, the current stack with `DETACHED` on top; on a task branch
    (`resolve_branch` on `git symbolic-ref --short HEAD`), that task's task-path cut
    after its deepest unended task; on any other branch, empty.
  - `check()` returns one verdict. For the lines below any `DETACHED` top it resolves
    the last line with `CWF::TaskPath::resolve_any` (exact dirname match), splits the
    resolved record's `full_path`, relative to the task base dir, on `/` into its
    task-path elements, and compares that list with the lines; then it asks whether
    the top has ended. Mismatch → `corrupt`, with the first offending line number and
    a class. A valid stack that differs from `expected_for_head()` → `out_of_step`,
    except `DETACHED` over exactly the expected frame with HEAD attached →
    `clean_return`.
- **Rationale**: The task-path *is* the chain, so no ancestor walk is needed; one
  compare catches a missing, extra, duplicated or reordered line. Defining "out of step"
  as "differs from what the hook would build" (robustness round 1) means ending a
  subtask while still on its branch, or checking out an ended subtask's branch, is in
  step: both expect the parent's chain.
- **Trade-offs**: A blank, padded or CRLF line fails the compare as corruption rather
  than being normalised, since the writer never produces one.

### D3 — "Ended" stays inside SubtaskGate, with a hypothetical override
- **Decision**: `_blocking_phases` stays private and gains an optional
  `{ $file => $status }` map applied in place of `status_get` for that file. One new
  export, `task_is_terminal($task, \%override)`, is "determinable, and that list is
  empty". `nonterminal_children` is unchanged apart from passing no override.
  (Implementation review: a public `blocking_phases` would have had no outside
  caller.)
- **Rationale**: SubtaskGate is the single source of truth for child terminality
  (`SubtaskGate.pm:40-43`). With the override it can also answer "would this write end
  the task?", so D5 keeps no copy of the expected set, the lstat rule or the legacy `b-`
  carve-out (improvements, misalignment, robustness round 1).
- **Trade-offs**: Two exports instead of one; behaviour unchanged.

### D4 — Writes are atomic and never follow a link
- **Decision**: `with_lock($code)` takes `LOCK_EX` on a separate lock file,
  `.cwf/task-stack.lock` (gitignored), opened with `O_NOFOLLOW`. Inside, it reads
  `.cwf/task-stack` after an `lstat` that refuses anything but a regular file or
  absence, runs `$code`, and publishes the new content with
  `CWF::ArtefactHelpers::atomic_write_text($path, $blob, mode => 0600)`: a
  randomly-named same-directory temp created exclusively, checked write and close,
  then `rename`. In hook context the lock is
  taken with `LOCK_NB` plus a short retry, and a failure is a named warning, never a
  wait. The `task-stack` helper, delete and the status writers use the blocking form.
- **Rationale**: An in-place truncate can leave an empty or cut-short file, and both
  read as valid (best-practice, robustness round 1). A branch can plant a symlink at the
  ignored stack path, and the hook-driven writer must not write through it (security
  round 1). A lock on the stack itself would not survive the `rename`.
- **Trade-offs**: One more ignored file (added to the `gitignore-entries` artefact).

### D5 — End: the transition into "ended" pops, in both status writers
- **Decision**: `cwf-set-status` and `cwf-checkpoint-commit` (the only callers of
  `status_set`) wrap **only** their `status_set` call in `end_guard($file, $new_status,
  \&write)`. It resolves the task owning the file and asks SubtaskGate twice:
  `task_is_terminal($task)` now, and `task_is_terminal($task, { $file => $new_status })`.
  - not ended → ended: under the lock, the task must be the top, else `croak` with no
    write; run `$write`; re-check on disk; pop only if it now reads ended.
  - already ended, still the top: pop (the rerun, FR4).
  - already ended and absent: no stack change.
  `cwf-checkpoint-commit`'s `git commit` runs after the lock is released.
- **Rationale**: A task can end through either writer. Keeping the lock off git calls
  means no hook can wait on it (robustness round 1).

### D6 — Create refuses first, then syncs after its checkout
- **Decision**: `template-copier-v2.1` calls `create_allowed($num)` after
  `construct_destination` and before `copy_templates`. It `croak`s unless a top-level
  task meets an empty stack or a subtask meets its parent on top. The creation skills
  run `task-stack sync` after `git checkout -b`: it applies the attached-HEAD case of
  D8, and does nothing when the hook already did it (owner decision at design review).
- **Rationale**: One refusal point before any write. The sync makes creation correct
  without the dispatcher, where a hook manager owns the hooks path, or before 283.1
  lands.
- **Trade-offs**: One extra line in two skills.

### D7 — Delete: shared check, hook suppressed, pop last
- **Decision**: Check 10 becomes `CWF::TaskStack` under the lock: the stack must be
  valid and its top the target, or its top line must equal the target's dirname exactly
  (a rerun after the directory was already removed). Delete exports `CWF_STACK_OP=1`
  before step A's `git checkout --detach`. The pop moves to the final step, which also
  pushes `DETACHED`, because HEAD is left detached: the end state is what
  `expected_for_head()` expects.
- **Rationale**: FR5. Hooks inherit the caller's environment. Popping last means an
  interrupted delete still names its target on top.
- **Trade-offs**: `CWF_STACK_OP` is advisory: it only suppresses an update, never a
  check, so misuse leaves an out-of-step stack the next operation reports.

### D8 — The git-hook part: intent-only updates and the `DETACHED` frame
- **Decision**: One CwF part, `.githooks/post-checkout.d/10-cwf-task-stack`, calls
  `sync_head(@args)`. It returns before opening anything when `CWF_STACK_OP` is set or
  the flag is `0`. Otherwise:
  - HEAD attached (a deliberate branch switch): the stack becomes
    `expected_for_head()`. If the stack it replaces was corrupt, it warns, naming what
    was replaced.
  - HEAD detached: push `DETACHED` unless it is already on top, even over a corrupt
    stack. The next checking operation reports the corruption beneath it.
  - When the stack changed and `git status --porcelain -z` lists files, warn with the
    old top, the new top and the files.
  No post-rewrite part: the end of a rebase, like `--abort`, leaves `DETACHED` over the
  branch's own frame, which D2's `clean_return` drops (owner decision at design
  review).
- **Rationale**: Measured in git 2.43 (scratch experiments, this session): every detach
  fires post-checkout flag 1 with HEAD detached; bisect reset fires it attached; rebase
  end fires only post-rewrite and `--abort` fires nothing; `git worktree add` fires
  post-checkout in the new worktree, with that worktree as cwd. HEAD's attachment tells
  the cases apart, so no "operation in progress" probe is needed.
- **Trade-offs**: A deliberate `git checkout --detach` gets the same sentinel as a
  rebase, which is correct: no task is intended on a detached HEAD.

### D9 — The stack file stays worktree-local and cwd-relative
- **Decision**: `.cwf/task-stack` and its lock resolve against the current directory,
  as today. Hooks run with cwd at the worktree root (measured), so each worktree has
  its own.
- **Trade-offs**: A helper run from a subdirectory reads the wrong path; that is
  today's behaviour.

### D10 — Dispatcher: stubs in `.githooks/`, one program in `.cwf/` (283.1)
- **Decision**:
  - The dispatcher is `.cwf/scripts/command-helpers/cwf-git-hook-dispatch` (Perl,
    hash-recorded, `0500`). The `cwf-` name follows `docs/conventions/design-alignment.md`
    §2, and avoids implying Debian `run-parts(8)`'s semantics.
  - It accepts a hook name only if it is on git's hook list (githooks(5)); anything
    else is refused. It lists `.githooks/<hook>.d/`, keeps names matching
    `\A[0-9]{2}-[A-Za-z0-9_-]+\z`, sorts them, and runs each with the hook's arguments
    and a copy of its standard input (slurped once, fed through a pipe, as
    `CWF::SecurityReview::classify_message` does). A matching entry that is not a
    regular executable file (`lstat`) is a failure. Every part runs; the exit status is
    non-zero if any failed, naming each.
  - Before running a part named `1[0-9]-cwf-*`, it looks the part up in
    `CWF::Validate::Security::verified_paths`, changed to map each verified path to
    its recorded sha256 (its one existing caller tests only truthiness), and compares
    `CWF::ArtefactHelpers::compute_file_sha256`. A mismatch, a missing entry, or an
    unreadable manifest refuses that part. One traversal, so no drift.
  - Standard input is written with `SIGPIPE` ignored on raw layers; a part that exits
    without reading its input (EPIPE) is not a failure, since only its exit status
    decides. Parts inherit stdout and stderr.
  - `.githooks/<hook>` is a two-line `sh` stub per hook in use, execing the dispatcher
    with its own name. Hooks in use are those with a `.d` directory.
- **Rationale**: Owner-fixed part location and naming; logic stays where
  `cwf-manage validate` looks. Reusing the two existing functions avoids a fourth
  sha256 walk (`Security.pm:192-204` says why a separate walk is exploitable).
- **Trade-offs**: Verification uses the checked-out tree's `script-hashes.json`, so it
  catches drift and in-place tampering, not a hostile branch that changes both. Project
  parts are unverified (NFR4's stated limit).

### D11 — Install: a new artefact with its own strategy (283.1)
- **Decision**: A `git-hooks` entry in `.cwf/install-manifest.json`, an `@INVENTORY` row
  and a new `hooks-dispatch` entry in `%STRATEGY` in `cwf-apply-artefacts`. `.githooks/`
  joins both the source and the dest prefix lists, in `cwf-apply-artefacts` and in
  `.cwf/lib/CWF/Validate/Security.pm`, which mirror each other. The strategy:
  1. Resolves the current hooks directory (`git rev-parse --git-path hooks`) and
     `core.hooksPath` through `Cwd::realpath`, and the repository through
     `--show-toplevel` and `--git-common-dir`. Inside either counts as inside, so an
     absolute path to this repo's `.git/hooks` is inside.
  2. Stops with a warning, changing nothing, if the path is outside the repository or
     is owned by a hook manager (`.husky/`, or a hook generated by the `pre-commit`
     framework).
  3. If `core.hooksPath` already points at `.githooks`, skips to step 5.
  4. For each non-`.sample` hook: a regular file, or a symlink whose target is a
     regular file (owner decision at plan review: copy what the link points to), is
     **copied** to `.githooks/<hook>.d/50-repo-default` as a regular file (if that
     exists with different content, warn and leave both). A dangling link or other
     non-regular entry stops the install with a warning before the config changes, so
     no hook is silently dropped. Each copy is reported.
  5. Writes CwF's stub and part, creating each `<hook>.d`, without touching other
     parts.
  6. Records the previous `core.hooksPath` as `cwf.previousHooksPath` in local git
     config, sets `core.hooksPath` to `.githooks`, and only then removes the copied
     originals.
  Every step compares first; a second run logs "already up to date". Init step 6b and
  `cwf-manage update` both reach it through `cwf-apply-artefacts`.
- **Rationale**: Reuses the pipeline's idempotence, dry-run, reporting and exit codes.
  `tree-replace` would delete project parts. Copy, then config, then remove means a
  failure part-way never leaves the project's hooks unreachable.
- **Trade-offs**: A commit that predates the install has no `.githooks/`, so no hooks
  run there (owner decision: stated limit). Removal is by hand.

### D12 — Inference reads the verdict
- **Decision**: `_get_state_file_signal` calls `check()`. `valid` → the top as the only
  candidate; `clean_return` → the frame beneath as top; `empty` or a `DETACHED` top
  with HEAD detached → null; `corrupt` → an error, and `infer_task_context` returns no
  current task with `confidence: error` and the message. `out_of_step` is left to
  correlation, where branch and state disagree, as today.
- **Rationale**: FR7. The last-five-lines regex goes away.

### D13 — Messages reuse the existing clamps
- **Decision**: A stack line that resolves prints its canonical dirname. One that does
  not is reported as `line <n>` plus its class, never its content, as
  `CWF::TaskLayout::clamp_name` does for filesystem-derived names. The same applies to
  an unresolved branch name and to part names in the dispatcher's errors. The
  `git status -z` file list is clamped per path segment: a path prints only if every
  `/`-separated segment passes `clamp_name`; the rest are counted ("and 2 files with
  unprintable names"). No new escaper. Every message from `CWF::TaskStack` and the
  dispatcher goes through this.
- **Rationale**: NFR4; this matches the codebase's existing never-echo policy
  (misalignment, improvements, security round 1).

### D14 — Documentation
- **Decision**: `.cwf/docs/context/state-tracking.md` states the rule once: format,
  order, `DETACHED`, what changes the stack and what doesn't, and `sync`. Every other
  place in FR10 points to it. `task-nesting.md` gets its `restore` row filled and
  "Returns are not guaranteed" amended. Install docs describe the dispatcher, the
  slots, verification, the move to slot 50, and the older-commit limit.

## System Design
### Component Overview
**283.2**
- `CWF::TaskStack` (new): `check`, `expected_for_head`, `with_lock`, `push_task`,
  `pop_task`, `clear_stack`, `sync_head`, `end_guard`, `create_allowed`.
- `CWF::SubtaskGate` (changed): exports `task_is_terminal`.
- `task-stack` helper (changed): thin CLI over the module; push obeys the rule; new
  `sync`.
- `template-copier-v2.1`, `cwf-set-status`, `cwf-checkpoint-commit`, the delete
  subcommand, `CWF::TaskContextInference`, `/cwf-new-task` and `/cwf-new-subtask`
  (changed).
- `.githooks/post-checkout.d/10-cwf-task-stack` (new part, hash-recorded).

**283.1**
- `.cwf/scripts/command-helpers/cwf-git-hook-dispatch` (new).
- `.githooks/<hook>` stubs (new).
- `cwf-apply-artefacts` `hooks-dispatch` strategy, `@INVENTORY` row, manifest entry,
  allowlists (new).

### Data Flow
1. `/cwf-new-task` → `create_allowed` → copy → `git checkout -b` → stub → dispatcher →
   verified part → `sync_head` → chain written; then `task-stack sync` → no change.
2. A skill without a task number → inference → `check` → the top, or an error.
3. Retrospective → status writer → `end_guard` → write → pop → the parent is on top.
4. `git rebase` → post-checkout (detached) → `DETACHED`; rebase ends or aborts → next
   `check` → `clean_return` → sentinel dropped.

## Interface Design
### `CWF::TaskStack` (library)
- `check()` → `{ verdict, top, line_no, class, message }` (a verdict is data).
- `expected_for_head()` → list of lines.
- `with_lock(\&code, %opts)` (`nonblocking => 1` in hook context).
- `push_task($id)`, `pop_task()`, `clear_stack()`, `sync_head(@hook_args)`.
- `create_allowed($num)` and `end_guard($file, $new_status, \&write)` both `croak` on
  refusal.

### `cwf-git-hook-dispatch`
`cwf-git-hook-dispatch <hook> [hook-args…]`, stdin forwarded. Exit 0 when every part
succeeded; otherwise 1, with one `[CWF] ERROR:` line per failed part.

### Data Models
`.cwf/task-stack`: task dirnames, bottom first, optionally ending in one `DETACHED`
line. `.cwf/task-stack.lock`: empty, lock only. Local git config gains
`cwf.previousHooksPath`, set only when a previous value existed.

## Constraints
- Core Perl only. New scripts and modules are recorded in `script-hashes.json`; scripts
  carry owner-only `permissions`, lib modules none. Edited hashed files get their hash
  refreshed through the hash-update procedure.
- Git 2.43 is the measured baseline for the hook behaviour in D8.

## Decomposition Check
Already decomposed (a-task-plan): 283.1 = D10, D11 and the dispatcher's docs; 283.2 =
D1–D9, D12–D14. 283.2 depends on 283.1 for the hook, but not for correctness: D6's sync
keeps creation correct without it.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: the two `status_set` callers, create's refusal
      point, delete's step order, inference's correlation, the artefact pipeline

## Plan Review — design

Plan revision reviewed: `4d6675d66d88a15930d1bc02640f5d4d6f8c02a7`
Run key: `4d6675d66d88-1790321415`

### Improvements Review

**State**: findings

Summary: the post-rewrite hook part duplicates the clean-return drop the abort case already needs; end-of-task detection re-derives SubtaskGate terminality instead of reusing its blocking list; dispatcher hash check and message escaper should reuse verified_paths, compute_file_sha256 and clamp_name

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/design/4d6675d66d88-1790321415/improvements.md`

### Misalignment Review

**State**: findings

Summary: stack messages add an escaper that echoes bad lines where TaskLayout::clamp_name forbids it; end_guard re-derives task terminality outside SubtaskGate; hook hash-check and dispatcher naming/registration bypass existing sha256 helpers, cwf- naming and the artefact inventory table

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/design/4d6675d66d88-1790321415/misalignment.md`

### Robustness Review

**State**: findings

Summary: the out-of-step check disagrees with the stack the checkout hook writes, so ending a subtask triggers out-of-step warnings; with no dispatcher installed tasks never reach the stack and every task-ending status write is refused; moving hooks into branch-tracked .githooks loses project hooks on older branches; holding the lock across git calls can deadlock through hooks; the end-guard re-derives terminality outside SubtaskGate

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/design/4d6675d66d88-1790321415/robustness.md`

### Security Review

**State**: findings

Summary: the checkout hook now rewrites the stack file automatically, following a symlink a branch can plant; the dispatcher's hook-name argument is unvalidated; unresolved branch names in hook warnings are not escaped; the hooks-path outside-repo test is not canonicalised

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/design/4d6675d66d88-1790321415/security.md`

### Best-Practice Review

**State**: findings

Summary: the stack file is still rewritten in place, so a crash mid-write leaves an empty or cut-short file that the new check accepts as valid; the new module refuses a task create by returning a flag but refuses the pop on task end by throwing

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/design/4d6675d66d88-1790321415/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Built as designed. The subtasks record their own deviations. One design premise was wrong: plain `SessionStart` stdout reaches only the model. f Pass 2 moved the note to `systemMessage`, with `additionalContext` for the model.

## Lessons Learned
Check a harness output contract by running it, not from memory; one of the two documentation pages was wrong.
