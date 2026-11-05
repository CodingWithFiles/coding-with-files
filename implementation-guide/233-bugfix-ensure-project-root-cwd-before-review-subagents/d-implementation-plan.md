# ensure project-root cwd before review subagents - Implementation Plan
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.2

## Goal
Add the worktree-root preflight guidance to the shipped docs/skills, per the approved design.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/docs/conventions/shell-hygiene.md` — add the canonical section
  `## Launch subagents from the project root` (general rule + preflight recipe), inserted
  between the "Prompt-free, portable command idioms" section and
  "## The read-only command allowlist seed".
- `.cwf/docs/skills/plan-review.md` — add a one-line preflight pointer at the top of
  `## Procedure`, before `### 0. Pre-MAP resolvers`.
- `.claude/skills/cwf-implementation-exec/SKILL.md` — add the same pointer at the start of
  Step 8, before the `**Prep (deterministic helpers …)**` block.
- `.claude/skills/cwf-testing-exec/SKILL.md` — add the same pointer at the start of Step 8,
  before its `**Prep (deterministic helpers …)**` block.

### Supporting Changes
- None. No script, config, test-fixture, or hash-tracked file changes (none of the four
  files appear in `.cwf/security/script-hashes.json` — confirmed at plan review).

<!-- No named symbols are deleted; no Deletes line. -->

## Implementation Steps

### Step 1: Add the canonical section to shell-hygiene.md
- [ ] Insert, immediately before the `## The read-only command allowlist seed` heading:

```markdown
## Launch subagents from the project root

A launched subagent **inherits the launcher's current working directory**. When a flow
fans out to subagents (e.g. a review MAP) while its cwd is *not* the root of the working
tree, each subagent then prefixes every Bash tool call with `cd <root> && …` to reach the
files — and because the harness matches each subcommand of a compound line independently,
that `cd` segment matches no allow rule and trips a blocking permission prompt on **every**
call. Reaching the tree root once, up front, means subagents inherit the right cwd and
their Bash calls raise no such prompt.

**Preflight before any fan-out.** Before the first launcher-side Bash call of a
subagent-launching flow, confirm your cwd is the working-tree root. Every CWF phase already
runs `.cwf/scripts/command-helpers/context-manager location`, which prints `Git worktree
root` and `Current directory`. If they differ, correct it with a **single standalone** call
— its own Bash invocation, nothing compounded onto it and not folded into the Agent launch:

    cd "<git-worktree-root>"

If that output has scrolled out of view, re-run
`.cwf/scripts/command-helpers/context-manager location` as its own standalone call to get
the path first, then `cd` — never fall back to a `$(git rev-parse …)` substitution.

Use the **worktree** root, not the injected `CWF PATHS` `project_root`: that is the *main*
repo root, so inside a linked worktree the two differ and `cd`-ing to the main root would
move you out of the tree under review (the changeset reviewers would then diff the wrong
tree). Quote the path so a space or metacharacter cannot split it. One standalone `cd` is
one approval that then holds for the rest of the turn — do not repeat it per launch.

This preflight is about the tree you are **already checked out in** (including a linked
worktree that is itself under review). It is **not** licence to `cd` into a *disposable*
`EnterWorktree` scratch tree — `.cwf/docs/conventions/worktree-process.md` (step 4) forbids
that, because a persistent shell cwd inside a tree that is later removed is the Task-172
data-loss mechanism that convention exists to prevent.
```

### Step 2: Add the preflight pointer to plan-review.md
- [ ] Insert, at the top of `## Procedure` (after the "Given the plan type …" line, before
      `### 0. Pre-MAP resolvers`):

```markdown
**Preflight — launch from the worktree root.** Before running the resolvers below or the
MAP, ensure your cwd is the working-tree root; if not, `cd` there in a single standalone
call. Off-root, each resolver and subagent Bash call trips a permission prompt. See
`.cwf/docs/conventions/shell-hygiene.md#launch-subagents-from-the-project-root`.
```

### Step 3: Add the preflight pointer to cwf-implementation-exec/SKILL.md
- [ ] Insert immediately **before** the `**Prep (deterministic helpers …)**` block — i.e.
      *after* the on-`main` early-exit line (which skips the MAP entirely), so an off-root
      launcher on `main` does not `cd` needlessly before discovering there are no agents:

```markdown
**Preflight — launch from the worktree root.** Before the Prep helpers or the MAP, ensure
your cwd is the working-tree root; if not, `cd` there in a single standalone call. See
`.cwf/docs/conventions/shell-hygiene.md#launch-subagents-from-the-project-root`.
```

### Step 4: Add the preflight pointer to cwf-testing-exec/SKILL.md
- [ ] Insert the identical pointer from Step 3 at the same position in its Step 8 —
      immediately before its `**Prep (deterministic helpers …)**` block, after that skill's
      on-`main` early-exit line.

### Step 5: Verify
- [ ] The anchor `#launch-subagents-from-the-project-root` resolves (section title matches).
- [ ] All three pointers link to that exact anchor; no recipe text is copied (single source).
- [ ] `cwf-manage validate` passes (no hash-tracked file touched; sanity check).
- [ ] Structural smoke test: none of the four files name the injected `project_root` as the
      `cd` target (must be worktree root).
- [ ] **Gating acceptance (behavioural falsification)**: a green structural pass with a
      false root-cause model would still ship a no-op, so the *deciding* check is the
      behavioural run in `e-testing-plan.md` — launch a review MAP from a deliberately
      non-root cwd and confirm subagent Bash calls carry no `cd` prefix / raise no prompt.
      This gates completion, not merely structural parity.

## Code Changes
### Before (shell-hygiene.md — the two adjacent sections, unchanged)
```markdown
- Full tool-tier rubric: `.cwf/docs/conventions/subagent-tool-selection.md`

## The read-only command allowlist seed
```

### After (new section inserted between them)
```markdown
- Full tool-tier rubric: `.cwf/docs/conventions/subagent-tool-selection.md`

## Launch subagents from the project root
… (section body from Step 1) …

## The read-only command allowlist seed
```

## Test Coverage
**See e-testing-plan.md for complete test plan.** This is a docs/instruction change with no
executable unit under test; coverage is (a) structural — anchor resolves, pointers link,
no duplicated recipe, no hash-tracked file touched — and (b) behavioural — the falsification
run from a non-root cwd (design Validation) confirming subagent Bash calls carry no `cd`
prefix.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results.** Done when: the four
files carry the section + three pointers, the anchor resolves, `cwf-manage validate` passes,
and the behavioural falsification check holds.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four planned edits applied verbatim; no deviations (see `f-implementation-exec.md`).
See `j-retrospective.md`.

## Lessons Learned
None of the four edited files is hash-tracked, so no `script-hashes.json` refresh was due —
confirmed at plan time, held at exec. See `j-retrospective.md`.
