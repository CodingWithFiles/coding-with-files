# Simplify croak/carp error handling - Testing Execution
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.2
- **Review Anchor**: 397fa419be5c864e6248aa1e74053b740d429c68
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (non-root; chmod 0000 enforced, so no skips)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 | `t/unreadable-error.t` | PASS | Exact stderr with caller location; exit 13. Green at baseline before any source change; asserted text unedited. |
| TC-2 | `t/unreadable-error.t` | PASS | `record-phase-sets` exact stderr; exit `EX_USAGE`. Same pinning rule. The primary entry point worked, so the `cwf-checkpoint-commit` fallback was not needed. |
| TC-3 | `t/unreadable-error.t` | PASS | False without dying for a string holding the prefix text, `{}`, `[]`, `undef` and a BrokenTree. True for an Unreadable. |
| TC-4 | `t/unreadable-error.t` | PASS | Returns the detail. A plain die is rethrown as the same string, a BrokenTree as the same object (refaddr). |
| TC-5 | `t/broken-tree-entry-points.t:77`, `t/taskpath.t` 1201ff | PASS | A BrokenTree whose name holds the prefix text is never classed unreadable. Fixtures use the literal text. |
| TC-6 | `t/unreadable-error.t` | PASS | `\e` and `\n` absent from `->detail` and from the stringified form. Since the f- review fixes, the cleaning happens in `new`. |
| TC-7 | `t/unreadable-error.t` | PASS | `''` gives no suffix; the default gives the caller's location. |
| TC-8 | `t/workflowfiles-v21.t` TC-6b | PASS | Unedited; the verbose-Carp clamp is kept. |
| TC-9 | `t/taskpath.t` 1305ff | PASS | `trap_unreadable` gives `cannot read <dir>/locked/x: Permission denied`, under a path containing a space. |

### Non-Functional Tests
- **Regression**: `prove -r t/` PASS, 147 files and 2967 tests, run after the last source change (the f- review fixes).
- **Security (NFR4)**: 12 registered files re-recorded, sha256 only, with no blanket recompute; `cwf-manage validate` OK.
- **Maintainability (NFR3)**: 43,063 lines, down 36 from 43,099.
- **Reliability (NFR5)**: the AC1 grep finds only the renderer (`TaskPath.pm:636`). The `t/` grep for the deleted symbols is empty.

## Test Failures

None.

## Coverage Report

Every FR/NFR acceptance criterion maps to a test case above. No coverage tool is used in this repo.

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
TC-1 to TC-9 pass and the full suite is green. The pinned operator-visible text and
exit codes are unchanged.

## Lessons Learned
Writing the pinning tests green at baseline before any source change meant every later
failure was a regression rather than a test to adjust.
