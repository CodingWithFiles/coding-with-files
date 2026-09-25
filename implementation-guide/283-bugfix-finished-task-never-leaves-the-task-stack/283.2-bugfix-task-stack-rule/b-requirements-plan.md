# task stack rule - Requirements
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for task stack rule.

283's requirements
(`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/b-requirements-plan.md`)
already specify the stack rule: its
definitions, FR1–FR7, FR10 and NFR1–NFR5 bind this task and are **cited, not copied**,
because a stale copy here would be wrong. Numbering is kept, so `FR4` means the same
thing in both files; FR8 and FR9 are 283.1's and done. This file adds what the parent
does not hold: 283.1's outcome as it bears on the rule; FR11, the session-start
warning (owner decision 4); FR12, no stranded project hooks; and FR13, `validate`
reporting missing CwF hook copies, with "on" meaning present and matching (both owner
decisions at plan review). The decisions are in `a-task-plan.md` § Goal.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
**From 283, cited** (283's `b-requirements-plan.md` § Functional Requirements; each gist
names the requirement, the parent holds its full text and acceptance cases):
- **Definitions**: a line is a task dirname, or `DETACHED` as the last line only;
  **ended** is SubtaskGate terminality; **valid**, **corrupt**, **empty** and **out of
  step** as defined there.
- **FR1** — create, end, delete, manual push, peek, size and inference check the rule
  first: corrupt refuses, out of step warns, the clean return drops the sentinel. Manual
  pop, clear and list are exempt. The checkout update (FR3) and `sync` (FR6) do not
  refuse a corrupt stack: they replace it with the stack for HEAD, and warn naming what
  they replaced. They are the repair.
- **FR2** — a top-level task is created only onto an empty stack, a subtask only onto
  its parent; otherwise nothing is created.
- **FR3** — a deliberate branch checkout sets the stack for the new HEAD; a detached
  HEAD pushes `DETACHED`; a dirty tree gets a warning naming the files.
- **FR4** — the status change that ends a task pops it, and only from the top.
- **FR5** — deleting a task requires it on top and pops it; delete's own detach does not
  move the stack.
- **FR6** — manual push obeys FR2; peek and size check; pop and clear repair; `sync`
  applies FR3 for the current HEAD.
- **FR7** — inference takes the top; a corrupt stack gives `confidence: error`.
- **FR10** (283.2's share) — the stack's docs name `.cwf/task-stack`, its format, order
  and `DETACHED`, and state the rule in one place. The dispatcher's docs were 283.1's
  and are done, apart from FR12's change to the fresh-clone advice; the glossary entry
  for hook, part and slot is 283's (owner decision 3).

**Prohibitions carried from 283, restated in full** (a prohibition cut to a citation
reads as permitted):
- No operation skips, reorders, normalises or drops a stack entry to get past it.
- A refused operation changes nothing: not the stack, not the task tree, not a status.
- A git-internal HEAD move (rebase, bisect, a file checkout, CwF's own detach inside
  delete) never changes the stack except by the `DETACHED` frame.
- An unresolved stack line, branch name or file name is never echoed.
- The stack is never written through a link, and never committed.

**Added by 283.1's outcome:**
- **FR3a — the checkout part is a CwF part under 283.1's dispatcher.** It is named in
  CwF's slot range (`1N-cwf-*`), is refused by the dispatcher when it does not match its
  recorded hash, and is installed and verified by the same artefact and `validate`
  check as every CwF part.
  - If the part fails (the lock is held, the stack cannot be written, the part is
    refused), git's checkout still stands, so the part exits non-zero with a message
    naming `task-stack sync` as the repair.
  - *Acceptance*: installed by `cwf-manage update` in a temp repo; its template hash is
    recorded; it runs on checkout; a held lock gives the named repair and a non-zero
    exit. Tamper refusal is 283.1's, already tested, and follows from membership.

**New in 283.2:**
- **FR11 — A session is told when CwF's git hooks are not switched on.** Each time an
  agent session's context begins (a new session, a resume, `/clear`, a compaction, a
  fork), and only then, the session is told if the project's git would not run `.githooks/`: that
  the stack will not follow branch switches, and how the user switches the hooks on. It
  is never blocked, and nothing is changed for it.
  - **The state is one of these**, judged under the environment the session's own git
    commands run with (the harness's `GIT_CONFIG_*` included):
    - *on*: the effective hooks path is the project's `.githooks`, **and** every CwF
      hook copy is `ok` by FR13's status → silent. Owner decision at plan review: a
      path set with nothing to run "might be 'configured' but obviously nothing will
      run", so it is not *on*;
    - otherwise, with the path `.githooks`, one sentence per FR13 status present:
      - `missing` → nothing of CwF's runs here; fix `cwf-manage update`, or switch to
        a branch that includes CwF's hooks;
      - `modified` → a CwF hook copy differs from its recorded hash; for a stub, git
        still runs it; for a part, the dispatcher refuses it; fix: run
        `cwf-manage validate` and review. Never `cwf-manage update` here: it would
        overwrite the evidence, and a sha256 difference is surfaced, never smoothed;
      - `conflict` → something of the project's own occupies CwF's place, so CwF's
        hook does not run; see `INSTALL.md` § "4. Git hooks". Never `cwf-manage
        update` (the install skips the step here, so it cannot fix it) and never
        `modified` (it is not tampering);
    - *off*: the effective hooks path is unset, or an environment override moves it off
      `.githooks` → told;
    - *managed*: a hook manager owns the hooks path, in the three cases the install
      recognises (husky, the pre-commit framework, a hooks directory outside the
      repository) → silent, because the install already warned and the manager calls
      the dispatcher (owner decision 5; confirmed at plan review: "post install don't
      keep warning").
    - *stranded*: the hooks path is `.githooks`, but git's default hooks directory
      (`<git-common-dir>/hooks`, never the configured path) still holds an executable
      file under a git hook name (`CWF::GitHooks::hook_kind`), dispatched or excluded
      → told, because git runs none of them. Whether FR12 can move it only changes
      what the message says. A directory that cannot be listed is *unknown*.
    - *unknown*: git could not answer (absent, or an unreadable or invalid config), or
      the manifest of recorded hashes could not be read, or it records no CwF hook
      template (an empty expected set) → silent. A failed check is not reported as
      "off", and an empty set is never *on*.
    - The FR13 statuses and *stranded* can hold together; the message reports each.
  - **The message is advice for the user.** It is worded as the user's action, and the
    agent does not apply it: switching the hooks on lets files tracked in the repository
    run on every checkout, which is the owner's decision (`INSTALL.md` § "4. Git hooks").
    It names whether a path is set and whether an override moved it, or how many hooks
    are stranded, but never prints a path or a hook name. For every state it can fix,
    it names the one fix, `cwf-manage update`; never `git config core.hooksPath
    .githooks`, which on its own strands the project's hooks (owner decision at plan
    review). For stranded hooks the install cannot move (an excluded kind, or a
    conflict at slot 50 or `.cwf-moved`), it says so and points to `INSTALL.md` § "4.
    Git hooks".
  - *Acceptance*: a fresh clone with no `core.hooksPath` → told; the hooks path set to
    `.githooks` → silent; a `GIT_CONFIG_*` override that changes the hooks path → told;
    one that sets only other keys (the harness's `safe.directory`) → silent; a husky
    project, a pre-commit-framework project (hooks in `.git/hooks`, `core.hooksPath`
    unset) and a hooks path outside the repository → silent; git exiting with a code
    other than 0 or 1 → silent; an unlistable default hooks directory → silent; each
    of `startup`, `resume`, `clear`, `compact` and `fork` → told once (a resumed or
    forked context may already hold the message; it is repeated on purpose, since the
    hooks may have changed); a prompt after
    the start → nothing; the message contains no instruction addressed to the agent;
    the hooks path set by hand to `.githooks` with an executable `pre-commit` left in
    `.git/hooks` → told (stranded, one hook), naming `cwf-manage update`; an excluded
    executable hook (`reference-transaction`), and an executable `pre-commit` beside
    an existing `pre-commit.cwf-moved` → told, as not movable, pointing to
    `INSTALL.md`; a non-hook executable file in `.git/hooks` → silent; the path
    `.githooks` with no `.githooks/` → told (*missing*), naming `cwf-manage update` and
    switching branch; the stub present but the CwF part absent → told (`missing`); a
    CwF part edited by one byte → told (`modified`, refused by the dispatcher), naming
    `cwf-manage validate` and not `cwf-manage update`; the stub edited by one byte →
    told (`modified`, still run by git); a project's own `.githooks/post-checkout`
    without the stub marker or the dispatcher line → told (`conflict`), pointing to
    `INSTALL.md`; the same file calling the dispatcher → `ok`; a FIFO and a symlink at
    a CwF part path → `modified`, and the session start completes; an unreadable
    `script-hashes.json` → silent; *missing* and *stranded* together → both in one
    message; a project's own part in `.githooks/<hook>.d/` → no effect on the state.
  - A commit that predates the install still runs no hooks (283's constraint); FR11 now
    tells the session so, as *missing*, instead of staying silent.

- **FR13 — One status for CwF's hook copies, and `validate` reports every copy that is
  not `ok`.** Owner decision at plan review ("one function, two callers"). This
  extends 283.1's `validate` check (`_githooks_violations`), which today starts from
  what is present and so reports neither a missing stub nor a missing part.
  - **The expected set** has one definition, used by the install (its template set),
    `validate` and FR11: the template entries recorded in `script-hashes.json`. A key
    counts only when it has the form `<template dir>/hook-stub` or
    `<template dir>/<hook>.d/<part>` with `<hook>` a dispatched git hook name and
    `<part>` a CwF part name (`1N-cwf-*`); any other key is ignored, never opened and
    never printed. So a copy path is always `.githooks/<hook>` or
    `.githooks/<hook>.d/<part>`. The stub is expected for each hook with a part.
  - **Each copy's status**, taken with `lstat` first:
    - `ok` — a regular file (not a link) whose sha256 matches;
    - `missing` — absent, including when `.githooks/` is absent;
    - `modified` — a regular file whose sha256 differs, or a link, a FIFO or other
      non-regular file, or one that cannot be read. Only a regular non-link file is
      opened (without following links, without blocking), and it is hashed as a
      stream, never read whole;
    - `conflict` — `.githooks` exists but is not a directory, or a file without the
      stub marker sits at a stub path. Exception: a file at a stub path that carries
      the documented dispatcher line (`INSTALL.md` § "Hook managers") calls CwF's
      parts itself, so it is `ok` (owner decision 5 applied inside `.githooks/`).
  - **`validate`** (when the path is `.githooks`): `missing` → a violation naming the
    path and `cwf-manage update`; `modified` → a `sha256` (or `githooks`, for a
    non-regular file) violation whose advice is to review the difference first and
    restore with `cwf-manage update` only once it is understood (replacing 283.1's
    bare "Restore it with cwf-manage update"); `conflict` → a violation naming the
    conflict and `INSTALL.md` § "4. Git hooks". An empty expected set gives no result.
  - *Acceptance*: the path `.githooks`, no `.githooks/` → a `missing` violation per
    expected copy; the stub present, the part absent → one; all `ok` → OK; a project's
    own unmarked `.githooks/post-checkout` → one `conflict`, not `sha256`; the same
    file carrying the dispatcher line → OK; a symlinked part → `modified`
    (`githooks`); a crafted manifest key with `..` or an unknown hook name → ignored,
    not opened, not printed; the path not `.githooks` → no check (283.1's rule); a
    project's own parts → never checked.

- **FR12 — No project hook is silently left unrun.** Owner decision at plan review:
  "1) we need to move it so that it keeps working, and 2) we need to actively tell the
  user that it has happened."
  - When the install runs and the hooks path is already `.githooks`, it still moves
    each stranded hook (FR11's definition) from git's default hooks directory
    (`<git-common-dir>/hooks`, never the configured path) to
    `.githooks/<hook>.d/50-repo-default`, by 283.1's movability test, keeping the
    original as `<hook>.cwf-moved`.
  - Each move is reported as a warning, naming the hook, where it now runs from, and
    that the user should review and commit it (283.1's per-hook warning).
  - **Per hook, not per step.** On a first install 283.1's skip conditions stop the
    whole hooks step, which is safe because the path is never switched. Once the path
    is `.githooks` that would let one unmovable file block every later update of
    CwF's own parts. So here a hook that cannot be moved (an excluded kind, a dangling
    or non-regular link, a differing `50-repo-default`, an existing `.cwf-moved`), or a
    default hooks directory that cannot be listed, is reported as a warning naming the
    hook (clamped) and the reason, and left as it is; the rest of the hooks step runs.
  - Where a hook manager owns the path, nothing is moved (283.1's rule stands).
  - `INSTALL.md`'s fresh-clone advice names `cwf-manage update` only, not the bare
    `git config` (FR10).
  - *Acceptance*: hooks path `.githooks` set by hand, an executable `pre-commit` in
    `.git/hooks` → moved to slot 50, runs once per commit, original renamed, a warning
    naming it; a `.sample` → not moved; a non-executable hook → not moved; a
    different `50-repo-default` already present → not moved, warning that the hook is
    not running, and a changed CwF part template still installed in the same run; an
    excluded hook → not moved, warning, the rest of the step runs; `.githooks/`'s own
    stubs are never treated as project hooks; a second install → no change;
    `--dry-run` → reports the move, changes nothing.

### User Stories
- **As a** CwF user **I want** the stack to follow my work without my managing it **so
  that** skills invoked without a task number resolve my current task.
- **As a** user who breaks a task into subtasks **I want** ending a subtask to hand
  control back to its parent **so that** I resume the parent without naming it.
- **As a** user in a fresh clone **I want** to be told my hooks are off **so that** I
  do not find out from a stack that silently stopped following my branch switches.
- **As a** project with its own git hooks **I want** them moved, and to be told, when
  CwF's hooks path would leave them unrun **so that** my checks never stop silently.

## Non-Functional Requirements
### Performance (NFR1)
- 283's NFR1 (one resolution, one derivation, one compare, one terminality read per
  check). FR11 adds, per context start, the git reads of the hooks state (config and
  `rev-parse`) and, when the path is `.githooks`, one listing of the default hooks
  directory with a stat per entry, and a sha256 of each CwF hook copy (two small files
  today).

### Usability (NFR2)
- 283's NFR2: one new subcommand (`sync`); every refusal and warning names what is wrong
  and the repair. FR11's message is one short paragraph, once per context start, never
  per prompt.

### Maintainability (NFR3)
- 283's NFR3: one implementation of the rule, used by every operation.
- FR11 and 283.1's install share one definition of the hooks state: "switched on",
  "managed by a hook manager", "stranded" and "could not tell". FR11's stranded test
  and FR12's move share one definition of a stranded hook, and FR12 uses 283.1's
  movability test unchanged. Today the manager test is private to the install script;
  a second copy of it is a defect.
- FR11 and `validate` judge CwF's hook copies with one function (FR13's status), and
  the install, `validate` and FR11 take the expected set from one definition. A second
  copy of either is a defect.

### Security (NFR4)
- 283's NFR4: stack content is untrusted; a line reaches the filesystem only through
  the task resolver; messages are safe to show.
- FR11 reads configuration and lists one directory, `<git-common-dir>/hooks`. Per
  entry it only stats: it never opens, runs or prints what it finds, and only a count
  reaches the message. It also reads `script-hashes.json` and hashes CwF's own copies
  in `.githooks/` (owner decision at plan review, "presence and sha"), under FR13's
  rules: a copy path is built only from a validated manifest key, so no manifest
  content can point it elsewhere; each is `lstat`ed first and opened only when it is a
  regular non-link file, without blocking, and hashed as a stream; nothing is run, and
  nothing from the files or the manifest is printed. A branch controls these files, so
  a FIFO, a link or a very large file must neither hang nor exhaust the session start. (The manager test's bounded file read runs only when the path
  is not `.githooks`, so never alongside the listing.) FR12 moves hooks only from that
  same directory. FR11 calls git in list form with read-only commands, and
  never one that can run a configured program (a diff, textconv or credential helper,
  fsmonitor). Its message is fixed text: no config value and no git error output
  reaches it.
- FR11's code runs outside the Bash sandbox, as the harness's hooks do. It is recorded
  in `script-hashes.json` with an owner-only mode, and registered through the same
  settings merge as CwF's other hooks.

### Reliability (NFR5)
- 283's NFR5: the check and the change it permits happen under one lock hold; a refusal
  changes nothing; an interrupted operation completes when rerun.
- The checkout part behaves the same with the harness's `GIT_CONFIG_*` variables
  present as without them (283.1's E5 finding).
- FR11 fails open: a failed check never stops the session, and says nothing.
- Before any early repair of this repo's stack (a-task-plan Risk 1), its contents and
  inference's output are recorded, so the one-off below still has its starting state.
  The contents are already in 283's scratch as `task-stack.at-planning`.

## Constraints
- 283's constraints hold: core Perl only; hashed files through the hash-update
  procedure; the stack stays uncommitted; existing stacks are not migrated (this repo's
  is repaired once at testing-exec); the known absent-phase percentage defect is out of
  scope.
- Out of scope: the glossary entry (283's), an absolute-path stub (owner decision 1:
  not for now), and a sandbox write-deny on `.githooks` (owner decision 2: no).
- FR11 needs a context-start event CwF can register. The settings merge accepts only
  `Stop`, `SubagentStart`, `SubagentStop`, `PreToolUse`, `PostToolUse` and
  `UserPromptSubmit` today, and falls back to `Stop` with a warning for anything else.
  So either the merge learns `SessionStart` (a hashed file, through the hash-update
  procedure) or the per-prompt injection carries it with its own once-per-context
  state. Design chooses.
- Self-hosting: this repo's hooks path is already `.githooks` with no `.githooks/`, so
  once FR13 lands `cwf-manage validate` reports the missing copies here until the
  install into this repo runs. That is FR13 working, not a defect to smooth; the
  plans order the install so the window is short and record it. FR13 lands after
  FR3a's part template is recorded, so the expected set is never empty in this repo.
- Stated limit: FR11 speaks only to agent sessions; a human running git without an
  agent is told by the install and by `INSTALL.md` § "4. Git hooks".

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the rule, its
      callers, the session warning.
- [ ] **Risk**: Are there high-risk components that need isolation? No; 283.1 took the
      risky install.
- [ ] **Independence**: Can parts be worked on separately? FR11 could, but it is small
      and shares 283.1's definition.

One signal; no further decomposition.

## Acceptance Criteria
- [ ] AC1: 283's AC1 for FR1–FR7 and NFR4–NFR5, plus FR3a's, FR11's, FR12's and FR13's cases, pass as
      automated tests. Each case describing new behaviour is shown to fail against the
      unfixed code first.
- [ ] AC2: existing tests pass, changed only where they assert behaviour this task
      changes on purpose.
- [ ] AC3: the FR10 doc check holds (no `.cwf/current-task`, no bare-number example, no
      description that contradicts the rule), and `cwf-manage validate` is OK.
- One-off, at testing-exec, in this repo and a real session: the live stack (259, 275.1,
  275.2) is reported corrupt; checking out this branch makes it exactly `283`, `283.2`;
  inference on the branch is conclusive; the checkout part ran under the harness's
  environment.
- Merge gate (`.cwf/docs/conventions/session-hygiene.md` § "Hooks, agents and skills
  load at session start": a new hook cannot be tested live by the session that
  registers it): a fresh session in a clone with no `core.hooksPath` is told exactly
  once, and FR11 saw the same `GIT_CONFIG_*` environment as that session's git. Recorded
  at testing-exec with the evidence still needed if it cannot run there.

## Plan Review — requirements

Plan revision reviewed: `4d95ad42513ae7be98be115e7f23cfc51628882a`
Run key: `4d95ad42513a-1790337914`

### Improvements Review

**State**: findings

Summary: the session warning says a modified CwF hook copy must be reviewed, never restored by update, but validate's check (reused unchanged) says restore it with update, so one shared function would carry two opposite fixes; NFR3 also has a misplaced sentence

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/requirements/4d95ad42513a-1790337914/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new validate check for missing CwF hook copies works out the expected hook set from the hash manifest, while the install lists the template directory and the existing validate check starts from what is present, giving three definitions that can disagree; it also drops the existing rule that a project's own unmarked hook in .githooks is never flagged

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/requirements/4d95ad42513a-1790337914/misalignment.md`

### Robustness Review

**State**: findings

Summary: validate and the session warning name cwf-manage update as the fix for missing CwF hook copies, but the install still skips the whole hooks step when a project's own file sits at the stub path or .githooks is not a real directory, so the error never clears; a modified stub is wrongly described as not running; non-directory, symlinked, unreadable and empty-template cases have no defined state

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/requirements/4d95ad42513a-1790337914/robustness.md`

### Security Review

**State**: findings

Summary: the session-start check now hashes branch-controlled files under .githooks outside the sandbox, but nothing requires a regular-file check or a bounded read (a FIFO would hang session start), or that paths taken from the tracked hash manifest be checked before they are opened or printed

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/plan-reviews/requirements/4d95ad42513a-1790337914/security.md`

### Best-Practice Review

**State**: no findings

Summary: the requirements match the Claude Code hooks and security sources; the session-start hooks warning now names all five session-start sources and stays advisory, read-only and once per session start

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All FRs met and tested; FR11's merge gate stays open for 283 (g-testing-exec.md).

## Lessons Learned
No requirement covered a linked worktree's task tree; the review found the gap.
