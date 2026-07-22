# Accept flexible task identifiers in helpers - Testing Execution
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.1

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests (unit — `t/taskpath.t` TIER B, `t/scratch.t`, `t/common.t`)

| Test ID | Test Case | Expected | Actual | Status |
|---------|-----------|----------|--------|--------|
| TC-1  | `resolve_any` four forms (num/slug/branch-seg/dir) → task 1 | all resolve, num=1 | as expected | PASS |
| TC-2  | full branch + filesystem-path forms; file-inside-dir → no-match | branch/path resolve; file no-match | as expected | PASS |
| TC-3  | subtask forms (1.1/gamma/1.1-gamma/1.1-chore-gamma) → 1.1 | all resolve to 1.1 | as expected | PASS |
| TC-4  | wrong tail (`1-feature-WRONG`, `1-WRONG`) → no-match | `(undef,no-match)` | as expected | PASS |
| TC-5  | near-miss `11` with only task 1 → no-match (no prefix) | no-match | as expected | PASS |
| TC-6  | ambiguous duplicate slug `shared` → names 3 & 4 | ambiguous, candidates 3,4 | as expected | PASS |
| TC-7  | non-existent `99` → no-match | no-match | as expected | PASS |
| TC-8  | malformed (`1; rm`, `../etc`, `1\n`, empty) → `invalid identifier`, input-free | invalid, no echo | as expected | PASS |
| TC-9  | zero-enumeration (empty base) → distinct `cannot enumerate` | distinct reason | as expected | PASS |
| TC-10 | same-num collision → ambiguous (dedupe by full_path) | ambiguous, no first-match | as expected | PASS |
| TC-11 | basename precedes screen (long/mixed-case path) → resolves | resolves | as expected | PASS |
| TC-12 | `resolve_arg` single source (num/path/positional) | each resolves | as expected | PASS |
| TC-13 | `resolve_arg` must-agree; conflict → error; none → missing | agree resolves; conflicts/missing error | as expected | PASS |
| TC-14 | list-context-only contract (scalar returns reason) | reason string in scalar ctx | as expected | PASS |
| TC-15 | `enumerate_tasks` every task carries num+type+slug | all enriched | as expected | PASS |
| TC-16 | `validate` anchoring rejects `123\n` + Unicode digits; `1.2` ok | reject/reject/accept | as expected | PASS |
| TC-17 | `scratch_dir` bad_num rejects `123\n` + Unicode digits | bad_num | as expected (scratch.t TC-14) | PASS |

### Integration Tests (real repo, read-only unless noted)

| Test ID | Test Case | Expected | Actual | Status |
|---------|-----------|----------|--------|--------|
| TC-18 | AC5: `best-practice-resolve --task-path=234-bugfix-…-hook` | resolves task 234 | wrote 3 entries to `…/task-234/…` | PASS |
| TC-19 | FR7: resolved artefacts use canonical num | `task-234` scratch path (not raw arg) | `…/task-234/best-practice-context-…` | PASS |
| TC-20 | AC4 backward-compat: bare-num callers unchanged | unchanged stdout/exit | full suite green; `gate --task-path=233` exit 0 | PASS |
| TC-21 | FR6 no-echo: malformed id → stderr input-free | no raw input in stderr | `hierarchy '1; rm -rf /'` & `gate '../etc/passwd'` → "Error: invalid identifier" | PASS |
| TC-22 | task-stack integrity: branch-form push stores dirname | dirname, not bare num | pushed `bugfix/233-…` → stack held `233-bugfix-…` | PASS |

Additional end-to-end (real repo): `gate --task-path=233-bugfix-…` and `gate --task-num=bugfix/233-…` → exit 0; `hierarchy 234-bugfix-…-hook --format=json` → `task_num 234`; `hierarchy --task-num=233 --task-path=234` → exit 1 "conflicting task identifiers (resolved to 233 and 234)". The migrated `cwf-checkpoint-commit` resolved bare `235` and performed the phase-f commit itself.

### Non-Functional Tests
- **Security** (NFR4): all resolver error strings input-free (TC-8, TC-21); `/aa` rejects Unicode digits and `\A…\z` rejects trailing newline before any FS work (TC-16/17); eq-match-against-enumerated means raw input never reaches a shell/path/git (confirmed by the security reviewer). PASS.
- **Reliability** (NFR5): zero-enumeration distinct from no-match (TC-9); ambiguity surfaced, never arbitrary first-match (TC-6/10); deterministic backward-compat (TC-20). PASS.
- **Usability** (NFR2): candidates named on ambiguity (TC-6); actionable form-hinted reasons; consistent wording across helpers (resolver `$reason` printed verbatim). PASS.
- **Performance** (NFR1): full-suite wall-time unchanged within noise (enumeration is local globbing). PASS.

## Test Failures

None. (During implementation, `t/subtask-gate.t` TC-19/TC-20 were updated to the new contract — a slug-shaped unmatched identifier is exit 2, not exit 1 — see f-implementation-exec.md; those pass.)

## Coverage Report

- `prove -r t/`: **1160 tests, all pass** (80 files). `cwf-manage validate: OK`.
- Every accepted form and every `resolve_any`/`resolve_arg` reason branch (invalid / not-in-repo / no-match / ambiguous / conflicting / missing / success) exercised (TC-1…TC-15).
- Each migrated helper: bare-num regression (TC-20) + ≥1 flexible-form path (TC-18/21/22 + end-to-end).

## Changeset Reviews (Step 8 — testing-exec, 2 reviewers, parallel MAP)

### Security Review
**State**: no findings — security-positive (eq-match against enumerated tasks, input-free diagnostics, two anchoring holes closed). Sole audit pointer: `enumerate_tasks`' `glob("$base_dir/*-*-*")` is safe only because `$base_dir` is always git-root-derived or a test fixture (never user input) — pre-existing invariant, non-actionable, recorded for future callers.

### Best-Practice Review
**State**: findings (advisory) — both addressed in this phase:
1. `t/taskpath.t` TC-1 kept `plan tests => 8` aligned via a conditional (`is … if defined`) that could stay green on the wrong branch — **fixed** (unconditional `is(($t ? $t->{num} : $err), '1')`; a resolve failure now shows the reason, never silent green).
2. My f-exec "unified to `\A…\z`" claim was only partial — the sibling `--phase` (best-practice-resolve) and `--plan-type` (plan-mechanical-check) option regexes in the same loops kept `^…$` — **fixed** (both re-anchored `\A…\z`; they are allowlist-checked, so this is consistency/hardening, completing the unification).

**Disposition**: no security findings; both best-practice advisories fixed in-changeset. Post-fix re-test green (1160); hashes re-refreshed for the 2 changed executables; `cwf-manage validate: OK`.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
