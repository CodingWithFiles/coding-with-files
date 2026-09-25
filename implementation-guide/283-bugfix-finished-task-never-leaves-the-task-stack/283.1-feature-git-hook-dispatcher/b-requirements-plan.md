# git hook dispatcher - Requirements
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for git hook dispatcher.

This subtask carries parent 283's FR8 and FR9, the dispatcher half of FR10, and the
dispatcher lines of NFR4 and NFR5
(`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/b-requirements-plan.md`,
Finished and owner-signed), restated below as FR1–FR3 so this file can be executed
without the parent. It also lifts into requirements the dispatcher rules the parent
fixed later, in its design (D10, D11) and testing plan (TC-D, TC-I); each is marked
with its source. Everything else is this subtask's own narrowing, from its review. A
line here may narrow the parent's plans but not contradict them; a contradiction is a
defect here. The stack rule (parent FR1–FR7) is 283.2's and is out of scope.

"Hook" in this file always means a **git hook**, never a Claude Code hook (the
glossary's "hook"). A **part** is one executable in a hook's `.d` directory; a
**slot** is its two-digit prefix.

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
- **FR1 — One dispatcher runs each hook's parts in order** (parent FR8). For a git
  hook, the dispatcher runs the parts in `.githooks/<hook>.d/` in name order. A part is
  a regular, executable file whose name is two digits, a hyphen and a name made only of
  letters, digits, `_` and `-`, as `run-parts` names are. Anything else is not run (so
  `~`, `.orig` and similar leftovers are ignored). A file with a part's name that is
  not executable, or is not a regular file, is a failure. Each part receives the hook's
  arguments and its own copy of the hook's standard input. Every part runs, including
  after a part that exits without reading its input; the hook fails if any part
  failed, naming each one. A hook with no `.d` directory, or an empty one, succeeds.
  Slots follow `dh_installgsettings`'s 10/20/50/90. CwF's parts are
  `1[0-9]-cwf-<slug>`.
  - The dispatcher serves only git hooks whose input and output are safe to fan out
    to several parts. `proc-receive` (an interactive protocol) and
    `fsmonitor-watchman` (output parsed by git, often named directly by
    `core.fsmonitor`) are not dispatched.
  - *Acceptance*: parts run in name order; `10-cwf-x~` and `50-repo-default.orig` are
    not run; a non-executable part and a symlinked part are failures; a part sees the
    arguments and standard input; a failing part fails the hook, is named, and later
    parts still run; a part that exits at once without reading more than 64 KiB of
    input is followed by a part that still receives all of it (TC-D4); no `.d`
    directory, or no parts → the hook succeeds.
- **FR2 — Every CwF project gets the dispatcher, and keeps its own hooks** (parent
  FR9). Installing or updating CwF puts the dispatcher and CwF's parts in `.githooks/`,
  which is tracked. A hook the project already had (other than a git `.sample`) is
  moved to `.githooks/<hook>.d/50-repo-default` and still runs exactly once per event.
  A symlinked hook whose target is a regular file has that content copied there (owner
  decision); the report names the target. The install reports each move, so the user
  reviews it before committing; it never stages or commits anything itself. It records
  the previous hooks path. Running the install again changes nothing.
  - **Not taken over** (warning, saying how to call CwF's parts from there, and nothing
    changed): a hooks path owned by a hook manager (husky's `.husky/`; a hook written
    by the `pre-commit` framework), or one outside the repository. Whichever git config
    scope sets the path, local, global or system, the same rule applies to its value.
  - **The hooks step is skipped** (warning naming the hook and the repair; nothing
    changed; the rest of the CwF install carries on) when any hook would otherwise be
    lost or doubled: a dangling link, or a link to anything but a regular file (D11);
    a `.githooks/<hook>` that is not CwF's entry point; an existing
    `.githooks/<hook>.d/50-repo-default` with different content; or an existing
    `proc-receive` or `fsmonitor-watchman` hook.
  - A hook gets its entry point in `.githooks/` when it has a `.d` directory at install
    (D10). A project that adds a `.d` directory for a new hook re-runs the install.
  - The previous hooks path is recorded in the repository's local git config (D11),
    and only there. Once recorded it is never overwritten, so a later install cannot
    replace it with `.githooks`. Only local git config is ever written.
  - *Acceptance*: no hooks → dispatcher in place, CwF parts run; an existing hook → at
    slot 50, runs once per event, move reported; a symlinked hook → its target's
    content copied to slot 50 as a regular file; each skip case above → no change,
    warning, the rest of the install still runs; `.sample` files → not moved; a
    configured hooks path inside the repo → its hooks moved the same way; an absolute
    path equal to the default hooks directory → treated as inside (TC-I4); install run
    from a linked worktree → same result as from the main one; `.husky/`, a
    `pre-commit`-framework hook, a path outside the repo (including one set only in
    global config) → not taken over, warning; `.githooks/` present but
    `core.hooksPath` unset, as in a fresh clone → set, and reported; a second install
    → no change, and the recorded previous path is still the original.
- **FR3 — The dispatcher is documented where install is** (parent FR10, dispatcher
  half): the dispatcher, its slots, CwF-part verification, the move to slot 50, the
  recorded previous hooks path, how to activate the hooks in a fresh clone, and the
  stated limits below.
  - *Acceptance*: a reader of the install documentation can find each of those, how to
    activate a clone, and how to remove the dispatcher by hand.

### User Stories
- **As a** project with its own git hooks **I want** them to keep running after CwF is
  installed **so that** my checks are not lost.
- **As a** CwF maintainer **I want** CwF's hooks to run from one verified place **so
  that** later features (283.2's checkout part first) plug in without touching a
  project's own hooks.

## Non-Functional Requirements
### Performance (NFR1)
- Per hook event: no part is run more than once, and each CwF part is hashed once.
  Hooks with no `.d` directory get no entry point, so they cost nothing.

### Usability (NFR2)
- No new user command. Every refusal and warning names what is wrong and what to do.
  The install's report lists each hook moved, so the user reviews it before
  committing.

### Maintainability (NFR3)
- CwF-part verification reuses the existing manifest verification rather than a second
  walk of `script-hashes.json` (parent NFR3's reuse rule).
- The install is one more artefact in the existing install pipeline, with its
  dry-run, reporting and idempotence, not a separate installer.

### Security (NFR4)
- CwF's parts (`1[0-9]-cwf-<slug>`) are verified against `script-hashes.json` before
  they run. One whose hash does not match, which has no entry, or whose manifest cannot
  be read is refused, not run (D10). The dispatcher program and CwF's entry points in
  `.githooks/` are hash-recorded too, with owner-only permissions.
- Project parts are tracked but not verified. Two limits are stated and accepted:
  running a branch's own project hooks on checkout, and a hostile branch that changes
  a CwF file (dispatcher, entry point or part) and its hash together (D10).
- The dispatcher finds the `.d` directories and the manifest from the repository it
  runs in, never from a CwF-specific environment variable or an argument, and the
  manifest is the one in that same tree.
- The dispatcher runs only regular files matching the part rule in the hook's own `.d`
  directory, and follows no path taken from outside it. It accepts only the hook names
  FR1 dispatches (D10); any other name is refused without being echoed.
- Only names that pass the part rule are printed, so no message carries a control
  character.
- Every file and directory the install creates has no group or other write bit. A
  copied hook's mode is set, never copied from its source.
- Stated limit: a part's own output (stdout and stderr) is not filtered, and reaches
  whatever ran git, an agent's context included, as written.
- *Acceptance*: a CwF part with a wrong hash, with no manifest entry, and with an
  unreadable manifest → each refused and not run, a project part beside it still runs
  (TC-D6); an unknown hook name → refused, not echoed (TC-D5); a slot-50 copy from a
  group-writable source → created without group or other write.

### Reliability (NFR5)
- A failure part-way through install never leaves the project's hooks unreachable: an
  existing hook stays in place until the new setting that replaces it has been
  written (D11 step 6).
  - *Acceptance*: the config write failing → the originals still in place and still
    run, `core.hooksPath` unchanged (TC-I9).

## Constraints
- Core Perl only. Edited hashed files get `script-hashes.json` updates with recorded
  permissions restored.
- Tests use temp repositories; they never touch this repository's hooks or git
  config.
- Installing into this repository changes its `core.hooksPath` (owner: intended),
  recording the previous value.
- Stated limits (parent Constraints): removing the dispatcher is by hand (restore the
  recorded hooks path); on a commit that predates the install, `.githooks/` is absent,
  so no hooks run there, the project's own included, until that branch contains it.
- Stated limit (this review): `core.hooksPath` is per-clone local config and is never
  committed, so a fresh clone runs no hooks, the project's own moved hook included,
  until it is activated by running the install (FR2) or the one documented command
  (FR3).
- Out of scope: the stack rule, `CWF::TaskStack`, and the `10-cwf-task-stack` part
  (283.2).
- Owner decisions pending (scope widening, not applied): a glossary entry for git
  hook, dispatcher, part and slot; a session-start warning when `.githooks/` exists
  but the clone is not activated.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: dispatcher, install
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated
      by 283's decomposition
- [ ] **Independence**: Can parts be worked on separately? The install needs the
      dispatcher; not worth splitting

## Acceptance Criteria
- [ ] AC1: every *Acceptance* case in FR1, FR2, NFR4 and NFR5 passes as an automated
      test written before the code it tests (parent AC1: FR8 and FR9 are new code).
- [ ] AC2: `prove -r t/` has no new failures (the known `t/backlog-roundtrip-live.t`
      failure is pre-existing), and `cwf-manage validate` is OK.
- [ ] AC3: FR3's documentation is in place.
- One-off, recorded at testing-exec: the dispatcher is installed into this repository,
  its previous `core.hooksPath` recorded, and a checkout runs it.

## Plan Review — requirements

Plan revision reviewed: `54120c09c315d8f75ecf520cd1ba7db81d029db1`
Run key: `54120c09c315-1790326030`

### Improvements Review

**State**: findings

Summary: message-safety rule is already guaranteed by the part-name rule and contradicts naming failed parts; two reliability items repeat existing acceptance cases; design-sourced additions lack attribution

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/requirements/54120c09c315-1790326030/improvements.md`

### Misalignment Review

**State**: findings

Summary: bare "hook" clashes with the glossary's Claude-hook meaning, and requirements carried over from the parent's design and implementation plans would count as defects under the plan's own parent-wins rule

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/requirements/54120c09c315-1790326030/misalignment.md`

### Robustness Review

**State**: findings

Summary: hook-dispatcher requirements leave untestable reliability/security claims, collisions with existing .githooks content, unguarded re-recording of the prior hooks path, hooks-path scope/absolute-path classification, and protocol hooks (proc-receive, fsmonitor-watchman) unspecified

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/requirements/54120c09c315-1790326030/robustness.md`

### Security Review

**State**: findings

Summary: dispatcher not hash-registered, created hook files lack a no-group/other-write rule, symlink targets can be non-regular or outside the repo, manifest location could be steered by environment, prior hooks path store unspecified, and part output reaching agents is not named as a limit

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/requirements/54120c09c315-1790326030/security.md`

### Best-Practice Review

**State**: findings

Summary: core.hooksPath is per-clone local config, so a fresh clone of a CwF project silently runs no hooks, the project's own moved hook included; the plan neither states this limit nor documents how to activate a clone

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/requirements/54120c09c315-1790326030/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every acceptance case in FR1, FR2, NFR4 and NFR5 maps to a passing TC (g-). The
manager-owned case of FR2 changed: the path is left to the manager, which must call
the dispatcher itself. That change awaits owner confirmation.

## Lessons Learned
See `j-retrospective.md`.
