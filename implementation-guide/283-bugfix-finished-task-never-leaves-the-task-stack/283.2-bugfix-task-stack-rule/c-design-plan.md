# task stack rule - Design
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.1
- **Review Anchor**: d68e6a648b8cfbd9ef610372195ad13f0e61defa
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for task stack rule.

283's design (`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/c-design-plan.md`)
decides the stack rule: D1–D9 and D12–D14 bind this task and are cited, with a gist
each, because a stale copy here would be wrong. D10 and D11 were 283.1's and are done.
This file amends two of them for what 283.1 built and 283.2's requirements added
(FR1's repair wording, FR3a), and designs FR11, FR12 and FR13.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### From 283, cited
- **D1** — one new module, `CWF::TaskStack`, owns the format, the rule, the lock and
  every mutation; the helper's file handling and delete's Check 10 loop are removed.
- **D2** — two functions: `expected_for_head()` (the stack HEAD implies) and `check()`
  (one verdict: `valid`, `empty`, `corrupt`, `out_of_step`, `clean_return`), comparing
  the lines with the top's resolved task-path.
- **D3** — "ended" stays in SubtaskGate: `task_is_terminal($task, \%override)`.
- **D4** — writes hold `LOCK_EX` on `.cwf/task-stack.lock` (`O_NOFOLLOW`), refuse a
  non-regular stack file, and publish with `atomic_write_text`; hook context uses
  `LOCK_NB` with a short retry.
- **D5** — `cwf-set-status` and `cwf-checkpoint-commit` wrap only `status_set` in
  `end_guard`: not-ended → ended pops, from the top only; a rerun pops an ended top.
- **D6** — `template-copier-v2.1` calls `create_allowed` before copying; the creation
  skills run `task-stack sync` after `git checkout -b`.
- **D7** — delete checks through the module, sets `CWF_STACK_OP=1` before its detach,
  and pops then pushes `DETACHED` as its last step.
- **D8** — the checkout part calls `sync_head(@args)`: attached HEAD → the stack
  becomes `expected_for_head()`; detached → push `DETACHED`; dirty tree → warning. No
  post-rewrite part. *Amended by D15.*
- **D9** — the stack file and its lock are worktree-local and cwd-relative.
- **D12** — inference reads `check()`'s verdict; `corrupt` → `confidence: error`.
- **D13** — messages reuse `clamp_name`; an unresolved line is named by number and
  class, never content.
- **D14** — `state-tracking.md` states the rule once; the other FR10 places point to it.

### D15 — The checkout part: a thin CwF part over the module, and how it fails
- **Decision**:
  - The part is `.githooks/post-checkout.d/10-cwf-task-stack`, a Perl script whose template is
    `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`, recorded in
    `script-hashes.json`. The existing `git-hooks` artefact installs it and `validate`
    checks it; 283.1's code needs no change for it. It returns 0 at once when
    `CWF_STACK_OP` is set, before loading anything, so delete's own detach cannot fail
    on it. Otherwise it adds `$FindBin::Bin/../../.cwf/lib` to `@INC` (the library next
    to the part, as every CwF script finds its own, never the cwd), calls
    `sync_head(@ARGV)`, and holds no logic of its own. This settles 283's open question
    (logic in the part, or a call): a call.
  - A corrupt stack on a branch switch is replaced, with a warning naming the replaced
    top by its line number and class (D13), because this is the repair (FR1).
  - A failure (the lock not taken within the retry bound, a write that fails, a module
    that does not load) prints one `[CWF] ERROR:` line naming `task-stack sync` as the
    repair and exits 1. Git keeps the checkout; the dispatcher names the failed part.
- **Rationale**: every rule stays in the module (NFR3), one copy, tested as a library.
- **Trade-offs**:
  - **The part's hash covers the shim, not the rule.** At hook time the dispatcher
    verifies the part; nothing verifies `CWF::TaskStack`, exactly as nothing verifies
    `CWF::GitHooks`, which the dispatcher itself loads. The module's integrity rests on
    `cwf-manage validate`. So the hook-time check catches drift in the part, not
    tampering with the rule, and a hostile branch stays the accepted limit of 283's D10.
  - **Exit 1 reaches every git command that fires post-checkout**, whose exit status
    becomes the hook's:
    - `/cwf-new-task` and `/cwf-new-subtask`: after `git checkout -b`, the skill judges
      success by the branch (`git symbolic-ref --short HEAD` names it), not the exit
      status, and then runs `task-stack sync`, the named repair.
    - delete: `CWF_STACK_OP` makes the part a no-op, so only the dispatcher refusing a
      tampered part can fail step A. Delete then stops as a partial delete, which is
      right: an integrity refusal stops.
    - `git worktree add`: its exit status after a failed post-checkout is measured at
      testing-exec (git 2.43), and the worktree-process doc updated if it differs.
  - A commit between 283.1 and 283.2 on a branch in this repo has the dispatcher but
    not this part, so a switch there leaves the stack unchanged and the next check
    reports it out of step; `task-stack sync` repairs it. Main never has such a commit,
    as both land in 283's squash. Stated with the older-commit limit (D14).

### D16 — One hooks-state function in `CWF::GitHooks`, used by the install and FR11
- **Decision**: `hooks_state($root, \%env)` does the git reads the install's preparation
  step does today (`rev-parse --show-toplevel`, `--git-common-dir`, `--git-path hooks`,
  `config --get core.hooksPath`, with and without `%env`), and returns them with a
  verdict. The install's preparation step and its manager test then read this result
  instead of their own reads; nothing is read twice. `_within` moves with the tests. The
  `GIT_CONFIG_*` name filter moves here as `config_env()`.
- **The verdict is decided in this order**, first match wins:
  1. `unknown`, cause `git`: any read exits with a code other than 0 or 1;
  2. `off`, cause `env_override`: the reads with and without `%env` differ (the
     install's skip test today, moved);
  3. the effective hooks path resolves to `$root/.githooks`: list `<common>/hooks`
     with `stranded_hooks` (below). An unreadable directory → `unknown`, cause
     `unlistable`; any entry → `stranded`; none, or no directory at all → `on`.
     `hooks_state` is the path verdict only: it does not read the manifest or the
     copies (D19), so the install never hashes copies it would discard;
  4. `off`, cause `elsewhere`: the path names a directory whose parent does not
     exist (the install's existing skip);
  5. `managed`: outside the repository, under a `.husky` path, or holding the
     pre-commit framework's marker line (the three tests, moved unchanged);
  6. `off`, cause `unset` when no path is set, else `elsewhere`.
  An override therefore never reads as `managed`, and the manager test's bounded file
  read never runs in the same call as the listing (b NFR4).
- **`stranded_hooks($dir)`** lists `$dir` through the existing `dir_entries` (an
  absent directory is empty, an unreadable one fails; its comment says why they
  differ) and returns one entry per name that `hook_kind` knows and that is an
  executable regular file, a link followed for the test (`-f && -x`, the install's
  test at `_hooks_collect` today). Directories, FIFOs and dangling links are never
  stranded, as git never runs them. Each entry is `{ name, kind, blocked }`.
- **`hook_blocked($dir, $name)`** is the one stat-only "cannot move" test, used by
  `stranded_hooks` and by the install in both modes: `excluded` for an excluded kind,
  `moved` when `<name>.cwf-moved` already exists, else undef. Only names and modes are
  read. With `stranded_hooks` it is b's one definition of a stranded hook.
- The manager test moves with the listing rule: it lists through `dir_entries`, never
  the install's dying `list_dir_paths`.
- `HOOKS_DOC` (the `INSTALL.md` § "4. Git hooks" pointer, today private to the
  install) moves into `CWF::GitHooks` as a constant beside `HOOKS_DIR`; both callers
  use it.
- **Returned**: `{ state, cause, manager, stranded, top, common, hooks_dir, raw }`.
  `state` is `on`, `stranded`, `off`, `managed` or `unknown`; `cause` is `unset`,
  `env_override` or `elsewhere` for `off`, `git` or `unlistable` for `unknown`, else
  undef; `stranded` is the list above for `stranded`, else empty. No free-text
  reason: the install composes its own messages from these fields, as today. The
  install skips its whole step on `unknown`/`git` (as today) and warns and goes on for
  `unknown`/`unlistable` (D18); FR11 is silent for both.
- **Rationale**: NFR3 names every one of these tests, and today they are private to one
  script. One set of reads, one verdict, two callers. `unknown` keeps a failed read
  from reading as "off".
- **Trade-offs**: `effective_hooks_path`'s invariant (the overrides are for config
  reads only) widens to `rev-parse`, which reads config and runs no configured program.
  The comment at the invariant says so.

### D17 — FR11 is a `SessionStart` hook
- **Decision**:
  - A new Claude Code hook, `.cwf/scripts/hooks/sessionstart-hooks-check`, declared
    with `# cwf-hook-event: SessionStart` and no matcher, so every source (`startup`,
    `resume`, `clear`, `compact`, `fork`) runs it. `startup`, `clear` and `compact`
    begin a context without the message. A `resume` or `fork` may already hold it; it
    is repeated there on purpose, because the hooks may have changed since.
  - `SessionStart` is added to the settings merge's accepted events in all four places
    that list them: the regex in `cwf-claude-settings-merge`'s `read_hook_directives`,
    that helper's header comment and its usage text, and
    `.cwf/docs/workflow/stop-hooks-framework.md` § the `event` rule.
  - The hook reads the payload's `cwd` and takes the root from `capture_git`
    `rev-parse --show-toplevel` run there: the work tree root, as the install uses, so
    a linked worktree is judged by its own `.githooks`. No `CLAUDE_PROJECT_DIR`
    fallback: a failure is `unknown`. It calls `hooks_state($root, config_env())`;
    when that is `on` or `stranded` it also calls
    `cwf_hook_copies($root, load_template_hashes($root))` (D19). An unreadable
    manifest or an empty expected set adds nothing (silent for the copies). It prints
    for `off`, for `stranded`, and for any copy not `ok`; the composition of those is
    FR11's own (`degraded` below), not a verdict the other callers share. The body is
    eval-wrapped; it always exits 0, printing nothing else (fail-open, silent).
  - The message is fixed text addressed to the user, and the agent is told not to act
    on it itself. No config value, path, hook name or git output; counts only. (The
    install, not this message, names each hook.)
    - `off`: CwF's git hooks are off in this clone, so the task stack will not follow
      branch switches; `cwf-manage update` switches them on. One opening sentence per
      `cause` ("no hooks path is set", "the environment overrides the hooks path",
      "the hooks path points elsewhere").
    - `degraded` (path `.githooks`, something not right): one sentence per status
      present, counts only:
      - a `missing` stub: "CwF's git hooks are missing from this checkout, so nothing
        of CwF's runs here"; a `missing` part only: "<n> of CwF's hook parts are
        missing, so they do not run"; fix for both `cwf-manage update`, or switch to
        a branch that includes CwF's hooks;
      - `modified`: "<n> of CwF's hook files differ from their recorded hashes";
        a stub "is still run by git", a part "is refused by the dispatcher"; fix: run
        `cwf-manage validate` and review. Never `cwf-manage update`;
      - `conflict`: "a file of this project's own occupies the place of CwF's hook, so
        CwF's hook does not run; see" `HOOKS_DOC`;
      - stranded: "<n> of this project's own git hooks in .git/hooks are not being
        run." For the unblocked ones: "`cwf-manage update` moves them into `.githooks/`
        so they run again, or says why it cannot." For the blocked ones (`excluded`,
        `moved`): "<m> cannot be moved automatically; see" `HOOKS_DOC`.
  - `cwf-manage update` is named only for `off`, `missing` and unblocked stranded
    hooks, never `git config core.hooksPath .githooks` (b FR11, owner decision at plan
    review).
  - A differing `50-repo-default` needs a content read FR11 does not make; the "or says
    why it cannot" keeps the stranded sentence true, and the install reports the reason
    (D18).
- **Rationale**: `SessionStart`'s stdout reaches the context once per context start,
  which is exactly FR11's cadence. The per-prompt injection would need state to say it
  once, and would lose it at compaction unless that state were cleared there.
- **Trade-offs**:
  - One more hashed hook script and one edited hashed helper.
  - The hook reads the harness's environment, not the Bash tool's. The
    `GIT_CONFIG_*` values the harness sets (`safe.directory`, a proxy) do not move the
    hooks path, so the two agree unless someone overrides the hooks path in the
    environment Claude Code was started from, which both inherit. The merge gate
    checks this live (b § Acceptance Criteria).

### D18 — FR12: the install moves stranded hooks, per hook, once the path is `.githooks`
- **Decision**:
  - 283.1's per-hook checks in `_hooks_collect` become one function,
    `_hooks_move_refusal($p, $path)`, returning undef or the reason: first
    `hook_blocked` (D16, the stat-only test, never re-coded here), then the checks
    that need the file or its content: a link dangling or not to a regular file (first
    install only; re-install candidates are regular files by definition), a differing
    `50-repo-default`, and a `.githooks/<hook>` that is not CwF's stub. Both modes use
    it:
    - first install (path not yet `.githooks`): a reason stops the whole step, as
      today; behaviour unchanged, `t/cwf-apply-artefacts-hooks.t` unchanged;
    - already `.githooks`: the candidates are `hooks_state`'s `stranded` list from
      `<common>/hooks` (never the configured path, so `.githooks/`'s own stubs are
      never candidates). A reason, the stub clash included, is a `log_warn` naming the
      hook (clamped with `_safe`) and saying it is not running and why; that hook is
      left, and the rest of the step runs.
  - A movable stranded hook goes through the existing move: copy to
    `.githooks/<hook>.d/50-repo-default`, the stub written, then the original renamed
    `<hook>.cwf-moved`, with 283.1's per-hook warning (review and commit it). Because
    the path is already `.githooks`, the config phase is skipped as today, so the
    rename runs in the removal phase directly after the write. An unlistable
    `<common>/hooks` (`unknown`/`unlistable`) is a warning and the step goes on.
  - **Dry run**: today the only "would rename" guard is in the config phase, which
    returns early when the path is already `.githooks`. Re-install mode gets its own
    guard in the removal phase: `--dry-run` reports each move and each refusal and
    renames nothing.
  - **Worktrees**: `<common>/hooks` is shared by every worktree but `.githooks/` is
    read per work tree, so a move made in one worktree leaves the others running
    nothing until it is committed. The whole-directory "not committed" warning does
    not fire once `.githooks/` is tracked, so re-install mode checks each new
    `50-repo-default` with the existing `_hooks_tracked` (a list-form `capture_git`
    `--literal-pathspecs ls-files -z`) and, when untracked, adds "other worktrees and
    clones will not run it until it is committed" to the existing per-move warning.
  - `INSTALL.md` § "4. Git hooks", "Fresh clones": `cwf-manage update` only; the bare
    `git config` line goes, with a sentence on why (it strands `.git/hooks`).
- **Rationale**: the owner's two conditions: the hook keeps running (moved to slot
  50), and the user is told (a warning per hook at the install, and FR11 at every
  context start until it is moved). One refusal function keeps first install and
  re-install from drifting.
- **Trade-offs**: `_hooks_collect` grows a second mode. The alternative, a separate
  sweep function, would duplicate the move and its checks.

### D19 — FR13: `cwf_hook_copies`, the one status of CwF's hook copies
- **Decision**: a new `CWF::GitHooks::cwf_hook_copies($root, $hashes)`, where
  `$hashes` is `load_template_hashes`'s result (the manifest, read once by the caller).
  - **Expected set**: every manifest key under `TEMPLATE_DIR` of the form `hook-stub`
    or `<hook>.d/<part>`, where `hook_kind($hook)` is `dispatched` and
    `is_cwf_part_name($part)`; every other key is ignored, never opened, never
    printed. For each part, the part's copy `.githooks/<hook>.d/<part>` and the stub's
    copy `.githooks/<hook>`, each once. Dest paths are composed from the validated
    `$hook`/`$part` and `HOOKS_DIR` only, never from the key's text.
  - **Status per copy** (`{ hook, kind => 'stub'|'part', dest, status, why }`),
    directories first, so nothing is ever opened through a link:
    - `lstat .githooks`: absent → every copy `missing`; a link → every copy
      `modified` (`why` = `symlinked directory`), nothing opened; exists and not a
      directory → every copy `conflict`; any other `lstat` error → every copy
      `modified` (`why` = the error, advice to check permissions);
    - `lstat .githooks/<hook>.d` for each part the same way (absent → that part
      `missing`; a link, not a directory or an error → that part `modified`);
    - each copy: `lstat` fails with `ENOENT` → `missing`; any other error →
      `modified` (permissions); otherwise its content through `copy_sha256` (below):
      a refusal (a link, a non-regular file, unreadable, oversize) → `modified`; a
      mismatch → `modified`, except at a stub path whose file lacks `STUB_MARKER`:
      `conflict`, unless it carries the dispatcher line → `ok`; a match → `ok`.
  - **`copy_sha256($path)`**, the one reader-and-hasher for files in `.githooks/`:
    `CWF::Common::read_regular($path, max => HOOK_COPY_MAX)` (no-follow,
    non-blocking, regular-file, size-bounded; its comment already names this use:
    "files an adversary can plant at a predictable path") then `sha256_hex`.
    `HOOK_COPY_MAX` is 64 KiB: CwF's stub and parts are a few hundred bytes, so the
    bound costs nothing and a branch cannot make a session start hash a large file.
    Returns `($sha, undef)` or `(undef, $why)`.
  - The dispatcher line becomes one constant, `dispatch_line($hook)`
    (`DISPATCHER . " $hook \"\$@\""`), which the install's hook-manager warning already
    prints today; both use it.
- **Callers**:
  - `sessionstart-hooks-check` (D17) → FR11's `degraded` sentences.
  - `CWF::Validate::Security::_githooks_violations`: iterates the copies first
    (`missing` → a violation naming `cwf-manage update`; `modified` with a hash
    mismatch → `sha256`, and with a `why` (a link, a non-regular or unreadable file, a
    symlinked directory) → `githooks`, the existing "symlink or not a regular file" or
    "unreadable" text; the `sha256` advice: "review the difference first; restore with
    cwf-manage update only once you know why it differs"; `conflict` → a `githooks`
    violation naming `HOOKS_DOC`). Its existing scan of what is present stays for what
    the expected set cannot name: a marked stub for a hook with no part and a
    `1N-cwf-*` part with no recorded template. That scan hashes through `copy_sha256`
    too, so `.githooks/` has one reader; `Security::_sha256` is then unused there.
  - The install's `_hooks_templates`: its template set becomes the expected set's keys
    (each still checked with `template_refusal` against its template file). A file in
    the template directory with no manifest entry still refuses the step, as today,
    as a consistency check, not a second definition.
- **Rationale**: one expected set and one status for the three readers (b NFR3); a
  path that a tracked manifest can only name, never steer (b NFR4); the existing safe
  reader, bounded, so a branch cannot hang, exhaust or redirect a session start (b
  NFR4). A symlinked directory stays a violation, as 283.1's check made it.
- **Trade-offs**: `compute_file_sha256` (reads whole, follows links) is not changed:
  it has other callers. `read_regular` reads whole rather than streaming; with the
  64 KiB bound that is the smaller choice, and it is already the codebase's reader
  for planted paths.

## System Design
### Component Overview
- `CWF::TaskStack` (new) and `CWF::SubtaskGate` (changed): 283's D1–D5.
- `task-stack`, `template-copier-v2.1`, `cwf-set-status`, `cwf-checkpoint-commit`,
  `.cwf/scripts/command-helpers/task-workflow.d/delete`, `CWF::TaskContextInference`, `/cwf-new-task`,
  `/cwf-new-subtask` (changed): 283's D5–D7, D12.
- `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack` (new): D15.
- `CWF::GitHooks` (changed: `hooks_state`, `stranded_hooks`, `config_env`) and
  `cwf-apply-artefacts` (changed: calls them; `_hooks_move_refusal`; the re-install
  move): D16, D18.
- `INSTALL.md` (fresh-clone advice): D18.
- `CWF::GitHooks` (`cwf_hook_copies`, `dispatch_line`) and
  `CWF::Validate::Security::_githooks_violations` (changed: expected copies first):
  D19.
- `.cwf/scripts/hooks/sessionstart-hooks-check` (new) and
  `cwf-claude-settings-merge` (changed: `SessionStart` accepted): D17.

### Data Flow
1. Checkout → stub → dispatcher → hash-verified part → `sync_head` → stack for HEAD,
   or exit 1 naming `task-stack sync`.
2. Session start (any source) → `sessionstart-hooks-check` → `hooks_state` (with
   `stranded_hooks`), then, when `on` or `stranded`, `cwf_hook_copies` → `off` or
   anything not right → fixed message in context; anything else → nothing.
3. `cwf-manage update` → `hooks-dispatch` step → `hooks_state` → first install as
   283.1; already `.githooks` → each stranded hook moved or reported (D18).
4. `cwf-manage validate` → `_githooks_violations` → `cwf_hook_copies` → a violation
   per copy that is not `ok`, then the existing scan of what is present.
5. Create, end, delete, inference: 283's data flow 1–4, unchanged.

## Interface Design
### `CWF::TaskStack`
283's interface, unchanged: `check`, `expected_for_head`, `with_lock`, `push_task`,
`pop_task`, `clear_stack`, `sync_head`, `create_allowed`, `end_guard`.

### `CWF::GitHooks` additions
- `config_env()` → hash of the `GIT_CONFIG_*` variables in `%ENV`.
- `hooks_state($root, \%env)` → `{ state => 'on'|'off'|'stranded'|'managed'|'unknown',
  cause => 'unset'|'env_override'|'elsewhere'|'git'|'unlistable'|undef, manager =>
  $label_or_undef, stranded => [ { name, kind, blocked } ], top, common, hooks_dir,
  raw }`. FR11 reads `state`, `cause` and the `stranded` counts.
- `stranded_hooks($dir)` → the list above (empty for an absent `$dir`), or undef when
  `$dir` cannot be read.
- `hook_blocked($dir, $name)` → `'excluded'|'moved'|undef`.
- `HOOKS_DOC` → the `INSTALL.md` section pointer.
- `cwf_hook_copies($root, $hashes)` → `[ { hook, kind, dest, status, why } ]`,
  `status` one of `ok`, `missing`, `modified`, `conflict`; empty when the manifest
  names no CwF hook template. `hooks_state` does not call it (D16).
- `copy_sha256($path)` → `($sha, undef)` or `(undef, $why)`, through
  `CWF::Common::read_regular` bounded by `HOOK_COPY_MAX` (64 KiB).
- `dispatch_line($hook)` → the documented line a hook manager's hook adds.

### `sessionstart-hooks-check`
Stdin: the `SessionStart` payload (`cwd` used, the rest ignored). Stdout: nothing, or
the fixed message. Exit: always 0.

### Data Models
`.cwf/task-stack` and `.cwf/task-stack.lock` as 283's design. No new stored state:
FR11 needs none.

## Constraints
- Core Perl only. New hashed files (the part template, the session hook) are recorded
  with owner-only modes; edited hashed files (`cwf-apply-artefacts`,
  `cwf-claude-settings-merge`, the module files) are refreshed through the hash-update
  procedure.
- Git reads in FR11 are list-form `capture_git` calls: `rev-parse` and `config --get`
  only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the rule, its
      callers, FR11.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? FR11 could, but it shares
      D16 with the install.

One signal; no further decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: the two `status_set` callers, create's refusal
      point, delete's step order, inference's correlation, `_hooks_collect`'s manager
      test and the preparation reads it depends on, the settings merge's four event
      lists, the creation skills' check after `git checkout -b`
- [x] Owner decisions: hook-manager silence confirmed; `cwf-manage update` the only
      fix, and no stranded hook left silently unrun (a-task-plan § Goal)
- [ ] Integration points added by D19: `_githooks_violations`'s scan, the install's
      `_hooks_templates`, the hook-manager warning's dispatcher line
- [ ] Integration points added by D18: `_hooks_collect`'s per-hook checks, the
      already-`.githooks` return before the removal phase, `INSTALL.md`'s fresh-clone
      advice

## Plan Review — design

Plan revision reviewed: `b8e8cea3d03fdfe6182e08cc4a4c6e489ff8c1ed`
Run key: `b8e8cea3d03f-1790338242`

### Improvements Review

**State**: findings

Summary: the shared hooks-state function now also loads the manifest and hashes CwF's hook copies, which only the session warning uses, so every install pays for them and can hit two unknown causes it has no rule for; the session hook should call the copy check itself. The new safe file hash should be one named function that the kept validate scan also uses

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/design/b8e8cea3d03f-1790338242/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new hook-copy status re-specifies the no-follow, non-blocking, regular-file safe open that CWF::Common::read_regular already provides with a size bound; the hooks_state interface section still lists the retired stranded state and lacks the copies field and the new unknown causes; the per-hook git ls-files tracked check names neither capture_git nor -z / --error-unmatch

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/design/b8e8cea3d03f-1790338242/misalignment.md`

### Robustness Review

**State**: findings

Summary: the new check of CwF's hook copies reads a symlinked .githooks or .d directory as healthy (validate catches that today) and treats a permission error as "missing" with the wrong fix; the install's response to an unreadable or part-less manifest is undefined, which is the normal upgrade case; the interface section still describes the old hooks-state result

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/design/b8e8cea3d03f-1790338242/robustness.md`

### Security Review

**State**: findings

Summary: the new hook-copy status check refuses links only at the last part of the path, so a branch that symlinks .githooks or a hook's .d directory makes the unsandboxed session-start check read outside the work tree, and validate drops its existing symlinked-directory violation; separately, a huge committed file is still hashed in full at every session start

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/design/b8e8cea3d03f-1790338242/security.md`

### Best-Practice Review

**State**: no findings

Summary: last round's over-promising session-start remedy is fixed; the new degraded-state message and the read-only, non-following, streamed hash reads of CwF's hook copies fit the hooks and Perl I/O sources; the Interface Design section still gives hooks_state the old 'stranded' state with no copies field, which contradicts the revised D16 and is outside this lens

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Built as designed, with deviations recorded in f. D12 (detached null) was missed in the
first cut and fixed after review. D15's `git worktree add` claim was measured true
(git 2.43).

## Lessons Learned
A per-worktree file needs per-worktree lookups; `find_base_dir` answers the main tree.
