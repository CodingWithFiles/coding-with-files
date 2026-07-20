# ensure project-root cwd before review subagents - Retrospective
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.1
- **Retrospective Date**: 2026-07-20

## Executive Summary
- **Duration**: bugfix phases a,c,d,e,f,g,j across several sessions; <1-day effort estimate, on target (a small guidance change; wall-clock spanned session boundaries, not slippage).
- **Scope**: Delivered exactly the two named deliverables — a worktree-root preflight at every review-subagent launch surface, and a general "launch from the project root" convention. No scope drift.
- **Outcome**: Success. Four coordinated doc/skill edits (one canonical section + three single-line pointers); TC-1..TC-8 pass, with TC-8 behaviourally confirming the fix is not a no-op; all seven changeset reviewers clean.

## Variance Analysis
### Time and Effort
- **Estimated** (a-task-plan): <1 day, Low complexity.
- **Actual**: In band. Effort was front-loaded into design — the load-bearing decision (target the **worktree** root, not the injected `project_root`) was settled at c/d before any edit, so f was a single-pass application and g had no rework.
- **Variance**: ~0% on effort. Calendar time crossed session boundaries (and a context compaction), which is a workflow-continuity artefact, not estimation error.

### Scope Changes
- **Additions**: None.
- **Removals**: None. The design deliberately chose guidance-only (no new helper script to *perform* the `cd`) — that was the plan's constraint, not a descope.
- **Impact**: None on timeline or quality.

### Quality Metrics
- **Test Coverage**: All four edit surfaces asserted (100% of planned edits); the one gating behavioural path (TC-8) exercised once. No coverage-% or perf targets — not meaningful for a prose change.
- **Defect Rate**: Zero. TC-1..TC-8 all PASS; all seven changeset reviewers (5 at f, 2 at g) returned `no findings`.
- **Integrity**: `cwf-manage validate` OK; none of the four edited files is hash-tracked, so no `script-hashes.json` refresh was due.

## What Went Well
- **The behavioural falsification (TC-8) earned its keep.** Rather than assert the fix structurally and stop, TC-8 moved the launcher to a non-root cwd, spawned a probe subagent, and observed it *inherit* that exact non-root dir — a root-relative helper then failed (exit 127) purely for want of the root cwd. This is the precise mechanism that forces the per-call `cd <root> && …` prompt, so the test proved the root-cause model correct *and* proved the fix is not a no-op. The f-exec-from-root MAP was the positive control.
- **Single-source-plus-pointer held.** The recipe lives once in `shell-hygiene.md`; the three launch surfaces (plan-review, both exec SKILLs) carry one-line pointers. The improvements/misalignment reviewers confirmed no duplication and no reinvention.
- **The worktree-vs-main-root distinction was caught at design, not exec.** Targeting the injected `CWF PATHS` `project_root` (the *main* repo root via `find_git_root`) would have moved a launcher inside a linked worktree out of the tree under review, making changeset reviewers diff the wrong tree. Settling on the git *worktree* root up front avoided a class of silent-wrong-diff bugs.

## What Could Be Improved
- **Stale status markers recurred.** Phases a, c, d, e were complete but still read `**Status**: Backlog` at retrospective time — the markers were never advanced when each phase finished. The pre-retrospective status sweep (a documented, recurring workflow error) caught it and a dedicated bookkeeping commit (`327a8ee`) fixed all four. The sweep worked, but the underlying pattern — exec phases advancing while their upstream plan files are left un-stamped — keeps costing a manual pass.
- **Continuity across sessions is fragile.** This task spanned multiple sessions and a compaction; state had to be re-derived from on-disk files each resume. That is by design (session-hygiene convention), but it is where the stale-status drift crept in.

## Key Learnings
### Technical Insights
- **Subagents inherit the launcher's cwd.** Empirically confirmed (TC-8), not assumed: a subagent starts in whatever directory the main agent was in when the Agent call was issued. Off-root, every root-relative Bash call the subagent makes must prepend `cd <root> && …`, and the harness matches each compound subcommand independently, so the `cd` segment trips a fresh permission prompt on *every* call.
- **In a linked worktree, `project_root` ≠ the tree under review.** `find_git_root` resolves to the main repo root; the correct preflight target is the git *worktree* root (from `context-manager location`). The two coincide in the common case and diverge exactly when it matters.
- **Prompt-free by construction.** The recipe uses a quoted, standalone `cd "<worktree-root>"` with no `&&` and explicitly forbids the `$(git rev-parse …)` substitution form (itself a known prompt-tripper); the fallback re-runs `context-manager location` rather than reaching for substitution.

### Process Learnings
- **Structural assertions are necessary but not sufficient for a bugfix.** "The section exists and the pointers resolve" does not prove the fix removes the friction. A gating behavioural test that reproduces the original failure mode — and a positive control — is what distinguishes a real fix from a plausible no-op.
- **The status sweep is load-bearing, not ceremonial.** It is the backstop that keeps the workflow record honest when phases complete out of lockstep across sessions.

### Risk Mitigation Strategies
- The a-plan named the "skills are instructions, not code — a model could skip the preflight" risk and mitigated it by (a) placing the instruction at the exact launch point and (b) validating adherence behaviourally rather than assuming compliance. Both proved right.

## Recommendations
### Process Improvements
- When an exec phase advances, re-confirm its upstream plan files are already stamped terminal — or lean on the status sweep every time. This drift is recurring enough to be worth a lighter-weight guard (see Future Work).

### Tool and Technique Recommendations
- Reuse the "reproduce the failure mode from a subagent, with a positive control" pattern for any future bugfix whose fix is guidance the harness *may* ignore.

### Future Work
- **None blocking.** A possible small follow-up: a checkpoint-commit-time nudge that flags an un-stamped upstream plan file when a later phase reaches a terminal status, reducing reliance on the manual pre-retrospective sweep. Not seeded to BACKLOG — the existing sweep already catches it and the cost is low; recorded here as an option only.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to main (human-only)
**Blockers**: None identified
**Completion Date**: 2026-07-20
**Sign-off**: CwF maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` (fb07953), `c-design-plan.md` (1c6bd29), `d-implementation-plan.md` (69064c2), `e-testing-plan.md` (25b2168)
- Execution: `f-implementation-exec.md` (e3e605f), `g-testing-exec.md` (c4102b8)
- Bookkeeping: status sweep (327a8ee)
- Delivered edits: `.cwf/docs/conventions/shell-hygiene.md` (canonical section), `.cwf/docs/skills/plan-review.md`, `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md` (pointers)
