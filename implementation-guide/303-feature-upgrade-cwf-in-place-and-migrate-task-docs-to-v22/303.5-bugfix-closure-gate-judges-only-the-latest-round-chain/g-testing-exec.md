# Closure gate judges only the latest round chain - Testing Execution
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Review Anchor**: 8c438f0f591219f9391a6742b1fbc9ce2e7427ad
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

Run at `8c438f0f` (f- checkpoint): `prove -rQ t/` 171 files, 3562 tests, PASS;
`cwf-manage validate` OK.

### Functional Tests

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| LC-1–7 | FR1 only the latest chain (`t/latest-end.t`) | PASS | LC-7 kind `reviewed` (f- deviation) |
| LC-8–13 | FR2 walk edge cases | PASS | |
| LC-14 | FR3 one selector (`t/v22-rounds.t`) | PASS | |
| LC-15–19, 25, 29 | FR4 unreadable epoch, builders | PASS | |
| LC-20 | FR5 existing subtests unchanged | PASS | except TC-4.9, owner-approved edit (f-) |
| LC-21–24, 26–28 | FR5/FR6 refusals, usable latest round | PASS | |
| LC-30–35, D6 | FR7 window, gate and mark agree | PASS | incl. LC-34b gate twins |
| LC-36–39 | FR8 today's rule; builder flags | PASS | LC-37 reason `record-absent` (f-) |
| LC-40 | gate seam, stderr reaches caller | PASS | |
| 303 g- dry run | probe prints `post-round files 0`, in a scratch worktree | NOT MET as written; accepted on f- Step 5's rationale | printed `files 17` (this change's own post-round content), not `end-ambiguous`; 303 g- closes on its owner waiver. Ran in the main checkout: a linked worktree reads the main checkout's task dir (BACKLOG "security-review-changeset reads the main checkout's task directory from a linked worktree") |

### Non-Functional Tests
- **NFR2**: refusals asserted are `@DECLINE_REASONS` tokens; LC-16 checks the warning's wording. PASS.
- **NFR3**: `latest_end` POD states the latest-chain rule and that it supersedes 276 D6 for flagged letters. PASS.
- **NFR4**: LC-21, LC-23, LC-37, LC-16. PASS.
- **Reliability**: LC-40. PASS.
- **NFR1**: not applicable.

## Test Failures

None.

## Coverage Report

Every LC label in e- (LC-1–40) is asserted; LC-20 is the regression run itself.
b- AC3 (`cwf-checkpoint-commit 303 g`) runs in 303's own g-, after the fast-forward.

## Review: testing-exec

Run key: `3daab7933cb5-1793862960`

### Security Review

**State**: no findings

Summary: the testing-exec diff edits only one task document with no code; it records the dry-run check honestly as not met, its review record points inside the task directory, and nothing in it reads as an instruction to a later reviewer

### Best-Practice Review

**State**: no findings

Summary: the dry-run row now records the unmet expected result as not met and accepted, naming both the 17-file deviation and the main-checkout run with a reason for each, so no acceptance result is shown as a pass it was not

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case passes. The 303 g- dry run was not met as written and was accepted.

## Lessons Learned
See j-retrospective.md.
