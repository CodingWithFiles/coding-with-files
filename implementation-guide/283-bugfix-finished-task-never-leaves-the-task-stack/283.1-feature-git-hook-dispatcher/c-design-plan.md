# git hook dispatcher - Design
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.1
- **Review Anchor**: d7f1bcf7312be292613aac8f46f3ff836aece9a6
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for git hook dispatcher.

This design narrows the parent's D10 (dispatcher) and D11 (install) in
`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/c-design-plan.md`
to this subtask's requirements (`b-requirements-plan.md` FR1–FR3). The parent's
decisions stand except where a decision below says **Changes parent**, which gives the
reason. "Hook" means a git hook throughout.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### E1 — Three pieces: a program, a stub, an install strategy
- **Decision**:
  - **The dispatcher**: `.cwf/scripts/command-helpers/cwf-git-hook-dispatch` (Perl,
    hash-recorded, `0500`), as parent D10.
  - **The stub**: one template, `.cwf/templates/install/githooks/hook-stub`
    (hash-recorded, `0400`). It is copied to `.githooks/<hook>` for every hook in use
    (E4). It is `sh`: a fixed marker comment, `# cwf-git-hook-stub`, then
    `exec .cwf/scripts/command-helpers/cwf-git-hook-dispatch "${0##*/}" "$@"`.
  - **CwF's parts**: their sources live at
    `.cwf/templates/install/githooks/<hook>.d/1[0-9]-cwf-<slug>`, each hash-recorded.
    283.1 ships none; 283.2 adds the first.
  - **The install**: a `hooks-dispatch` strategy in `cwf-apply-artefacts` (E4).
- **Rationale**:
  - The logic stays under `.cwf/`, where `cwf-manage validate` checks it;
    `.githooks/` holds only copies.
  - One stub serves every hook, so a hook moved from the project needs no stub of its
    own.
  - The marker lets a later install tell an older CwF stub from a project's own file
    (E4).
  - `.cwf/templates/install/` is where an install artefact's source already lives
    (`claude-md-preamble.md`), and it is on the source allowlist.
- **Changes parent** D10's "a stub per hook, execing the dispatcher with its own
  name": one shared stub, which is simpler, and which `validate` can check (E3).
- **Trade-offs**: the hook name comes from `$0`. The dispatcher checks it against its
  allowlist (E2), and whoever controls `$0` already controls what runs.

### E2 — The dispatcher
- **Decision**:
  - **Root**: derived from the dispatcher's own location (`FindBin`, three levels
    up). `.githooks/` and `.cwf/security/script-hashes.json` are read from there. No
    environment variable and no argument selects either (NFR4). git runs hooks at the
    top of the worktree, so the stub's relative `exec` resolves in a linked worktree
    as in the main one. A hook manager can call the dispatcher directly with
    `<hook> "$@"` (E4 phase 2).
  - **Hook name**: accepted only if it is on a fixed list: githooks(5) less
    `proc-receive` and `fsmonitor-watchman` (FR1). Any other name gets a fixed
    message that does not echo it, and exit 2.
  - **Parts**:
    - `opendir` of `.githooks/<hook>.d/`; a missing directory means no parts.
    - A name is kept if it matches `\A[0-9]{2}-[A-Za-z0-9_-]+\z`; the kept names are
      sorted bytewise.
    - A kept name that `lstat` shows is not a regular file, or is not executable, is
      a failure (FR1).
    - A name that fails the pattern is never printed (NFR4).
  - **Standard input**: read once, raw, before any part runs. When stdin is a
    terminal (`-t STDIN`), it is treated as empty input, so a run by hand does not
    block.
  - **Execution**:
    - A `1[0-9]-cwf-*` part is verified (E3) immediately before it runs, not in an
      earlier pass. So a project part in an earlier slot cannot swap a CwF part that
      has already been checked.
    - Each part runs as a child, through `fork` and `exec`, with the hook's arguments.
      Its input comes through a pipe.
    - `SIGPIPE` is ignored, and `EPIPE` on the write is not a failure.
    - The child inherits stdout and stderr, and calls `POSIX::_exit` after a failed
      `exec`.
    - A non-zero exit or a signal is a failure.
  - **Result**: every part runs. The dispatcher exits 0 if none failed. Otherwise it
    prints one line per failed or refused part, naming it and its status, and exits 1.
- **Rationale**: parent D10, with E3's change to how CwF files are verified.

### E3 — CwF files are verified against their templates' recorded hashes
- **Decision**:
  - **At run time**, the dispatcher verifies each CwF part before running it:
    - The part must match, by sha256, its source under
      `.cwf/templates/install/githooks/`.
    - The expected hash is the source's recorded entry in `script-hashes.json`,
      looked up with `CWF::Validate::Security::verified_paths`. That function is
      changed to map each verified path to its sha256. Its one caller,
      `cwf-manage:844`, tests only truthiness and is unaffected.
    - The actual hash comes from `CWF::ArtefactHelpers::compute_file_sha256`.
    - A mismatch, a source with no entry, or a manifest that cannot be read or
      parsed refuses that part.
    - Project parts are not verified.
  - **At `validate` time**, a new check in `CWF::Validate::Security` covers the
    `.githooks/` copies, but only when the effective `core.hooksPath` resolves to
    `.githooks`:
    - every regular file directly in `.githooks/` must match `hook-stub`'s recorded
      hash;
    - every `1[0-9]-cwf-*` part must match its template's recorded hash.

    A mismatch is a `sha256` violation, like any other (surface it, never smooth
    it). A copy that is absent is not a violation.
  - **The stub is not checked at run time.** By the time the dispatcher could check
    it, the stub has already run. A run-time check would be self-attestation that
    catches only harmless drift.
- **Changes parent** D10, which looked the `.githooks/` part up under its own path:
  - Recording `.githooks/` paths in `script-hashes.json` would make `validate` report
    a missing file in every project whose hooks step was skipped. `validate` checks
    every recorded path for existence (`Security.pm:128-135`).
  - Recording the templates, and checking the copies only where they are in use,
    gives the integrity signal NFR4 asks for without that false positive.
- **Trade-offs**: the stated limit is unchanged. A hostile branch that edits a copy,
  its template and the recorded hash together passes.

### E4 — Install: the `hooks-dispatch` strategy
- **Decision**:
  - **Manifest entry** `git-hooks`: `kind: hooks-dispatch`,
    `source: .cwf/templates/install/githooks/`, `dest: .githooks/`, like its siblings.
    The strategy is mapped only in an `@INVENTORY` row and a `%STRATEGY` entry.
  - **Allowlists**: `.cwf/templates/` already covers the source. `.githooks/` is added
    to the dest allowlist **for the `hooks-dispatch` strategy only**. Every other
    strategy is still refused there. This is done in `cwf-apply-artefacts` and in
    `Security.pm`, which mirror each other, because `git` runs whatever lands there.
  - **git calls**: every one goes through `CWF::Common::capture_git`.

  **Phases.** The strategy plans every action first and then acts, so a skip case
  found late changes nothing:
  1. **Resolve.**
     - Read the effective `core.hooksPath`, from any scope. A relative value is
       resolved against the toplevel.
     - Take the hooks directory from `git rev-parse --git-path hooks`. Take the
       toplevel and the common dir too.
     - Run each through `Cwd::realpath`. A hooks directory that does not exist has
       nothing to move.
     - A path inside the toplevel or the common dir counts as inside, so an absolute
       path to `.git/hooks` is inside.
     - `lstat` `.githooks/` and each existing `.githooks/<hook>.d/`. If any of them is
       a symlink or not a directory, **skip** (below).
  2. **Manager-owned or outside.** This applies when the hooks directory is outside
     the repository, has a `.husky` path component, or holds a hook carrying the
     `pre-commit` framework's generated-file marker. The marker string is confirmed
     against a hook the framework really writes, when the fixture is built.
     - Hooks, stubs and config are left unchanged.
     - CwF's parts are still written to `.githooks/<hook>.d/`.
     - The warning gives the one line for the manager's hook to run:
       `.cwf/scripts/command-helpers/cwf-git-hook-dispatch <hook> "$@"`.
  3. **Collect** the hooks to move, unless the path already resolves to
     `.githooks`.
     - **Collected**: entries of the hooks directory that are on E2's name allowlist
       and executable. Each must be a regular file, or a symlink whose `realpath`
       target is a regular file.
     - **Left in place and reported**: every other entry, including a `.sample`, a
       non-executable (disabled) hook, and a name that is not a hook.
     - **Skip the hooks step** if any of the following holds. The warning names the
       hook and the repair, nothing is changed, and the rest of the install carries
       on (FR2).
       - A collected name is a dangling link, or links to anything but a regular
         file.
       - The hooks directory holds a `proc-receive` or `fsmonitor-watchman` hook.
       - `.githooks/<hook>` exists without the stub marker.
       - `.githooks/<hook>.d/50-repo-default` exists and differs from the content
         to be copied.
     - **Warned about, but still moved**: a collected hook whose content mentions
       `$0`. It will see `50-repo-default` as its name, and its own directory as the
       `.d`.
  4. **Write**, comparing each target first and logging each write.
     - **Source gate**: first, every template source must match its recorded
       `script-hashes.json` entry. If any does not, the step refuses, as the
       existing copying strategies refuse a source that does not match its pin
       (`cwf-apply-artefacts:508-515`). `script-hashes.json` is this entry's pin, so
       it needs no second `files` map.
     - **Directories**: `.githooks/` and each `<hook>.d/` are created by the
       strategy, `0700`, before any file is written. They are not left to
       `atomic_write_text`'s `make_path`, which follows the umask.
     - **Stubs** are written for every hook with a template `.d` directory, every
       hook being moved, and every existing `.githooks/<hook>.d/`. An existing stub
       that carries the marker but differs is an older CwF stub, and is rewritten.
     - **CwF's parts** come from the source. A `1[0-9]-cwf-*` part in `.githooks/`
       that has no template any more is removed, and the removal logged.
     - **Moved hooks**: each one's content goes to `50-repo-default`. For a symlink
       it is the target's content, and the log names the target.
     - **Modes**: every file is written through `atomic_write_text`: stubs and parts
       `0500`; `50-repo-default` `0700`, set rather than copied.
  5. **Configure** local git config only:
     - set `cwf.previousHooksPath` to the previous `core.hooksPath`, if there was one
       and the key is not already set;
     - then set `core.hooksPath=.githooks`;
     - then **re-read the effective value**. If it does not resolve to `.githooks`, a
       worktree-scope value, `GIT_CONFIG_*` or `-c` is overriding it. Warn, and stop
       before phase 6.
  6. **Remove** the moved originals, only after phase 5 confirmed the path. An
     original that git tracks is not removed. It is reported for the user to delete
     in a commit, because other clones still point at it.

  **Failure and re-runs.**
  - A write or `git config` failure in phases 4–6 logs an error and returns
    `$EXIT_PATH`, as the existing strategies do (`cwf-apply-artefacts:487`).
  - Every write is atomic and compared first, so a re-run after a partial phase 4
    converges.
  - `--dry-run` logs phases 3–6 and does none of them.
  - Nothing is staged or committed.
  - A second run finds every comparison equal and logs "already up to date".

  **Clones and worktrees.**
  - A fresh clone (`.githooks/` present, `core.hooksPath` unset) has nothing to move,
    so phases 4–5 just set the path.
  - Run from a linked worktree, `git config` writes the common config. A relative
    `.githooks` resolves per worktree (measured at 283's planning).
- **Changes parent** D11:
  - Its "an existing, different `50-repo-default` → warn and leave both" becomes a
    skip. Keeping the original in place and then switching the path would make it
    unreachable, which NFR5 forbids.
  - Only executable, allowlisted hooks are moved.
  - Tracked originals are kept.
  - Phase 6 is gated on the re-read.
  - Stubs come from one template, and stale CwF parts are pruned.
  - The previous path is never overwritten.
- **Changes b** FR2's "not taken over … nothing changed": a manager-owned project now
  gets CwF's parts in `.githooks/<hook>.d/`, and a line to call them. Its own hooks
  and config are still unchanged. Without this, FR2's "says how to call CwF's parts
  from there" has nothing to call.
- **Trade-offs**:
  - A new project hook, under a hook with no stub, needs the install to be re-run
    (FR2 states this).
  - A global `core.hooksPath` outside the repository stops the hooks step in every
    project. That is correct, but it is a warning on every update.

### E5 — Self-hosting and the a-plan's open decisions
- **Decision**:
  - 283.1 ships no stub, because no hook has a CwF part yet. 283.2's first part brings
    `post-checkout`'s stub, with no manifest change.
  - At testing-exec:
    - An **untracked** probe part, `.githooks/post-checkout.d/90-probe`, is created.
    - The install is applied to this repository. Its `core.hooksPath` is an absolute
      path to `.git/hooks`, which holds only samples, so nothing moves. The old value
      is recorded, and a `post-checkout` stub is written for the probe's `.d`.
    - A checkout then proves the dispatcher runs.
    - The probe and the stub are removed afterwards.
- **Rationale**: this answers both of `a-task-plan.md`'s open questions. It also
  exercises FR2's "re-run the install for a new `.d`" path. A project part is exactly
  what the dispatcher runs without verification.

### E6 — Documentation (FR3)
- **Decision**: a git-hooks section in `INSTALL.md`, with a pointer from
  `.claude/skills/cwf-init/SKILL.md` step 6b, where `cwf-apply-artefacts` runs. It
  covers:
  - the dispatcher, its slots and verification;
  - the move to slot 50, what is left in place, and the skip cases;
  - `cwf-git-hook-dispatch`'s direct-call line, for hook managers;
  - `cwf.previousHooksPath`;
  - activating a fresh clone (`git config core.hooksPath .githooks`, or re-running
    the install);
  - removal by hand;
  - the stated limits, including a moved hook that relies on `$0`.

  `docs/conventions/design-alignment.md` §1 gains a `.githooks/` row and an
  install-template row (`.cwf/templates/install/`); its Template row names only
  `pool/`.
- **Trade-offs**: the glossary entry and a session-start warning for an unactivated
  clone are owner decisions, not applied (b Constraints).

## System Design
### Component Overview
- **`cwf-git-hook-dispatch`**: checks the hook name, then verifies and runs the parts.
- **`hook-stub`** (template) → `.githooks/<hook>`: the entry point git runs.
- **`hooks-dispatch` strategy**: plans and applies the install, and records and sets
  config.
- **`CWF::Validate::Security`**: `verified_paths` returns path → sha256. A new
  `.githooks/` copy check runs when the copies are in use.

### Data Flow
1. A git event runs `.githooks/<hook>` (the stub), which `exec`s the dispatcher with
   `<hook> args…`. A hook manager calls the dispatcher directly.
2. The dispatcher checks the name, reads the manifest, lists the parts and reads
   stdin. For each part, it verifies the part if it is CwF's, then runs it. Then it
   exits with the overall status.
3. `cwf-manage update`, or init step 6b, runs `cwf-apply-artefacts`, which runs
   `hooks-dispatch`: resolve → manager/skip checks → source gate → write → config →
   re-read → remove.

## Interface Design
### `cwf-git-hook-dispatch <hook> [args…]`
- stdin is passed to every part.
- Exit codes:
  - 0: every part succeeded, or there were none;
  - 1: one or more parts failed or were refused;
  - 2: bad hook name.

### Data Models
- Manifest entry `git-hooks`: `{id, kind: hooks-dispatch, source, dest}`.
- Local git config: `core.hooksPath=.githooks`, and
  `cwf.previousHooksPath=<old value>`, written at most once.
- `script-hashes.json`: new entries for the dispatcher and `hook-stub`, and, from
  283.2, each part template.

## Constraints
- Core Perl only (`FindBin`, `Cwd`, `POSIX`, `Fcntl`). git is called through
  `CWF::Common::capture_git`.
- No `.githooks/` path is recorded in `script-hashes.json` (E3).
- Tests build temp repositories with `CWFTest::Fixtures`, and never touch this
  repository's git config.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: the dispatcher and
      its install
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated
      by 283's decomposition
- [ ] **Independence**: Can parts be worked on separately? The strategy needs the stub
      and the dispatcher; not worth splitting

## Validation
- [ ] Design review completed
- [ ] Every FR and NFR in `b-requirements-plan.md` maps to E1–E6
- [ ] Integration points checked in code:
  - `@INVENTORY` and `%STRATEGY` (`cwf-apply-artefacts:83-118`);
  - the prefix lists (`cwf-apply-artefacts:60-71`, `Security.pm:57-68`);
  - `verified_paths` (`Security.pm:205`) and its one caller (`cwf-manage:844`);
  - `capture_git` (`CWF/Common.pm:386`).

## Amendments (implementation-plan review)
These amendments came out of the review of `d-implementation-plan.md`. Each one
overrides the E-section it names.

- **A1 (E2, E4 phase 3): push-time hooks are not dispatched.** githooks(5) says
  `pre-receive`, `update`, `post-receive`, `post-update` and `push-to-checkout` run in
  `$GIT_DIR`, not at the toplevel. The robustness reviewer measured that a relative
  `core.hooksPath=.githooks` does not reach them, so the stub's relative `exec` would
  fail too. Consequences:
  - These names join `proc-receive` and `fsmonitor-watchman` off the dispatcher's
    allowlist.
  - An executable one in the old hooks directory is a skip case.
  - E6 states the limit.
- **A2 (E3, `validate` check): only what CwF owns is checked.** When the effective
  `core.hooksPath` resolves to `.githooks`, the `validate` check covers two things:
  - any `.githooks/<name>` whose content, symlinks followed, carries the stub marker.
    It must be a regular file and match `hook-stub`'s recorded hash. A marked symlink
    is a violation, because CwF never writes one.
  - every `1[0-9]-cwf-*` entry in any `.githooks/<hook>.d/`. It must be a regular
    file, reached without a symlinked `.githooks/` or `.d`, and match its template's
    recorded hash.

  A project's own hooks, a `README` and leftover temp files carry no marker and are
  not checked. So a project that already used `.githooks` gets no false `sha256`
  violations.
- **A3 (E4 phases 1 and 5): git config overrides in the environment stop the hooks
  step.** `capture_git` scrubs these before running git (`CWF/Common.pm:320-325`):
  - `GIT_CONFIG_PARAMETERS`;
  - `GIT_CONFIG_COUNT`, with its `GIT_CONFIG_KEY_<n>`/`GIT_CONFIG_VALUE_<n>` pairs;
  - `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM` and `GIT_CONFIG`.

  Because of the scrub, neither the phase-1 read nor the phase-5 re-read can see what
  the user's own git sees. If any of these variables is set in the helper's own
  environment, phase 1 skips the hooks step and names the variable. The phase-5
  re-read still catches a worktree-scope value, which lives in a file.
- **A4 (E4 allowlists): the `.githooks/` dest exception is keyed on the writer, not
  on a field.** Nothing reads the manifest's `kind`; `@INVENTORY`'s `id` picks the
  strategy. So:
  - `cwf-apply-artefacts` grants the exception when the entry's `@INVENTORY` strategy
    is `hooks-dispatch`.
  - `Security.pm`, which has no inventory, requires `id` = `git-hooks` together with
    `kind` = `hooks-dispatch`.
  - Any other entry with a `.githooks/` dest is refused in both.

## Plan Review — design

Plan revision reviewed: `699ee82141c90e9e88a7ad76f22b99296e5bff0d`
Run key: `699ee82141c9-1790326419`

### Improvements Review

**State**: findings

Summary: a manifest hooks list ships a git-hook stub with no parts behind it, against the requirement that only hooks with a parts directory get an entry point; run-time stub hash check detects only benign drift after the stub already ran, duplicating the install-time comparison

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/design/699ee82141c9-1790326419/improvements.md`

### Misalignment Review

**State**: findings

Summary: hooks install entry adds a manifest field nothing reads (siblings use kind), skips the source-hash pin every other copying strategy checks, and design-alignment §1 has no row for install templates; git calls should name capture_git

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/design/699ee82141c9-1790326419/misalignment.md`

### Robustness Review

**State**: findings

Summary: a CwF upgrade that changes the shared hook stub gets it treated as foreign so every hook is refused; retired CwF parts are never pruned and fail every event; a worktree-scope hooksPath defeats the local config write and the install then deletes the still-active hooks; non-executable or non-hook files get moved and enabled; moved hooks that rely on $0 break silently

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/design/699ee82141c9-1790326419/robustness.md`

### Security Review

**State**: findings

Summary: stub verification is post-hoc self-attestation and validate no longer covers the .githooks copies; the .githooks/ dest prefix is opened to every strategy; install writes follow a symlinked .githooks or .d dir outside the repo; atomic_write_text creates parent dirs under umask, not the stated 0700

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/design/699ee82141c9-1790326419/security.md`

### Best-Practice Review

**State**: findings

Summary: projects where husky or the pre-commit framework owns the hooks get no route to run CwF's hook parts - install stops before writing them and stub verification refuses any call not made through a .githooks stub, contradicting the one-hook-slot rule that other checks run inside the owning framework

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/design/699ee82141c9-1790326419/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held. The changes made in exec (see f- and g-):
- moved originals are renamed `<hook>.cwf-moved`, not deleted;
- `reference-transaction` and `pre-auto-gc` are excluded;
- A3 is narrowed: the step is skipped only when an environment override changes
  `core.hooksPath`;
- no `/bin/sh` fallback, because `execvp` already does it;
- the shared facts moved into a new module, `CWF::GitHooks`.

## Lessons Learned
See `j-retrospective.md`.
