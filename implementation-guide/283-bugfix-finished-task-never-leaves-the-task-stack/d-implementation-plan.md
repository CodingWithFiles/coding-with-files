# finished task never leaves the task stack - Implementation Plan
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.1
- **Review Anchor**: 4dd29da326cea2dbc9d7825a6df917225181f7dd
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement finished task never leaves the task stack following the approved design and requirements.

The work runs as two subtasks created from this parent, each with its own branch off
this one and its own exec phases: **283.1** (dispatcher, D10–D11) first, then **283.2**
(stack rule, D1–D9, D12–D14). This plan is the shared implementation plan both
subtasks start from; each subtask's own d-plan narrows to its part. Design references
(Dn) are to `c-design-plan.md`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Tests are written first and shown failing against the unfixed code (b-requirements AC1)
before each step's implementation. Tests that need a git repo or a task tree build them
with `t/lib/CWFTest/Fixtures.pm` (`create_git_repo`, `create_task_dir`, plus a new
`create_task_chain` for nested tasks), never their own `git init`.

## Files to Modify
### Primary Changes
**283.1**
- `.cwf/scripts/command-helpers/cwf-git-hook-dispatch` (new, `0500`) — D10.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — `hooks-dispatch` strategy,
  `@INVENTORY` row, `.githooks/` in the source and dest prefix lists (D11).
- `.cwf/lib/CWF/Validate/Security.pm` — mirror `.githooks/` in both prefix lists;
  `verified_paths` maps each path to its recorded sha256 (D10).
- `.cwf/install-manifest.json` — `git-hooks` entry; `.cwf/task-stack.lock` added to
  the `gitignore-entries` lines.
- `.githooks/post-checkout` (new stub) — ships from this repo as the artefact source.

**283.2**
- `.cwf/lib/CWF/TaskStack.pm` (new) — D1, D2, D4–D8, D13.
- `.cwf/lib/CWF/SubtaskGate.pm` — `_blocking_phases` takes an override map; export
  `task_is_terminal` (D3).
- `.cwf/scripts/command-helpers/task-stack` — its subcommands (`push`, `pop`, `peek`,
  `list`, `clear`, `size`) stay, each now a thin call into `CWF::TaskStack` with FR6's
  corrupt-stack behaviour; new `sync`.
- `.cwf/scripts/command-helpers/template-copier-v2.1` — `create_allowed` between
  `construct_destination` and `copy_templates` (D6).
- `.cwf/scripts/command-helpers/cwf-set-status`,
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — wrap `status_set` in
  `end_guard` (D5).
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — Check 10 via the module,
  `CWF_STACK_OP=1` before step A, pop plus `DETACHED` as the final step (D7).
- `.cwf/lib/CWF/TaskContextInference.pm` — `_get_state_file_signal` over `check()`;
  error propagation to `confidence: error` (D12).
- `.githooks/post-checkout.d/10-cwf-task-stack` (new part) — calls `sync_head` (D8).

### Supporting Changes
- `.cwf/security/script-hashes.json` — new entries (dispatcher, stub, part,
  `TaskStack.pm`) and refreshed hashes for every edited hashed file, through the
  hash-update procedure (`.cwf/docs/conventions/hash-updates.md`).
- `.claude/skills/cwf-new-task/SKILL.md`, `.claude/skills/cwf-new-subtask/SKILL.md` —
  run `task-stack sync` after `git checkout -b` (D6).
- Docs (D14, FR10): `.cwf/docs/context/state-tracking.md` (including the recovery for
  a corrupt stack, which now also denies planning-guard writes),
  `.claude/skills/cwf-current-task/SKILL.md`, `.claude/skills/cwf-delete-task/SKILL.md`,
  `COMMANDS.md`, `.cwf/docs/system-metaphors/task-nesting.md`,
  `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`, the module POD, the
  install documentation for the dispatcher, and a `.githooks/` row in the §1 table of
  `docs/conventions/design-alignment.md`.
- Tests: `t/cwf-git-hook-dispatch.t`, `t/cwf-apply-artefacts-hooks.t` (283.1);
  `t/taskstack.t`, `t/taskstack-hook.t`, `t/task-workflow-delete-stack.t`, plus
  additions to `t/subtask-gate.t`, `t/cwf-set-status.t`, `t/checkpoint-anchor.t` or a
  sibling, `t/taskcontextinference.t`, a planning-guard test, and a
  `t/template-copier-*` sibling (283.2). Cases are in `e-testing-plan.md`.

- **Deletes**: peek_stack, list_stack, get_size

## Implementation Steps
### Step 1: Setup and self-hosting sequence
The code under change also runs this task, so the order is fixed:
- [ ] Snapshot this repo's corrupt stack (259, 275.1, 275.2) to the task's scratch
      directory as `task-stack.at-planning` (done at planning) and leave the live
      stack untouched. The old code never checks it, so nothing needs repairing before
      283.2's code is live, and the snapshot is FR7's and the one-off's fixture.
- [ ] Create 283.1 (feature) with `/cwf-new-subtask`. Run its phases; at its testing-exec
      apply the `hooks-dispatch` artefact to this repo (`core.hooksPath` is the
      absolute path to `.git/hooks`, holding only samples, so nothing moves) and
      confirm the post-checkout stub fires.
- [ ] 283.1's retrospective fast-forwards its branch into 283's, as subtasks do. Only
      then create 283.2 off 283's HEAD, so it has the dispatcher.
- [ ] During 283.2's exec, editing the CwF part makes its hash mismatch until refreshed,
      and the dispatcher refuses it on checkout. That is the verification working;
      refresh the hash as part of the edit.
- [ ] At 283.2's testing-exec: the live stack is reported corrupt (the one-off), then
      checking out 283.2's branch (or `task-stack sync`) makes it exactly
      `283`, `283.2`. 283.2's retrospective pops it to `283`; 283's retrospective pops
      it to empty.

### Step 2: 283.1 — dispatcher
- [ ] Tests for FR8: order; name rule; non-regular (symlink, directory) and
      non-executable parts fail; argv and stdin reach each part; every part runs and
      each failure is named; hook-name allowlist refuses an unknown name; a CwF part
      with a wrong hash, no manifest entry, or an unreadable manifest is refused; a part
      that exits without reading more than 64 KiB of stdin is followed by a part that
      still runs; a hostile part name in a failure message is reported by position, not
      echoed.
- [ ] `cwf-git-hook-dispatch`: hook-name check against a fixed list of git hook names;
      `readdir` + name regex + sort; `lstat` regular and `-x`; stdin slurped once on a
      raw layer and written to each child through a pipe with `SIGPIPE` ignored, EPIPE
      not a failure, children inheriting stdout and stderr, `POSIX::_exit` in the child
      after a failed exec; CwF parts verified with `verified_paths` (now path → sha256)
      and `compute_file_sha256`.
- [ ] `.githooks/post-checkout` stub (`#!/bin/sh`, `exec` the dispatcher with
      `post-checkout "$@"`).
- [ ] Tests for FR9 in temp repos: no hooks; an existing hook; a `.sample`; a
      symlinked hook; an in-repo `core.hooksPath`; an absolute path to `.git/hooks`; a
      relative path escaping with `..`; a hooks directory that is a symlink out of the
      repo; a path outside; a `.husky/` project; a `pre-commit`-framework hook; an
      existing `50-repo-default`; `core.hooksPath` already `.githooks`; a second run;
      `--dry-run` changes nothing; the config write failing leaves the originals in
      place and `core.hooksPath` unchanged.
- [ ] `hooks-dispatch` strategy, all six D11 steps in order: (1) resolve with
      `realpath` against the toplevel and the common dir; (2) stop without change if
      outside or manager-owned; (3) skip the move if already `.githooks`; (4) copy
      regular hooks, and the targets of symlinked ones, to slot 50; stop before any
      config change on a dangling link or other non-regular entry; (5) write CwF
      files; (6) record and set config, then remove originals. Each step compares
      first, logs through the existing `[CWF] INFO/WARN` helpers and honours
      `--dry-run`.
- [ ] Manifest entry, `@INVENTORY` row, both allowlists in both files; hash entries.

### Step 3: 283.2 — the module and the gate
- [ ] `t/subtask-gate.t`: `task_is_terminal` with and without an override;
      `nonterminal_children` unchanged.
- [ ] SubtaskGate: override map on `_blocking_phases`; export `task_is_terminal`.
- [ ] `t/taskstack.t`: every FR1 corruption class; the empty forms; valid chains;
      `out_of_step`; `clean_return`; messages via `clamp_name` for an unresolved line;
      a symlinked stack refused; a write whose print fails leaves no temp file and the
      old stack intact; a lock held by another process gives a named warning within
      the retry bound in hook context, not a wait; `end_guard` whose `$write` croaks,
      or whose on-disk re-check disagrees, leaves the stack untouched.
- [ ] `CWF::TaskStack`: `check`, `expected_for_head`, `with_lock` (lock file,
      `O_NOFOLLOW`, blocking and `LOCK_NB` forms; publish through
      `CWF::ArtefactHelpers::atomic_write_text` with mode `0600`), `push_task`,
      `pop_task`, `clear_stack`, `create_allowed`, `end_guard`, `sync_head`.

### Step 4: 283.2 — callers
- [ ] `task-stack` over the module, with `sync`; FR6 tests, one per subcommand on a
      corrupt stack (`list` reports, `pop` and `clear` succeed, `peek` and `size`
      refuse), and the repair path `clear` then `push`.
- [ ] `template-copier-v2.1`: `create_allowed` refusal; a refused create writes nothing
      (FR2).
- [ ] `cwf-set-status` and `cwf-checkpoint-commit`: `end_guard` around `status_set`
      only; FR4 tests (end pops; not-top refused, status unchanged; rerun pops;
      already-ended-and-absent is a no-op).
- [ ] delete: Check 10 via the module; `CWF_STACK_OP`; pop + `DETACHED` last; FR5 tests
      including the interrupted rerun.
- [ ] `.githooks/post-checkout.d/10-cwf-task-stack` and `sync_head`; hook tests in temp
      repos with the dispatcher installed: the FR3 cases, worktree add, rebase, conflict
      stop, abort, bisect, file checkout, dirty-tree warning, an unresolved task-like
      branch name with control bytes (reported, not echoed), and unprintable file names
      in the dirty list (counted, not echoed).
- [ ] `TaskContextInference`: state signal over `check()`; `confidence: error` on a
      corrupt stack (FR7). Its fail-closed consumer, the planning write guard
      (`PlanningGuard::decide`), then denies crown writes on a corrupt stack: a guard
      test pins it, and `state-tracking.md` names the recovery.
- [ ] Creation skills: `task-stack sync` after the checkout.

### Step 5: Documentation
- [ ] FR10 set and the `design-alignment.md` row, as listed above; `state-tracking.md`
      holds the one full statement.

### Step 6: Validation
- [ ] `prove -r t/` green apart from the known `t/backlog-roundtrip-live.t` failure.
- [ ] `cwf-manage validate` OK; recorded permissions restored on every edited script.
- [ ] Changeset reviews at each subtask's implementation-exec.

## Code Changes
Illustrative only; the design is the reference.

### Before
```perl
# task-stack push: appends the resolved dirname, reads nothing
open my $fh, '>>', $STACK_FILE or die ...;
flock($fh, LOCK_EX) ...;
print $fh "$dirname\n";
```

### After
```perl
# task-stack push: rule-checked, atomic
CWF::TaskStack::push_task($arg);   # croaks unless onto empty (top-level) or onto parent
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `2e1ee97fb0373e6a1a28736dc1332c8178c57998`
Run key: `2e1ee97fb037-1790322810`

### Improvements Review

**State**: findings

Summary: hand-clearing this repo's corrupt stack before either subtask is unneeded (sync/checkout repairs it) and destroys the fixture the requirements' one-off and inference acceptance case rely on; new temp-repo tests should reuse CWFTest::Fixtures create_git_repo/create_task_dir

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/implementation/2e1ee97fb037-1790322810/improvements.md`

### Misalignment Review

**State**: findings

Summary: dispatcher hash check has no shared lookup for the recorded digest (verified_paths returns names only, so a second manifest walk follows); blocking_phases is exported with no outside caller; .githooks/ is a new canonical location missing from design-alignment's table; new test names drift from the cwf-<script>.t pattern

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/implementation/2e1ee97fb037-1790322810/misalignment.md`

### Robustness Review

**State**: findings

Summary: the self-hosting sequence between the two subtasks is undefined (283.1 never pops under old code, the dispatcher's route into 283.2 and this repo's hooks switch are unstated); the hand repair destroys the corrupt-stack evidence a requirement acceptance check needs; the dispatcher's copied stdin-pipe pattern can SIGPIPE or deadlock and skip parts; install partial-failure, non-blocking lock, temp cleanup and failed-write cases are untested; corrupt-stack inference now denies planning-guard writes unannounced

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/implementation/2e1ee97fb037-1790322810/robustness.md`

### Security Review

**State**: findings

Summary: the atomic stack write's temp file has no O_EXCL/0600 creation rule, so a branch-planted symlink at the temp path is written through; the hooks-install step list omits the resolve-and-refuse stage and its escaping-path tests; no tests cover escaping of hostile branch, file or part names in hook warnings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/implementation/2e1ee97fb037-1790322810/security.md`

### Best-Practice Review

**State**: findings

Summary: the hook dispatcher copies a stdin-piping pattern that never checks its writes, so a hook part that exits without reading its input kills the dispatcher with SIGPIPE and the remaining parts silently never run

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/implementation/2e1ee97fb037-1790322810/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed through the subtasks in the planned order, including the self-hosting sequence. The parent added the hook glossary entries (f) and the note on screen (f Pass 2).

## Lessons Learned
The fixed self-hosting order (283.1 merged before 283.2 was created) avoided any bootstrap problem.
