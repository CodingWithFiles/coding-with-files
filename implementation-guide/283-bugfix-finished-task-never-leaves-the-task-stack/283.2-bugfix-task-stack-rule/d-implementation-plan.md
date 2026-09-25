# task stack rule - Implementation Plan
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.1
- **Review Anchor**: 40102f8ed6ebfd2976c7e3e45ac2be6838882fe6
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement task stack rule following the approved design and requirements.

283's implementation plan
(`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/d-implementation-plan.md`
§ Step 3–5) planned the rule's module and callers; this plan carries those steps, with
the design's D15–D17 added, in the order the self-hosting constraint forces.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
**The rule (283's D1–D9, D12–D14)**
- `.cwf/lib/CWF/TaskStack.pm` (new): `check`, `expected_for_head`, `with_lock`,
  `push_task`, `pop_task`, `clear_stack`, `sync_head`, `create_allowed`, `end_guard`.
- `.cwf/lib/CWF/SubtaskGate.pm`: `_blocking_phases` takes an override map; export
  `task_is_terminal`.
- `.cwf/scripts/command-helpers/task-stack`: each subcommand a thin call into the
  module; FR6's corrupt-stack behaviour; new `sync`.
- `.cwf/scripts/command-helpers/template-copier-v2.1`: `create_allowed` between
  `construct_destination` and `copy_templates`.
- `.cwf/scripts/command-helpers/cwf-set-status`,
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: `end_guard` around `status_set`
  only; the commit runs after the lock is released.
- `.cwf/scripts/command-helpers/task-workflow.d/delete`: Check 10 through the module;
  `CWF_STACK_OP=1` before step A; pop then push `DETACHED` as the last step, replacing
  the `task-stack pop` call.
- `.cwf/lib/CWF/TaskContextInference.pm`: `_get_state_file_signal` over `check()`;
  `confidence: error` on a corrupt stack.

**The checkout part (D15)**
- `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack` (new, `0500`):
  returns 0 on `CWF_STACK_OP`; `use lib "$FindBin::Bin/../../.cwf/lib"`; calls
  `sync_head(@ARGV)`; on failure one `[CWF] ERROR:` naming `task-stack sync`, exit 1.

**Hooks state (D16) and stranded hooks (D18)**
- `.cwf/lib/CWF/GitHooks.pm`: `config_env`; `hooks_state` (the reads, the ordered
  verdict, `cause` including `git`/`unlistable`, `stranded`); `stranded_hooks` and
  `hook_blocked` (through the existing `dir_entries`); the manager test, listing
  through `dir_entries`; the containment test moved in and exported as `within`;
  `HOOKS_DOC` moved in; the invariant comment widened to `rev-parse`.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`: the hooks step's preparation
  and manager test read `hooks_state` (skip on `unknown`/`git`, warn and go on for
  `unknown`/`unlistable`); its own reads, `%env` filter, override compare and
  `$HOOKS_DOC` go; `_hooks_tracked` imports `within`; the per-hook checks become
  `_hooks_move_refusal` (`hook_blocked` first, then the content checks); re-install
  mode moves `stranded` hooks per hook. Three refinements of D18, each to keep one
  owner per behaviour:
  - **Dry run**: the "would rename" report and the rename suppression move out of
    `_hooks_configure` into `_hooks_remove`, for both modes. `_hooks_configure`'s dry
    branch then only reports "would set core.hooksPath" and no longer sets `done`; the
    whole-directory "not committed" warning in `_hooks_remove` gets the same dry-run
    check. The printed text is unchanged, so `t/cwf-apply-artefacts-hooks.t` passes
    unchanged; that is now the proof first install did not change.
  - **Not committed**: no new `git ls-files` call. The existing `_hooks_tracked` runs
    on each new `.githooks/<hook>.d/50-repo-default`; when it is untracked, the
    existing per-move warning ("came from your private hooks directory; review it
    before committing it") gains "other worktrees and clones will not run it until it
    is committed". One warning per hook, not two.
  - **Rename failure**: in re-install mode a rename that fails is a per-hook
    `log_warn` naming the hook, saying both copies now exist and git runs only the one
    in `.githooks/`, and the loop goes on. First install keeps its `$EXIT_PATH`.

**CwF hook copies (D19, FR13)**
- `.cwf/lib/CWF/GitHooks.pm`: `cwf_hook_copies` (validated expected set from the
  manifest; directories `lstat`ed first; statuses `ok`/`missing`/`modified`/
  `conflict` with `why`), `copy_sha256` over `CWF::Common::read_regular` bounded by
  `HOOK_COPY_MAX` (64 KiB), `dispatch_line`.
- `.cwf/lib/CWF/Validate/Security.pm`: `_githooks_violations` iterates
  `cwf_hook_copies` first (the violations and advice per D19), then keeps its scan of
  what is present for the unnamed cases, hashing through `copy_sha256`.
  `Security::_sha256` stays for its other callers.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`: `_hooks_templates` takes its
  set from the expected set's keys (an unrecorded template file still refuses the
  step); the hook-manager warning prints `dispatch_line`.

**The session warning (D17)**
- `.cwf/scripts/hooks/sessionstart-hooks-check` (new, `0500`): payload `cwd` →
  `rev-parse --show-toplevel` → `hooks_state`; when `on` or `stranded`, also
  `cwf_hook_copies($root, load_template_hashes($root))` → fixed message for `off`,
  stranded hooks and each copy status not `ok` (counts only; the stub/part split for
  `missing` and `modified`; `conflict` and blocked hooks pointed at `HOOKS_DOC`);
  eval-wrapped, always exit 0; `# cwf-hook-event: SessionStart`.
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge`: `SessionStart` in the
  event regex, the header comment and the usage text.

### Supporting Changes
- `.cwf/security/script-hashes.json`: new entries (`TaskStack.pm`, the part template,
  the session hook) and refreshed hashes for every edited hashed file, through the
  hash-update procedure, last, after the final edit (283.1's lesson).
- `.cwf/install-manifest.json`: `.cwf/task-stack.lock` in `gitignore-entries`;
  `.gitignore` gains the same line.
- `.claude/settings.json`: the `SessionStart` registration, written by
  `cwf-claude-settings-merge`, not by hand. The path is sandbox write-denied, so the
  merge runs through the permission gate.
- `.claude/skills/cwf-new-task/SKILL.md`, `.claude/skills/cwf-new-subtask/SKILL.md`:
  after `git checkout -b`, judge success by `git symbolic-ref --short HEAD`, then run
  `task-stack sync`.
- Docs (FR10, D14): `.cwf/docs/context/state-tracking.md` (the one full statement,
  including recovery from a corrupt stack, which now also denies planning-guard
  writes); pointers in `.claude/skills/cwf-current-task/SKILL.md`,
  `.claude/skills/cwf-delete-task/SKILL.md`, `.claude/skills/cwf-init/SKILL.md`,
  `COMMANDS.md`, `.cwf/docs/system-metaphors/task-nesting.md` (`restore` row, "Returns
  are not guaranteed"), `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`,
  the module POD; `.cwf/docs/workflow/stop-hooks-framework.md` (the `event` list);
  `INSTALL.md` § "4. Git hooks" (the part, the session warning, the between-commits
  limit, the re-install move of stranded hooks, and "Fresh clones" naming only
  `cwf-manage update`, with why); `.cwf/docs/conventions/worktree-process.md` if `git worktree add`'s exit
  status differs (measured in g).
- Tests: `t/taskstack.t`, `t/taskstack-hook.t`, `t/task-workflow-delete-stack.t`,
  `t/githooks-state.t`, `t/githooks-copies.t`, `t/sessionstart-hooks-check.t` (new);
  additions to `t/validate-security.t`; additions to
  `t/subtask-gate.t`, `t/cwf-set-status.t`, `t/checkpoint-anchor.t`,
  `t/taskcontextinference.t`, `t/planning-guard.t`, `t/cwf-claude-settings-merge.t`,
  `t/cwf-apply-artefacts-hooks.t`, and a `t/template-copier-stack.t` sibling. Cases are
  in `e-testing-plan.md`.

- **Deletes**: peek_stack, list_stack, get_size

The helper's own `push_task`, `pop_task` and `clear_stack` bodies also go; the names
live on in the module. `_within` is moved (renamed `within`), not deleted.

## Implementation Steps
### Step 1: Self-hosting setup
- [ ] Record `task-context-inference`'s output to `task-283.2/stack-before.out` in
      scratch before any code changes (b NFR5). The stack's contents are already in
      283's `task-stack.at-planning`.
- [ ] Leave the live stack untouched until g's one-off. If the rule blocks work
      earlier (a checkpoint's `end_guard`, or inference erroring for a skill), repair
      with `task-stack sync` on this branch and record where and why in f. The live
      one-off is then recorded as consumed, never recreated: `.cwf/task-stack` is not
      edited by hand, and the new `push` refuses a corrupt stack. FR7's corrupt case
      stays covered by the test that loads the snapshot's three lines against fixture
      tasks. (The planning write guard is not registered in this repo, so it cannot
      block here.)

### Step 2: The gate
- [ ] Tests first in `t/subtask-gate.t`: `task_is_terminal` with and without an
      override; `nonterminal_children` unchanged.
- [ ] SubtaskGate: override map, `task_is_terminal`.

### Step 3: The module
- [ ] Tests first in `t/taskstack.t`: every FR1 corruption class, the empty forms,
      valid chains, `out_of_step`, `clean_return`, unresolved lines named by number and
      class, a symlinked stack refused, a symlinked `.cwf/task-stack.lock` refused with
      its target never created or touched, a failed write leaving the old stack and no
      temp file, the non-blocking lock's named failure, `end_guard`'s refusals and
      reruns.
- [ ] `CWF::TaskStack` per 283's D1–D5, D7–D9, D13.

### Step 4: Hooks state
- [ ] Tests first in `t/githooks-state.t`: each verdict in D16's order, each `cause`,
      the three manager cases, an override pointing into `.husky` reading `off`, a
      missing parent reading `off`/`elsewhere`, a git exit of 3 reading
      `unknown`/`git`, a linked worktree judged by its own root; `stranded_hooks`:
      an executable `pre-commit` → stranded; a `.sample`, a non-executable hook, a
      directory, a FIFO and a dangling link named `pre-commit`, and a non-hook name →
      not; `reference-transaction` → `blocked: excluded`; a `pre-commit` beside
      `pre-commit.cwf-moved` → `blocked: moved`; an absent `<common>/hooks` → `on`; an
      unreadable one → `unknown`/`unlistable`.
- [ ] `CWF::GitHooks`: `config_env`, `hooks_state`, `stranded_hooks`,
      `hook_blocked`, `within`, `HOOKS_DOC`.
- [ ] `cwf-apply-artefacts`: read `hooks_state`; extract `_hooks_move_refusal`;
      `t/cwf-apply-artefacts-hooks.t` stays green unchanged (first-install behaviour is
      unchanged).

### Step 4a: Stranded hooks moved on re-install (FR12, D18)
- [ ] Tests first in `t/cwf-apply-artefacts-hooks.t`. **Red first** (they reproduce
      FR12, so each is shown failing against the current code, which skips the move
      once the path is `.githooks`):
      - path `.githooks` set by hand, executable `pre-commit` in `.git/hooks` → moved to
        slot 50, runs once per commit, original renamed `.cwf-moved`, a warning naming
        it;
      - a differing `50-repo-default`, a non-CwF `.githooks/pre-commit`, an excluded
        hook → each a per-hook warning, the hook left, and a changed CwF part template
        still installed in the same run;
      - `--dry-run` → reports the move, and both `.git/hooks` and `.githooks/` are
        byte-for-byte unchanged;
      - an unlistable `<common>/hooks` → a warning, the rest of the step runs;
      - `.githooks/` tracked but the new `50-repo-default` not → the per-move warning
        carries the "not committed" clause; the same move from a linked worktree → the
        same clause;
      - two stranded hooks, the rename of one refused → the other is still moved and
        warned about, the refused one gets its per-hook warning, the step exits OK; a
        rerun after the refusal clears finishes the move with no second copy.
      **Green guards** (behaviour that must not change; they pass before and after):
      `.githooks/`'s own stubs never treated as candidates; a second run → no change.
- [ ] Re-install mode in `cwf-apply-artefacts` per D18.

### Step 5: Callers
Each item: its tests first, shown failing against the current code (FR2, FR4, FR5 and
FR7 describe the bug, so their tests must be red before the fix), then the change.
- [ ] FR6 tests; `task-stack` over the module, with `sync`.
- [ ] FR2 tests (a refusal writes nothing); `template-copier-v2.1`: `create_allowed`.
- [ ] FR4 tests; `cwf-set-status`, `cwf-checkpoint-commit`: `end_guard`.
- [ ] FR5 tests, the interrupted rerun included; delete: Check 10, `CWF_STACK_OP`,
      final pop + `DETACHED`.
- [ ] FR7 tests and the planning-guard denial on a corrupt stack; inference over
      `check()`.
- [ ] Hook tests in temp repos with the dispatcher installed: FR3, FR3a, and D15's
      failure paths:
      - with `CWF_STACK_OP` set the part returns 0 before loading, even when the module
        cannot load;
      - a module-load failure and a lock timeout each print exactly one
        `[CWF] ERROR:` naming `task-stack sync` and exit 1, and git keeps the checkout;
      - `git checkout -b` exiting 1 from the part: the creation skill's
        `symbolic-ref` check sees the branch and runs sync;
      - delete's detach refused by the dispatcher: delete stops as a partial delete.
      Then the part template and `sync_head`. The part's hash is recorded when the
      template is written and refreshed with every edit.
- [ ] Creation skills: branch check, then `task-stack sync`.

### Step 5a: CwF hook copies (FR13, D19) — after the part template is recorded
The part template must exist and be hashed first, so the expected set is never empty
in this repo (b Constraints).
- [ ] Tests first. **Red first** (new behaviour; `t/githooks-copies.t` is red because
      the functions do not exist yet):
      - `t/githooks-copies.t` (new): each status and `why`: all `ok`; no `.githooks/`
        → every copy `missing`; the part absent → one `missing`; `post-checkout.d`
        absent while `.githooks/` exists → the part `missing`; `post-checkout.d` a
        regular file → the part `modified`; a one-byte edit to the part, and to the
        stub outside its marker line → `modified`; a symlinked `.githooks` and a
        symlinked `post-checkout.d` holding byte-identical files → every copy under
        them `modified`, and nothing opened through the link (a FIFO planted behind
        the link does not hang the test); a FIFO, a symlink and a 65 KiB file at the
        part path → `modified`; an unsearchable `.githooks` → `modified`
        (permissions); `.githooks` a regular file → `conflict`; a project's own
        unmarked `.githooks/post-checkout` → `conflict`, and the same carrying
        `dispatch_line('post-checkout')` → `ok`; manifest keys with `..`, an unknown
        hook or a non-CwF part name → ignored, never opened; a manifest with no hook
        template → empty list; `load_template_hashes` on a manifest that is a symlink
        (to a FIFO) or larger than its bound → an error, promptly, nothing read;
      - `t/validate-security.t`: path `.githooks`, no `.githooks/` → a `missing`
        violation per copy naming `cwf-manage update`; a modified part → `sha256` with
        the review-first advice; a project's unmarked stub-path file → one `conflict`
        violation, not `sha256`.
      **Green guards** (`t/validate-security.t`, unchanged behaviour): a symlinked `.d`
      → the `githooks` violation as today; the path not `.githooks` → no check; a
      marked stub for a hook with no part and a part with no recorded template → the
      existing violations.
- [ ] `cwf_hook_copies`, `copy_sha256`, `dispatch_line`; `_githooks_violations`;
      `_hooks_templates` and the hook-manager warning in the install;
      `t/cwf-apply-artefacts-hooks.t` passes unchanged.
- [ ] `load_template_hashes` reads the manifest through `CWF::Common::read_regular`
      (no-follow, non-blocking, regular files, bounded at 1 MiB; the manifest is
      28 KiB today) before decoding. All three callers (the dispatcher, the install, and now
      the session hook) gain it; a tracked manifest a branch replaces with a link or a
      huge file then fails closed at once.
- [ ] Self-hosting: from here until Step 8's install, this repo's `validate` reports
      its missing copies (b Constraints). The only `validate` in that window is
      `cwf-checkpoint-commit`'s, which is non-fatal; record those reports in f as FR13
      working. The copies are not installed early: the checkout part must not go live
      before g's one-off (Step 1).

### Step 6: The session warning
- [ ] Tests first: `t/cwf-claude-settings-merge.t` accepts `SessionStart`;
      `t/sessionstart-hooks-check.t` per FR11's acceptance cases, the stranded ones
      included (movable, blocked, and a differing slot-50 hook whose message still
      says "or says why it cannot"), and each copy status: a missing stub (nothing
      runs), a missing part only, a modified stub (git still runs it), a modified part
      (refused), a `conflict`, an unreadable manifest and an empty expected set
      (silent for the copies), a manifest that is a symlink to a FIFO and one over the
      bound (silent, exit 0, promptly), and a missing copy together with a stranded
      hook (both in one message).
- [ ] `cwf-claude-settings-merge`: the three code places.
- [ ] `sessionstart-hooks-check`; register it through the merge.

### Step 7: Documentation
- [ ] The FR10 set and the other docs listed above; `state-tracking.md` holds the one
      full statement.

### Step 8: Hashes, then install into this repo
- [ ] Hashes refreshed last; recorded permissions restored on every edited script.
- [ ] Apply the `git-hooks` artefact to this repo by 283.1 E5's route (a scratch
      source root holding only that entry, the repo's templates and its real
      `script-hashes.json`; a full `cwf-apply-artefacts` run is not clean on the CwF
      source repo). `core.hooksPath` is already `.githooks`, so this writes the stub
      and the part, and runs re-install mode: `.git/hooks` holds only samples (283.1's
      E5), so nothing should be moved; any warning is recorded in f.
- [ ] From here the checkout part is live: **no branch checkout until g's one-off**,
      which is the first checkout and the confirmation that the part ran (the stack
      changes from corrupt to `283`, `283.2`, and the part's warning names what it
      replaced). If a checkout is unavoidable before then, record it in f and treat
      the one-off as consumed (Step 1).

### Step 9: Validation (the gate, on the final state)
- [ ] `prove -r t/` green apart from the known `t/backlog-roundtrip-live.t` failure.
- [ ] `cwf-manage validate` OK, with the copies installed.
- [ ] Changeset reviews (f's five-lens MAP). If a review changes a hook template, rerun
      Step 8 (it is idempotent and rewrites the changed copy), then this step.

## Code Changes
Illustrative only; the design is the reference.

### Before
```perl
# task-stack push: appends the resolved dirname, reads nothing
open my $fh, '>>', $STACK_FILE or die ...;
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

Plan revision reviewed: `6f334a281f5ebe9781bcb8c065428928a8ed6d2c`
Run key: `6f334a281f5e-1790338516`

### Improvements Review

**State**: findings

Summary: the plan installs the hook copies twice, an early run only so a later validate step can pass before the real install; putting the install before that validate step removes the extra run and keeps the checkout part from going live on the stack that must stay untouched until testing

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/implementation/6f334a281f5e-1790338516/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the new hook-copy check reuses the existing manifest loader, the bounded safe read and the install's template refusal, and the dispatcher string gets one owner; last round's two reuse fixes are applied and nothing new duplicates existing code

### Robustness Review

**State**: findings

Summary: installing CwF's hooks into this repo mid-implementation turns the checkout part on early, so any later branch switch silently repairs the corrupt live stack the testing phase needs; the final validate gate runs before the last hook reinstall; a few hook-copy test cases are underspecified

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/implementation/6f334a281f5e-1790338516/robustness.md`

### Security Review

**State**: findings

Summary: the session-start hook bounds and refuses links for the hook copies it hashes, but its first read, the tracked hash manifest, uses a plain link-following whole-file read, so a branch that commits the manifest as a symlink to /dev/zero or a huge file can hang or exhaust the unsandboxed session start

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/implementation/6f334a281f5e-1790338516/security.md`

### Best-Practice Review

**State**: findings

Summary: the hook-copy and stranded-hook test steps require every case to fail against current code, but several cases guard behaviour the plan leaves unchanged and already pass, so the red-first gate cannot be met and does not show which tests prove the fix

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/implementation/6f334a281f5e-1790338516/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–9 executed, plus Step 10 (the review fixes); see f-implementation-exec.md.

## Lessons Learned
Expect a subtask of this size to exceed the review cap; plan the manual review round.
