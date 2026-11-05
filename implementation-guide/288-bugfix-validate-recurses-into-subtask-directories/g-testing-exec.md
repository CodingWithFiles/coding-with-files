# validate recurses into subtask directories - Testing Execution
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.2
- **Review Anchor**: 9437b9069720ac9e9fa90468ecedf1dae464c626
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (non-root; `permissions_enforced` true, so no
      permission case skipped; symlinks supported)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
Run at the f- checkpoint (`9437b90`). Fail-first evidence is in `f-` Step Results.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-W1–W8 | walker: identity, symlinks, rejected dirs, unparseable name, unreadable/unsearchable children, start cases, args (incl. unknown option), callback errors | PASS | `t/taskpath.t` |
| TC-V1–V3 | subtask and sub-subtask Status; sidecars and `plan-reviews/` ignored; unparseable subtask checked | PASS | `t/validate-workflow.t` |
| TC-V4 | unreadable, unsearchable, unprintable, under-unparseable subtasks; top-level pair; `off_set_scan()` snapshot | PASS | |
| TC-V5–V7 | symlink containment; top-level reports stay top-level; top-level file checked once | PASS | guards |
| TC-V8 | root: regular file, dangling link, symlinked valid root, unreadable, unsearchable | PASS | |
| TC-V9–V12, V10a | unsafe top-level name, unsafe subtask segment, file name ending in `\n`, unsafe Status values, `Done` by task-path | PASS | V10a added from the f- security finding |
| TC-C1 | `clamp_status_value` allowlist | PASS | `t/tasklayout.t` |
| TC-I1–I4 | recency null at ~12 h; equal recency and equal progress go to the lower number; recent task wins | PASS | `t/taskcontextinference.t` |
| TC-S1 | `cwf-manage validate` with an unsearchable root: exit 1, `WORKFLOW` line, `[SECURITY]` still printed | PASS | `t/cwf-manage-phase-set-history.t` |

### Non-Functional Tests
- **Regression**: `prove -r t/` — 141 files, 2874 tests, PASS.
- **Acceptance (AC7, FR4)**: `cwf-manage validate --verbose` on this repository is
  `OK` and byte-identical to the Step 1 baseline.
- **Performance (NFR1)**: full suite 217 s wall, the same as the f- run (217 s).
  `t/taskcontextinference.t` is 13 s, against 12 s for the HEAD version of the file.
- **Security (NFR4)**: TC-W2, TC-W6, TC-V5, TC-V8, TC-V9–V12, TC-V10a, TC-C1.

## Test Failures
None.

## Coverage Report
Every AC maps to a named passing test (the e- mapping plus TC-V10a). No
line-coverage tool is used in this project.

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
Every planned test case passes. No failures, and no permission or symlink case was skipped.

## Lessons Learned
- A byte-identical `validate --verbose` baseline is a cheap guard for "top-level output
  unchanged".
