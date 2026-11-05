# plan-mechanical-check path:line false positives - Testing Execution
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.2
- **Review Anchor**: 93983353229067363044322c201d2e2fb51d4b34
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (synthetic tempdir repos only)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none at this phase)
- [x] Update status

## Test Results

### Functional Tests
Run: `prove -v t/plan-mechanical-check.t t/plan-round-resolve.t`, at `93983353`.

The "Pre-fix" column is from the f- phase run against the unmodified helpers (AC2). TC-298-19
was added at f-, when the owner chose to close the symlink escape. It failed before
`escapes_via_symlink` existed.

| Test ID | Covers | Pre-fix | Now |
|---|---|---|---|
| TC-298-1 | `cited_path` edge-case table | n/a (new sub) | PASS |
| TC-298-2 | ASCII-only, `\z`, `undef` | n/a | PASS |
| TC-298-3 | anchor-only → empty | n/a | PASS |
| TC-298-10 | FR1 `path:N`/`path:N-M` silent | FAIL | PASS |
| TC-298-11 | FR1 literal first | pass | PASS |
| TC-298-12 | FR1 dedup on cited path | FAIL | PASS |
| TC-298-13 | FR2 unique basename → high | FAIL | PASS |
| TC-298-14 | FR2 shared basename → weak, no target | FAIL | PASS |
| TC-298-15 | FR4 `../outside.md` not probed | FAIL | PASS |
| TC-298-16 | FR4 other `..` / `//` forms | FAIL | PASS |
| TC-298-17 | `.` segments and trailing `/` silent | pass | PASS |
| TC-298-18 | empty cited path skipped | pass | PASS |
| TC-298-19 | NFR4 symlink escape (untracked link out, dangling, inside link) | FAIL | PASS |
| TC-298-20 | FR3 bare shorthand / missing | FAIL | PASS |
| TC-298-21 | FR3 non-path literals silent | pass | PASS |
| TC-298-22 | FR3 dotfile has no extension | pass | PASS |
| TC-298-23 | FR3 unavailable index: fail-open, no bare, weak main | pass | PASS |
| TC-298-24 | one dedup set across passes | pass | PASS |
| TC-298-30 | FR5 one history slot per suffixed file | FAIL | PASS |
| TC-40 (both files) | extractor refusal set unchanged | pass | PASS |

### Non-Functional Tests
- **Security (NFR4)**: TC-298-15, -16 and -19 pass. `cwf-manage validate` is OK, and the
  sha256 entries and recorded modes of the three hashed files match.
- **Reliability (NFR5)**: TC-298-23 passes. The scan exits 0 when `git ls-files` fails.
- **Usability (NFR2)**: TC-298-14 and -23 assert that the weak wording names no target.
- **Performance (NFR1)**: by inspection, there is one `git ls-files -z` per run, as before.
  The symlink walk adds one `lstat` per path component, and only for in-tree citations that
  did not already resolve to a finding.

### Regression
- `prove -r t/`: `Files=153, Tests=3149, Result: PASS`, after the final code change at f-.
  The tree is unchanged since; this phase's diff is wf documentation only.
- AC3 smoke: `plan-mechanical-check --task-num=298` on the requirements, design and
  implementation plans reports no citation of an existing file. The remaining findings are
  the plans' own deliberate example tokens (recorded at f-).

## Test Failures
None.

## Coverage Report
- **Covered by passing TCs**: every FR1–FR5 acceptance criterion, and NFR2, NFR4 (guard
  and symlink) and NFR5 as listed above. NFR3's "refusal set unchanged" clause is covered
  by TC-40.
- **Checked another way**:
  - NFR1 (one `git ls-files` per run), by inspection;
  - NFR3's "rule defined once, used by both consumers", by inspection: both helpers import
    `CWF::MarkdownParser::cited_path`;
  - NFR4's hash refresh and modes, by `cwf-manage validate`.
- No line-coverage tooling is used, because Devel::Cover is not core.

## Review: testing-exec

### Security Review

**State**: no findings

Summary: testing-exec diff is a single workflow results document with no code, permission or hashed-file change; it records the symlink-escape tests as passing and integrity validation as clean

### Best-Practice Review

**State**: findings

Summary: the testing record says every FR and NFR acceptance criterion maps to a passing test, but the performance criterion, the defined-once rule and the hash refresh are checked by inspection or validate, not by a test

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/changeset-reviews/testing-exec/939833532290-1791196095/best-practice.md`

Applied: the Coverage Report now separates TC-covered criteria from those checked by
inspection or `validate`.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 19 Task 298 TCs pass, plus TC-40 in both files. The full suite is green.

## Lessons Learned
A coverage claim must say which criteria are covered by tests and which by inspection.
