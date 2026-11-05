# Recorded phase sets self-contained - Testing Execution
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.2
- **Review Anchor**: b2388a2688e2e5a9e9a2e7d662ae7b78edb9b6e5
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (temporary repos; `isolate_git`)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none open)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
All automated cases run under `prove`. The files are named where they are not the
obvious one.

| Test ID | Where | Status |
|---------|-------|--------|
| TC-1, TC-2, TC-3, TC-5, TC-6 | `t/tasklayout.t` (TC-20b's off-set case is now an admission) | PASS |
| TC-4 | `t/workflowfiles-v21.t` | PASS |
| TC-7 | `t/validate-templates.t` | PASS |
| TC-8 | `t/tasklayout.t` (`phase_names_union` unchanged) | PASS |
| TC-H1 | `t/workflowfiles.t` (adds `unreadable` after the robustness review) | PASS |
| TC-H2, TC-H3, TC-H4, TC-H8 | `t/tasklayout.t` | PASS |
| TC-H4, TC-H7 | `t/validate-workflow.t` | PASS |
| TC-H5, TC-H6 | `t/record-phase-sets.t` (incl. the Refusal kind) | PASS |
| TC-9, TC-10, TC-11 | `t/phase-set-status-no-git.t` | PASS |
| TC-12 to TC-19a | `t/phase-set-history.t` (plus the review additions: grafts, partial clone, same-number deletes) | PASS |
| TC-20 to TC-26 | `t/phase-set-history.t` (plus a `no-type` approval) | PASS |
| TC-27 | `t/cwf-manage-phase-set-history.t` (moved from the history file; f-) | PASS |
| TC-28 to TC-33 | `t/cwf-manage-phase-set-history.t` | PASS |

**Mutation checks**, from f-:
- dropping `--no-replace-objects` turns TC-18 red;
- applying adds before deletes turns 3 subtests red;
- dropping the graft and shallow-file neutralisation turns 4 assertions red.

### Acceptance (this repository)
- **TC-35a (header backfill)**:
  - report-only: 46 missing, 0 malformed;
  - `--write`: 46 plan docs, one inserted line each (`git diff --numstat` shows
    `1 0` × 46, and nothing else);
  - re-run: nothing missing.
- **TC-34 (validate)**:
  - default: `validate: OK`, and one line: `5 task(s) cannot be checked against
    history (no-templates): 1, 1, 1, 2, 3`;
  - `--verbose` adds Task 260 widened (`b-requirements-plan.md`) and `phase-set
    history: 284 agrees, 0 approved, 1 differs, 5 unverifiable, 0 failed`.

  - post-approval (owner's commit d0ff5e27): `--verbose` gives `Task 260 differs
    from history by owner approval` and `284 agrees, 1 approved, 0 differs, 5
    unverifiable, 0 failed`; `validate: OK`. PASS.
- **TC-35 (census)**: byte-identical to the Step 1 re-baseline after the
  backfill. That re-baseline differs from Task 285's file only by Task 285
  finishing and Task 286 existing (f- Step 1).
- **TC-36**: `prove -r t/` gives 137 files, 2821 tests, PASS (baseline 134 files,
  2775 tests). `cwf-manage validate`: OK.

### Non-Functional Tests
- **Performance (AC7)**:
  - the history check adds 2.7 s to `validate` (target ≤ 5 s);
  - `validate` takes 5.54 s, and `--verbose` 5.47 s;
  - status aggregator, slowest of 5: 1.855 s against a 1.98 s threshold (the
    baseline slowest was 1.651 s).
- **Security (NFR4)**: TC-18 (replace, grafts, `GIT_GRAFT_FILE`,
  `GIT_SHALLOW_FILE`), TC-19, TC-22 to TC-25, TC-30 and TC-33 all pass. Every git
  call in `CWF::PhaseSetHistory` goes through `_git`, which is checked by the
  mutation.
- **Reliability (NFR5)**: TC-16, TC-17 and TC-30 pass.
- **Usability (NFR2)**: TC-28 (the fix text names both remedies) and TC-29
  (quiet by default) pass.

## Test Failures
None open. The failures seen during exec (the `'preserve'` pin, the FR15
verbatim line, a TC-16 fixture bug, and the approved `no-type` still reporting)
were fixed in f-.

## Coverage Report
Every row of c- D5, including the `partial-clone` token added after review, has
at least one case. Each disposition is asserted through `violations()` or the
validate exit status.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Every automated case passes (TC-1–TC-33, TC-H1–TC-H8), plus the cases added
  after review; the full suite is 2821 tests, PASS.
- The acceptance checks on this repository match the plan: the backfill touched
  exactly 46 lines, the validate output is as expected, the census is unchanged,
  and timings are within threshold.
- The owner's Task 260 approval closed TC-34.

## Lessons Learned
An approval check needs a TTY by design, so its acceptance half can only be run
by the owner; plan for that handover up front.
