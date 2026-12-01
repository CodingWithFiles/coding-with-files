# Accept flexible task identifiers in helpers - Testing Plan
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Test Strategy
### Test Levels
- **Unit** (`t/taskpath.t`, `t/common.t`): `resolve_any`, `resolve_arg`,
  `enumerate_tasks`, and the `validate`/`scratch_dir` anchoring — against a `File::Temp`
  fixture `base_dir` (funcs take `$base_dir`), so no real-repo state is read or mutated.
- **Integration** (per-helper `.t`): representative migrated helpers run against the real
  repo **read-only** — flexible-form resolution, backward-compat, FR7, no-echo.
- **Regression**: full `prove -r t/` green (existing `taskpath`, `common`,
  `taskcontextinference`, `statusaggregator`, `best-practice-resolve`,
  `plan-mechanical-check` suites unchanged).

### Coverage Targets
- 100% branch coverage of `resolve_any`/`resolve_arg` reasons (invalid / not-in-repo /
  no-match / ambiguous / success) and every accepted form.
- Every migrated helper: ≥1 flexible-form test + ≥1 bare-num regression test.
- Full suite green; no new `cwf-manage validate` findings.

### Fixture (unit)
Temp `implementation-guide/` with: `1-feature-alpha`, `2-bugfix-beta`, nested
`1/1.1-chore-gamma`, and a **duplicate-slug** pair `3-feature-shared` + `4-bugfix-shared`
(ambiguity). A pathological same-num pair is built ad hoc for TC-10.

## Test Cases
### Functional — `resolve_any` (unit)
- **TC-1 (AC1) four forms**: Given `1-feature-alpha`; When `resolve_any` given `1`,
  `alpha`, `1-alpha`, `1-feature-alpha`; Then each returns the task-1 hashref
  (num=1,type=feature,slug=alpha), `$err` undef.
- **TC-2 (AC1) branch & path forms**: When given `feature/1-alpha` and an absolute path
  ending `/1-feature-alpha/`; Then both resolve task 1. When given a path to a file
  *inside* the dir (`…/1-feature-alpha/a-task-plan.md`); Then no-match error.
- **TC-3 (AC1) subtask**: `1.1`, `gamma`, `1.1-gamma`, `1.1-chore-gamma` all resolve
  task 1.1.
- **TC-4 (AC3/FR2) wrong tail**: `1-feature-WRONG` and `1-WRONG` → `(undef, no-match)`.
- **TC-5 (AC3/FR2) near-miss**: with only task 1 present, `11` → no-match (no prefix match).
- **TC-6 (AC3/FR4) ambiguous**: `shared` → `(undef, reason)` where reason names candidates
  `3` and `4` (and no raw input beyond the nums).
- **TC-7 (AC3/FR4) non-existent**: `99` → `(undef, no-match)`.
- **TC-8 (AC3/FR6/security) malformed**: `1; rm -rf`, `../etc`, `1\n`, empty → `(undef,
  "invalid identifier")`; the reason contains **none** of the raw input.
- **TC-9 (reliability) zero-enumeration**: empty `base_dir` → `(undef, "cannot enumerate
  tasks (not in a CWF repo?)")` — distinct from no-match.
- **TC-10 (robustness) same-num collision**: two dirs share a top-level num; `<num>` →
  ambiguous (dedupe by `full_path`), never arbitrary first-match.
- **TC-11 (robustness) basename-before-screen**: a long, mixed-case absolute path whose
  basename is `1-feature-alpha` resolves (not rejected by the ASCII/length screen).

### Functional — `resolve_arg` & `enumerate_tasks` (unit)
- **TC-12 (AC2/FR3)**: identifier via `num_cand` only, `path_cand` only, `positional`
  only — each resolves.
- **TC-13 (AC2/FR5)**: both long values agree → resolves; num vs path conflict → error;
  positional vs flag conflict → error; none supplied → "missing task identifier".
- **TC-14 (contract)**: `resolve_arg`/`resolve_any` documented **list-context only**;
  assertion shows scalar context returns the truthy reason (so callers must use
  `my ($t,$e) = …`).
- **TC-15 (enumerate)**: every fixture task — top-level **and** nested — carries
  num+type+slug.

### Functional — anchoring (unit)
- **TC-16 (security)**: `validate("123\n")` false; `validate` of a Unicode-digit string
  false; `validate("1.2")` true (regression).
- **TC-17 (security)**: `scratch_dir("123\n")` → `bad_num`; `scratch_dir("1")` ok.

### Integration — migrated helpers (real repo, read-only)
- **TC-18 (AC5) <sibling project E>-failing fixture**: `best-practice-resolve
  --task-path=234-bugfix-capture-exec-review-verdicts-in-subagentstop-hook` resolves;
  written to fail against pre-change code first.
- **TC-19 (AC6/FR7)**: given a branch/dir-form identifier, the helper's scratch path /
  filenames use the **canonical num** (e.g. `task-234`), not the raw arg.
- **TC-20 (AC4 backward-compat)**: each migrated helper with a bare num yields unchanged
  stdout and unchanged exit code (incl. its own failure exit code).
- **TC-21 (FR6 no-echo)**: `context-manager hierarchy` given a malformed id → stderr does
  **not** contain the raw input.
- **TC-22 (robustness) task-stack integrity**: push a task by branch-form id → the stack
  file still contains the **dirname**, not a bare num.

### Non-Functional
- **Security**: TC-8, TC-16/17, TC-21; plus the AC6 grep — no in-scope helper interpolates
  the raw identifier into a path, backtick, or `branch_exists`/git argument.
- **Performance (NFR1)**: full-suite wall-time unchanged within noise (enumeration is local
  globbing); no explicit benchmark required.
- **Usability (NFR2)**: TC-6 (candidates named), TC-8/TC-9 (actionable, form-hinted
  reasons), consistent wording across helpers.
- **Reliability (NFR5)**: TC-9 (distinct not-in-repo), TC-10 (ambiguity rejected, not
  first-matched), TC-20 (deterministic backward-compat).

## Test Environment
- Perl core `Test::More`; `File::Temp` for the unit fixture `base_dir`.
- `prove -r t/` (bare — `PERL5OPT=-CDSLA` is already in the settings env; do not inline).
- CI: the existing `prove` suite gate; `cwf-manage validate` post-change.

## Validation Criteria
- [ ] TC-1…TC-22 pass; AC1–AC6 demonstrated.
- [ ] `prove -r t/` fully green (no regressions).
- [ ] `cwf-manage validate` OK; recorded perms restored; hashes refreshed.
- [ ] Output smoke-test: no stale "hierarchical number only" wording in migrated
      helpers' `--help`/error text.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The planned TIER B suite (`t/taskpath.t` TC-1..TC-15) plus the anchoring and integration cases executed as designed — full suite `Files=80, Tests=1160, PASS`. Two contract adjustments during exec: `t/subtask-gate.t` TC-19/TC-20 (slug-shaped unmatched id → exit 2, not exit 1) and TC-1 de-fragilised to an unconditional assertion at review.

## Lessons Learned
The reason-branch enumeration (invalid / not-in-repo / no-match / ambiguous / conflicting / missing / success) gave a natural test matrix — every branch got a case. The exit-code contract change for `subtask-gate` was a direct consequence of widening accepted input and was caught by the existing test, not in review.
