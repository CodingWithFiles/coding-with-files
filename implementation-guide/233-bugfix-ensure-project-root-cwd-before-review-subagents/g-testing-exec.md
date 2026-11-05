# ensure project-root cwd before review subagents - Testing Execution
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status |
|---------|-----------|----------|--------|--------|
| TC-1 | Canonical section present + positioned | `## Launch subagents from the project root` between "Prompt-free…" and "read-only allowlist seed" | Heading at `shell-hygiene.md:40`, between line 10 and line 74 | PASS |
| TC-2 | Anchor resolves; all pointers target it | 3 pointers link `#launch-subagents-from-the-project-root` | All 3 pointers resolve to that exact slug; matches heading | PASS |
| TC-3 | Single source (recipe not copied) | Pointers are one-liners; recipe only in shell-hygiene.md | Each pointer is a one-line lead-in; recipe body appears once | PASS |
| TC-4 | Pointer placement | plan-review top of Procedure; exec SKILLs before Prep, after on-`main` exit | plan-review.md:9; impl-exec:58 (Prep at 63); testing-exec:52 | PASS |
| TC-5 | Correct `cd` target (worktree root, not `project_root`) | No `cd project_root`; caveat present | `git grep 'cd .*project_root'` → NONE; caveat at line 62 | PASS |
| TC-6 | Recipe hygiene | quoted, standalone, no `&&`/`$(…)`, fallback, worktree-process xref | `cd "<git-worktree-root>"` (56); no-substitution rule (60); worktree-process.md (70) | PASS |
| TC-7 | Integrity gate | `cwf-manage validate` passes; no hash refresh due | `[CWF] validate: OK`; none of the 4 files hash-tracked | PASS |
| TC-8 | **Gating behavioural falsification** | From non-root cwd, subagent inherits launcher cwd → root-relative call needs cd prefix; preflight removes it | **CONFIRMED** — see below | PASS |

### TC-8 — behavioural falsification (the deciding test)

**Method**: The launcher (main agent) was moved to a deliberately non-root cwd
(`…/implementation-guide/233-…`, verified by `pwd`). A probe subagent was then launched and
instructed to (1) `pwd` and (2) run the repo-root-relative helper
`.cwf/scripts/command-helpers/context-manager location` with no `cd` prefix, reporting
verbatim.

**Result** — the root-cause model is **confirmed, not falsified**:
- (a) Probe's inherited cwd = `…/implementation-guide/233-…` — the exact non-root dir the
  launcher was in. **Subagents inherit the launcher's cwd.**
- (b) The root-relative helper failed: `No such file or directory` (exit 127), purely
  because cwd ≠ repo root. This is the precise mechanism that, in normal operation, forces
  an off-root subagent to prepend `cd <root> && …` to reach root-relative paths — and that
  compound `cd` segment is what trips a blocking permission prompt on every call.
- **Control**: earlier this session the f-implementation-exec five-reviewer MAP was launched
  *from the worktree root*; every reviewer's root-relative Bash call ran with no `cd` prefix
  and raised no prompt.

**Conclusion**: had the launcher been at the worktree root (as the new preflight mandates),
the probe would have inherited root and step (2) would have succeeded with no `cd`. The fix
therefore removes the prompt friction; it is **not** a no-op. The named failure mode (root
cause wrong → fix ineffective) did not occur.

### Non-Functional Tests
- **Usability**: guidance is discoverable — linked from all three fan-out surfaces (TC-2/4).
- **Reliability**: the out-of-view fallback (re-run `context-manager location`) gives a
  sanctioned prompt-free path; the agent is never pushed toward `$(…)` (TC-6).
- **Security**: assessed at plan review and re-confirmed by the f-exec security reviewer —
  guidance-only, quoted `cd`, no substitution, no new runtime surface.

## Test Failures

None. All eight test cases pass, including the gating TC-8.

## Coverage Report

All four edit surfaces asserted (100% of planned edits); the one gating behavioural path
exercised once. No coverage-%/perf targets — not meaningful for a prose change.

## Review: testing-exec

### Security Review

**State**: no findings

Guidance-only change (Markdown docs/skills; no Perl, shell, config, or hash-tracked files).
The one new shell instruction — `cd "<git-worktree-root>"` — is double-quoted and the
section forbids the `$(git rev-parse …)` substitution form; the `cd` target comes from
trusted `context-manager location` output. No new prompt-injection or env-var surface; the
Task-172 disposable-worktree safeguard is preserved.

### Best-Practice Review

**State**: no findings

Documentation/instruction-only change; every hunk is Markdown. The resolved best-practice
sources (golang, postgres, perl) bind code in those languages, none of which appears in the
diff — no applicable rule to diverge from. The new section's ban on `$(git rev-parse …)`
agrees with the Perl corpus's aversion to prompt-tripping command substitution.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
TC-8 empirically confirmed subagents inherit the launcher's cwd — the fix is not a no-op.
Reproduce-the-failure-mode-with-a-positive-control is the reusable pattern for any bugfix
whose fix is guidance the harness may ignore. See `j-retrospective.md`.
