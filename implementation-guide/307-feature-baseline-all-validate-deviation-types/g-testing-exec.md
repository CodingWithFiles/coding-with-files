# Baseline all validate deviation types - Testing Execution
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: 1169ef7528bd738c3512621bdc1dca56d25bf3eb
- **Reviewers launched**: best-practice,security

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

| Test ID | Where | Status |
|---------|-------|--------|
| TC-1 Kind coverage | `t/phase-baseline.t` "records: one per kind"; `t/cwf-manage-phase-baseline.t` subtests 1–2 | PASS |
| TC-2 New items surface | `t/cwf-manage-phase-baseline.t` subtests 3, 6, 7 | PASS |
| TC-3 Summary line | `t/cwf-manage-phase-baseline.t` subtests 2, 6 | PASS |
| TC-4 Flags | `t/cwf-manage-phase-baseline.t` subtest 2 (four flag combinations) | PASS |
| TC-5 Staleness, refusal | `t/phase-baseline.t` subtests 4–7, 10–11 | PASS |
| TC-6 Never-baselinable | `t/phase-baseline.t` subtest 2; `t/validate-section-refs.t` "unresolved citations" | PASS |
| TC-7 Exit status | `t/cwf-manage-phase-baseline.t` subtest 3 | PASS |
| TC-8 Store text never printed | `t/cwf-manage-phase-baseline.t` subtest 4; `t/phase-baseline.t` subtest 5 | PASS |
| TC-9 Fail open, per-source loss | `t/cwf-manage-phase-baseline.t` subtests 5, 8–10; `t/cwf-manage-validator-containment.t` TC-B8 | PASS |
| TC-10 Existing store | `cwf-manage validate` here: the five off-set entries still apply; `t/warning-baseline.t` | PASS |
| TC-11 `_resolve` contract | `t/validate-section-refs.t` TC-11 | PASS |
| TC-12 Review floor, documents | `t/security-review-changeset.t` Task 307 TC-12 (name floor, cap rule, moved base path at both ends); documents read against AC12 | PASS |
| TC-13 Owner acceptance (AC11) | the owner ran `update-phase-baseline` in a terminal (28 approvals added) and committed the store (`a171ad99`); plain validate then prints only `BASELINE - 33 item(s) baselined …` and `OK`; while uncommitted it printed the uncommitted-changes line | PASS |

### Non-Functional Tests
- **Performance (NFR1)**: no git call added to `PhaseBaseline.pm` or `cwf-manage`
  (`git diff 6366ace8 HEAD` adds no `capture_git`); confirmed by the f- reviews.
- **Security (NFR4)**: TC-6, TC-8, TC-12 pass; `cwf-manage validate` OK, no sha256
  violation. f- round 3 closed a citation escape through `..` after a symlink.
- **Usability (NFR2)**: TC-4 listing terms match the uncovered lines; TC-13 passed.
- **Maintainability (NFR3)**: `validate` and `update` both build their map with
  `sources(...)`; `t/phase-baseline.t` update cases use the same fixture as report.
- **Reliability (NFR5)**: TC-9.

## Test Failures

None at g-. At f- one full-suite failure (the moved-store fixture added the store
inside the window) was fixed and re-run green; see f-.

## Coverage Report

Every AC has a named test above; AC11 (TC-13) was done by the owner. Full suite:
`prove -rQ t/` — see Actual Results.

## Review: testing-exec

Run key: `b62ba53e494b-1794666249`

### Best-Practice Review

**State**: no findings

Summary: the new citation test checks that an in-repository path reached by going up after a symlink is still classed outside, closing the last round's gap; the testing record ties each test case to a named test and the owner check to its commit

### Security Review

**State**: no findings

Summary: the 28 new approval baseline entries mirror the owner's existing phase-set approvals one to one and are keyed on the exact approved set, so a changed approval prints again; the test change only tightens the citation escape guard

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`prove -rQ t/` on `1169ef75`: 175 files, 3652 tests, PASS. `cwf-manage validate`
with the owner's committed store: `BASELINE - 33 item(s) baselined`, `OK`, no
sha256 violation. TC-1 – TC-13 pass.

## Lessons Learned
`update-phase-baseline` needs a real terminal; give the owner a line to run there.
