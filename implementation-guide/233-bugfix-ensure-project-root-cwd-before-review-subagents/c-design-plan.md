# ensure project-root cwd before review subagents - Design
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.2

## Goal
Design a guidance-only fix: instruct the harness to reach the project root — via one
standalone `cd` — before it launches any review subagents, and record the general rule
that launching a subagent from a non-root cwd invites permission-prompt friction.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Root Cause (why the bug happens)
A launched subagent **inherits the launcher's current working directory**. When the
harness launches the review MAP from a directory that is not the project root, each
reviewer subagent then runs its Bash tool calls as a compound `cd <root> && <cmd>`. The
harness's permission matcher requires *each* subcommand of a compound line to match an
allow rule independently; the `cd <root>` segment matches none, so **every** subagent
Bash call raises a fresh blocking permission prompt. Launching from the project root once,
up front, means subagents inherit cwd = root and their Bash calls carry no `cd` prefix —
so they match the read-only allowlist and raise no prompt.

## Key Decisions

### KD1 — Fix is guidance text, not a new script (Architecture Choice)
- **Decision**: No new helper script. CWF skills are model instructions; the harness
  itself issues the `cd`. The fix is imperative instruction text at the launch points plus
  one shared convention section.
- **Rationale**: The harness cannot be made to `cd` by a helper it would run *after*
  already being in the wrong place; the correction must be an instruction the model
  follows *before* the launch. Simplest thing that can work; fully reversible (text).
- **Trade-offs**: Relies on model adherence (see Risk R1 in the plan) rather than
  mechanical enforcement — accepted, and covered by behavioural validation.

### KD2 — Single canonical section, referenced from each launch point (resolves open decision 1 & 2)
- **Decision**: Add one new section, **"Launch subagents from the project root"**, to
  `.cwf/docs/conventions/shell-hygiene.md`. It carries *both* the general advice
  (deliverable 2) and the actionable preflight recipe (deliverable 1). Each review-MAP
  launch point gets a one-line pointer to it rather than a copied recipe.
- **Rationale**: `shell-hygiene.md` already owns "prompt-free, portable command idioms"
  under the harness and already documents the sibling case `cd "$(git rev-parse
  --show-toplevel)"` tripping a prompt — this is the same family. One source of truth
  satisfies the design-alignment convention and progressive disclosure; three copies would
  drift (plan Risk R2).
- **Trade-offs**: A reader at a launch point must follow one link for the full rationale —
  acceptable; the launch-point pointer states the action inline.
- **Rejected**: `cwf-agent-shared-rules.md` — that doc governs the *subagents'* own
  behaviour, but this is a *caller-side* (launcher) concern; wrong audience.

### KD3 — Target the **worktree root**; detect from context, correct via a quoted standalone `cd` (resolves open decision 3)
- **Decision**: The preflight target is the **git worktree root** — the root of the tree
  the harness is actually operating in — **not** the injected `CWF PATHS` `project_root`.
  Every phase already runs `.cwf/scripts/command-helpers/context-manager location`, whose
  output prints both `Git worktree root` and `Current directory`; the harness compares
  those two. If they differ, it corrects with a single standalone **`cd "<worktree-root>"`**
  Bash call — quoted absolute literal path, **no** command substitution, **not** compounded
  with any other command or with the Agent launch.
- **Rationale (worktree correctness — from plan review)**: `CWF PATHS` `project_root` is the
  **MAIN** repo root, resolved worktree-invariantly via `find_git_root` (`--git-common-dir`,
  Task 173). Blindly `cd`-ing there would move the launcher *out of a linked worktree into
  the main tree*; the changeset reviewers (impl-exec / testing-exec) run cwd-sensitive
  `git show`/`git diff` and would then review the wrong tree — a correctness hazard, not
  mere friction. The **worktree root** equals `project_root` in the common (non-worktree)
  case and equals the worktree's own toplevel inside one, so it is correct in both. The
  value comes from the already-run `context-manager location` output — trusted, no new
  command, no `$(…)` substitution (which shell-hygiene flags as prompt-tripping and which
  the security reviewer flags as prompt-injection surface). Quoting survives a path with a
  space/metacharacter (FR4(a) hygiene).
- **Trade-offs**: One standalone `cd` is one approval that then sticks for the whole turn
  (`cd` is not in the read-only allowlist, so the claim is "one prompt", not "zero"). The
  check is **conditional** (only `cd` when cwd ≠ worktree root) so an already-correct
  launcher adds no prompt at all — an unconditional `cd` would reintroduce one prompt every
  MAP, defeating the goal.

### KD4 — Scope: broad advice, concrete preflight before every launcher-side fan-out (resolves open decision 4)
- **Decision**: The general advice in shell-hygiene is stated for **any** subagent launch
  (deliverable 2's breadth). The concrete preflight pointer is placed at the three
  skill-instruction surfaces that fan out to subagents — the plan-review MAP and the two
  changeset MAPs — positioned **before the first launcher-side Bash call of that flow**,
  not merely at the MAP line.
- **Rationale**: Each flow runs launcher-side helpers *before* the MAP — plan-review's §0
  Pre-MAP resolvers (`best-practice-resolve`, `plan-mechanical-check`) and the exec skills'
  Prep helpers (`security-review-changeset`, `best-practice-resolve`). Those calls suffer
  the same off-root `cd`-prefix friction, so a preflight sitting only at the MAP line would
  leave them exposed. Placing it at the top of the review procedure covers resolvers **and**
  MAP with the single `cd`. Ad-hoc launches (Explore/Plan) have no skill file to annotate
  but are still covered by the broad convention text.

### Technology Stack
- N/A — documentation/instruction change only. No frontend, backend, or database.

## System Design
### Edit Surfaces (the "components")
- **`.cwf/docs/conventions/shell-hygiene.md`** — new canonical section "Launch subagents
  from the project root" (stable anchor `#launch-subagents-from-the-project-root`): the
  general rule (a subagent inherits the launcher's cwd; off-root → every subagent Bash call
  prefixes `cd … &&`, tripping a prompt each time) + the preflight recipe (compare
  `context-manager location`'s worktree-root vs current dir; if different, one standalone
  quoted `cd "<worktree-root>"`). Keep it tight — state the recipe, link (don't restate) the
  reasoning, to avoid drift with this design's Root Cause (plan-review F2).
- **`.cwf/docs/skills/plan-review.md`** — a one-line preflight pointer at the **top of the
  Procedure, before §0 Pre-MAP resolvers** (those resolvers are launcher-side Bash calls too).
- **`.claude/skills/cwf-implementation-exec/SKILL.md`** — a one-line preflight pointer at the
  **start of Step 8, before the Prep helpers**.
- **`.claude/skills/cwf-testing-exec/SKILL.md`** — the same, at the **start of Step 8, before
  the Prep helpers**.

### Data Flow (control flow at a launch point)
1. Skill reaches its review procedure; `context-manager location` has already printed the
   `Git worktree root` and `Current directory` for this phase.
2. Preflight: compare current dir to the worktree root.
3. If equal → proceed. If not → issue a single standalone `cd "<worktree-root>"` Bash call.
4. Run the launcher-side resolvers/Prep helpers, then issue the Agent calls in one message;
   subagents inherit cwd = worktree root.
5. Subagent Bash calls carry no `cd` prefix → match the allowlist → no prompt.

## Interface Design
### API Endpoints
- N/A — no runtime interface. The "interface" is the instruction contract at each launch
  point and the shared convention anchor `shell-hygiene.md#launch-subagents-from-the-project-root`.

### Data Models
- N/A.

## Constraints
- Guidance-only: no new script, no new dependency; reuses the `context-manager location`
  output every phase already prints for the worktree-root value.
- The correcting `cd` must be a single standalone Bash call — no `&&`, no substitution, not
  wrapped in the Agent launch (deliverable 1, verbatim) — and the path is **double-quoted**
  (`cd "<worktree-root>"`) to survive spaces/metacharacters (security review).
- Single source of truth for the recipe (shell-hygiene); launch points reference, never copy.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one concern across four coordinated edits.
- [ ] **Risk**: High-risk components needing isolation? No.
- [ ] **Independence**: Separable parts? No — the convention and its pointers ship together.

**Decomposition verdict**: 0 signals — single bugfix.

## Validation
- [ ] Design review completed (plan-review MAP, Step 8)
- [ ] Edit surfaces confirmed against the codebase (plan-review MAP + impl phase)
- [ ] Preflight recipe is prompt-free (no substitution), single-`cd`, quoted path
- [ ] **Falsification check**: the fix rests on two unverified harness behaviours —
      subagents inherit the launcher's cwd, and a standalone `cd` persists across the
      message boundary to the following Agent launch. If either is false the fix is a
      silent no-op. Testing must run a review MAP from a deliberately non-root cwd and
      confirm subagent Bash calls carry no `cd` prefix / raise no prompt; a wrong root-cause
      model is the named failure mode this check detects.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Design held unchanged through exec: guidance-only, single-source-plus-pointer, targeting
the git **worktree** root (not the injected `project_root`). See `j-retrospective.md`.

## Lessons Learned
The load-bearing decision was worktree-root vs main-root: in a linked worktree,
`project_root` (via `find_git_root`) is the *main* repo root and cd-ing there would move
the launcher out of the tree under review. Settled at design, so exec was single-pass. See
`j-retrospective.md`.
