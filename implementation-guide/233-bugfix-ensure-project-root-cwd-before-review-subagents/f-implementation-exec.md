# ensure project-root cwd before review subagents - Implementation Execution
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Four coordinated edits: the canonical section in `shell-hygiene.md` plus three one-line
pointers at the review-MAP launch surfaces. See d-implementation-plan.md Steps 1–5.

## Actual Results

### Step 1: Add the canonical section to shell-hygiene.md
- **Planned**: Insert `## Launch subagents from the project root` between the
  "Prompt-free…" section and "## The read-only command allowlist seed".
- **Actual**: Section inserted at `.cwf/docs/conventions/shell-hygiene.md:40`, verbatim per
  plan (general rule + preflight recipe + worktree-vs-main-root caveat + worktree-process
  cross-ref). Anchor slug `#launch-subagents-from-the-project-root` confirmed.
- **Deviations**: None.

### Step 2: Add the preflight pointer to plan-review.md
- **Planned**: One-line pointer at the top of `## Procedure`, before `### 0. Pre-MAP resolvers`.
- **Actual**: Pointer added at `.cwf/docs/skills/plan-review.md:9–12`, after the
  "Given the plan type…" line, linking the exact anchor.
- **Deviations**: None.

### Step 3: Add the preflight pointer to cwf-implementation-exec/SKILL.md
- **Planned**: Same pointer at Step 8, before the Prep block, after the on-`main` early-exit.
- **Actual**: Pointer added at `.claude/skills/cwf-implementation-exec/SKILL.md:58–60`,
  immediately after the on-`main` early-exit line and before `**Prep …**`.
- **Deviations**: None.

### Step 4: Add the preflight pointer to cwf-testing-exec/SKILL.md
- **Planned**: Identical pointer at the same position in its Step 8.
- **Actual**: Pointer added at `.claude/skills/cwf-testing-exec/SKILL.md:52–54`, after its
  on-`main` early-exit line and before its `**Prep …**` block.
- **Deviations**: None.

### Step 5: Verify
- **Planned**: Anchor resolves; all pointers link to it; no recipe copied; `cwf-manage
  validate` passes; no file names `project_root` as the `cd` target; behavioural
  falsification gated to g-testing-exec.
- **Actual**: `git grep` confirms the heading at line 40 and all three pointers targeting
  `#launch-subagents-from-the-project-root`; no `cd <project_root>` target in any of the
  four files; `cwf-manage validate` → `[CWF] validate: OK`. None of the four files are
  hash-tracked, so no hash refresh due. TC-8 behavioural falsification runs in g-testing-exec.
- **Deviations**: None.

## Blockers Encountered

None.

## Review: implementation-exec

### Security Review

**State**: no findings

Guidance-only change (Markdown docs/skills; no Perl, shell, config, or hash-tracked
files). The one shell instruction the new section introduces — `cd "<git-worktree-root>"`
— is security-positive: it mandates double-quoting and explicitly forbids the
`$(git rev-parse …)` command-substitution form. No new injection, env-var, or
prompt-injection surface; the Task-172 disposable-worktree safeguard is preserved.

### Best-Practice Review

**State**: no findings

The resolved best-practice sources (golang, postgres, perl) are language-specific coding
conventions; the changeset introduces no code in any of them, so there is no applicable
rule to diverge from. The one comparable point — the Perl standards' aversion to
prompt-tripping command substitution — agrees with the new section's no-substitution rule.

### Improvements Review

**State**: no findings

Recipe body is single-sourced in `shell-hygiene.md`; the three launch surfaces carry
one-line pointers, not copies. The preflight reuses output the phase already emits
(`context-manager location`); no new script or command. Three pointers cover three
genuinely distinct launcher surfaces — the floor, not padding.

### Robustness Review

**State**: no findings

The `cd` is conditional (no-op when already at the worktree root); a prompt-free fallback
(re-run `context-manager location`) avoids the forbidden `$(…)` substitution; the path is
quoted; the Task-172 data-loss guardrail is preserved; and the exec-SKILL pointers sit
after the on-`main` early-exit. The referenced helper labels were verified against
`context-manager.d/location`. The residual "model skips the preflight / harness assumption
false → no-op" is named as the gating TC-8 behavioural test.

### Misalignment Review

**State**: no findings

Reuses `context-manager location` output and the `CWF PATHS` `project_root` (main-root)
semantics accurately; single-source-plus-pointer pattern and the intra-repo `path#anchor`
cross-doc reference form both match existing conventions; the compound-line
subcommand-matching claim matches the existing "Harness matching caveat". No reinvention.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (n/a — bugfix, no b phase)
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (n/a — nothing deferred)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
Single-source-plus-pointer kept the recipe in one place across three distinct launch
surfaces; the improvements/misalignment reviewers confirmed no duplication. See
`j-retrospective.md`.
