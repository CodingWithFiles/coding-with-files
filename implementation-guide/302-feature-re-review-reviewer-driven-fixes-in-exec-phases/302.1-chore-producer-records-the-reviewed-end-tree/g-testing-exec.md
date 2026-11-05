# Producer records the reviewed end tree - Testing Execution
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Template Version**: 2.2
- **Review Anchor**: 9936296babc8dc976b25de1c58475334ae317bba
- **Reviewers launched**: security,best-practice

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
All in `t/security-review-changeset.t` unless noted; run at `9936296b`.

| Test ID | Status | Notes |
|---------|--------|-------|
| TC-1.1 | PASS | includes an untracked file under an excluded rule |
| TC-1.4, 1.4b | PASS | 1.4b (600 untracked paths, batched argv) added in round 2 |
| TC-1.7 | PASS | |
| TC-1.8, 1.9 | PASS | |
| TC-1.10, 1.11 | PASS | 1.11 also asserts no Perl warning |
| TC-1.12 | PASS | |
| TC-1.13, 1.19 | PASS | `t/run-marker-contract.t` |
| TC-1.14 | PASS | |
| TC-1.15–1.17 | PASS | FIFO/symlink cases ran, not skipped |
| TC-1.18 | PASS | |
| TC-14c | PASS | `t/validate-perl-conventions.t`; exemption is call-granular |

### Non-Functional Tests
- **Security**: TC-1.7, 1.8, 1.13, 1.14 PASS; Hooks PASS (sentinel never written).
- **Reliability**: TC-1.5 (SIGINT, SIGTERM), TC-1.6, TC-295-A3 with status assertion, TC-1.11 PASS.
- **Performance** (3 alternating runs, anchor version extracted to scratch vs current):
  implementation-exec window (57 files, 755 production) 0.156–0.163 s → 0.188–0.196 s;
  testing-exec window (2 files) 0.138–0.143 s → 0.157–0.168 s. About 1.2×, under the 2× bar;
  both versions report identical counts.
- **Live exit**: `# window-record … end a2dc9208…` emitted; `refs/cwf/302.1/<run-key>` are trees.

## Test Failures

None. Six skips in `t/security-review-changeset.t` are pre-existing cases (symlink-at-parent,
uid-0 namespace remap), not this task's.

## Coverage Report

`prove -rQ t/`: 157 files / 3238 tests PASS. `cwf-manage validate` OK. Every parent § 302.1
case and every `d-` addition has a passing test; the reset-spec guard has none (unreachable
from today's rule sources, recorded in `f-`).

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass; suite and validate green; producer about 1.2× slower, under the 2× bar.

## Lessons Learned
See `j-retrospective.md`.
