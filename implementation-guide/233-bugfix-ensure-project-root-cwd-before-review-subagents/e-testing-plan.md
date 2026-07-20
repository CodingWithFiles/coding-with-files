# ensure project-root cwd before review subagents - Testing Plan
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.1

## Goal
Verify the four-surface preflight guidance is correctly placed and single-sourced
(structural), and that it actually removes the per-call `cd` prompt friction (behavioural).

## Test Strategy
### Test Levels
- **Structural (static) checks**: This is a docs/instruction change — no executable unit
  exists to unit-test. The "unit" checks are grep/read assertions over the four edited
  files plus a `cwf-manage validate` run.
- **Behavioural (acceptance)**: One end-to-end falsification — run a review MAP from a
  deliberately non-root cwd and observe the launched subagents' Bash calls. This is the
  **gating** level: a green structural pass with a false root-cause model would still ship
  a no-op (design Validation; d-plan Step 5).
- **Regression**: Confirm the existing review flows (reviewer selection, single-message
  parallelism, on-`main` early-exit) are unchanged by the inserted text.

### Test Coverage Targets
- All four edit surfaces asserted (100% of the planned edits).
- The one gating behavioural path exercised at least once.
- No coverage %/perf targets — not meaningful for a prose change.

## Test Cases
### Functional Test Cases

- **TC-1 — Canonical section present and positioned**
  - **Given**: `.cwf/docs/conventions/shell-hygiene.md` after the edit.
  - **When**: read the file / list its headings.
  - **Then**: a `## Launch subagents from the project root` heading exists, sitting between
    "Prompt-free, portable command idioms" and "The read-only command allowlist seed".

- **TC-2 — Anchor resolves; all pointers target it**
  - **Given**: the three pointer sites (plan-review.md, both exec SKILLs).
  - **When**: grep each for the link.
  - **Then**: each links to exactly
    `.cwf/docs/conventions/shell-hygiene.md#launch-subagents-from-the-project-root`, and
    that anchor matches the new heading's GitHub-style slug.

- **TC-3 — Single source (recipe not copied)**
  - **Given**: the three pointer sites.
  - **When**: inspect each pointer.
  - **Then**: each is a one-line pointer (rule name + link), not a copy of the recipe body;
    the recipe (`cd "…"`, fallback, worktree caveat) appears only in shell-hygiene.md.

- **TC-4 — Pointer placement**
  - **Given**: the three pointer sites.
  - **When**: locate each pointer relative to surrounding structure.
  - **Then**: plan-review.md's pointer is at the top of `## Procedure`, before
    `### 0. Pre-MAP resolvers`; each exec SKILL's pointer is immediately before its
    `**Prep (deterministic helpers …)**` block and *after* its on-`main` early-exit line.

- **TC-5 — Correct `cd` target (worktree root, not `project_root`)**
  - **Given**: all edited text.
  - **When**: grep for `project_root` used as a `cd` target.
  - **Then**: no occurrence — the recipe/pointers name the git **worktree** root; the
    caveat explaining why `project_root` is wrong is present.

- **TC-6 — Recipe hygiene**
  - **Given**: the shell-hygiene.md recipe.
  - **When**: read it.
  - **Then**: the `cd` is quoted (`cd "<…>"`), a single standalone call (no `&&`, no
    `$(…)` substitution), includes the "re-run `context-manager location` if out of view"
    fallback, and cross-references `worktree-process.md` for the disposable-tree distinction.

- **TC-7 — Integrity gate**
  - **Given**: the working tree after edits.
  - **When**: run `.cwf/scripts/cwf-manage validate`.
  - **Then**: passes; none of the four files are hash-tracked, so no hash refresh is due.

- **TC-8 — Gating behavioural falsification (the deciding test)**
  - **Given**: a session whose cwd is deliberately **not** the worktree root, about to run
    a review MAP (this task's own `g-testing-exec` changeset MAP is the natural vehicle).
  - **When**: follow the new preflight (one standalone `cd` to the worktree root), then
    launch the MAP.
  - **Then**: the launched subagents' Bash calls carry **no** per-call `cd` prefix and
    raise no repeated permission prompts. **Failure mode named**: if subagents still prefix
    `cd`/prompts recur, the root-cause model (cwd inheritance + standalone-`cd` persistence)
    is wrong and the fix is a no-op — record and reassess rather than pass.

### Non-Functional Test Cases
- **Usability**: the guidance is discoverable (linked from every fan-out point) and
  unambiguous (worktree-vs-main-root and disposable-tree cases both addressed).
- **Reliability**: the out-of-view fallback gives a sanctioned prompt-free path, so the
  agent is never pushed toward the forbidden `$(…)` substitution.
- **Performance/Security**: N/A — no runtime code path; security was assessed at plan
  review (guidance-only, no FR4 surface).

## Test Environment
### Setup Requirements
- The repo working tree after the four edits; `markdown-reader`, Grep/Read, and
  `cwf-manage` available. For TC-8, a shell whose cwd differs from the worktree root.

### Automation
- Structural checks (TC-1…TC-7) are manual grep/read + one `cwf-manage validate`; no CI
  harness is added for a docs change. TC-8 is an observational run during `g-testing-exec`.

## Validation Criteria
- [ ] TC-1…TC-7 pass (structural + integrity)
- [ ] TC-8 passes (behavioural falsification) — the gating criterion
- [ ] Existing review flows unchanged (regression)

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1..TC-8 all executed and passed (see `g-testing-exec.md`), including the gating
behavioural falsification. See `j-retrospective.md`.

## Lessons Learned
Structural assertions alone would not prove the fix removes the friction; the gating TC-8
that reproduces the original failure mode (subagent inherits non-root cwd) with a positive
control is what distinguishes a real fix from a plausible no-op. See `j-retrospective.md`.
