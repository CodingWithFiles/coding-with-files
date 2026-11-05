# validation and remaining walker sites - Testing Execution
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.2
- **Review Anchor**: 6bff8c26e6e68ab33f8e43d414995c987e58d253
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
Run at `6bff8c26` (f- checkpoint, review fixes included). Environment: non-root,
`permissions_enforced` true; **no case skipped** (the verbose run of the twelve
files below has no `# SKIP` line). The red of each fail-first case was recorded
in f- per step.

### Functional Tests
`prove -r -v` over the twelve files carrying the 289.4 cases: 303 tests, all pass.

| ID | Where | Kind | Status | Notes |
|---|---|---|---|---|
| TC-1 | `t/validate-walker.t` | guard | PASS | six trees, library and command layer, against `golden.json` |
| TC-2 | `t/taskcontextinference.t` | guard | PASS | |
| TC-3 | `t/taskpath.t` | fail-first | PASS | |
| TC-4 | `t/tasklayout.t` | fail-first | PASS | |
| TC-5 / 5b | `t/validate-workflow.t` | fail-first / guard | PASS | |
| TC-5c | `t/validate-consistency.t` | guard | PASS | |
| TC-6 | `t/validate-walker.t` | fail-first | PASS | file and link-to-file root |
| TC-7 / 7d | `t/validate-walker.t` | fail-first | PASS | subtask, top-level, root; `000` and `r--` |
| TC-7b | `t/validate-walker.t` | fail-first | PASS | |
| TC-7c | `t/validate-walker.t` | guard | PASS | green before (Consistency never walked `8x-junk`); the double report it targets is shown by TC-7/7b |
| TC-8 | `t/validate-workflow.t` | guard | PASS | the `r--` root half was red (f- Step 3) |
| TC-9 | `t/validate-consistency.t` | fail-first | PASS | |
| TC-10 | whole suite | guard | PASS | TC-V3/V4 unchanged; TC-20/21 rewritten |
| TC-11 | `t/broken-tree-entry-points.t` TC-5.2 | guard | PASS | integrity first, banner, exit 65 |
| TC-12 / 12b / 12c | `t/phase-set-history.t` | fail-first / guard | PASS | |
| TC-13 | `t/tasklayout.t` | fail-first | PASS | |
| TC-14 / 14b | `t/record-phase-sets.t` | fail-first / guard | PASS | |
| TC-15 / 16 / 17 | `t/taskcontextinference.t` | fail-first | PASS | |
| TC-18 / 18b / 18c | `t/backlog-bootstrap-changelog.t` | fail-first | PASS | |
| TC-19 | `t/checkpoint-commit-staging.t` | guard | PASS | resolution refuses first (f- Step 8) |
| TC-19b / 19c / 19d | `t/checkpoint-commit-staging.t` | fail-first | PASS | |
| TC-20 / 20b / 20c / 20d | `t/validate-perl-conventions.t` | fail-first / guard | PASS | |
| TC-21 | `t/taskpath.t` | guard (re-pointed) | PASS | Workflow `_walk`, Consistency walk |
| review | `t/validate-workflow.t`, `t/taskpath.t` | fail-first | PASS | symlinked-root count; `unreadable_detail`, `list_files` |

Whole suite: `prove -r t/` — Files=146, Tests=2952, PASS. `cwf-manage validate`: OK.

### Non-Functional Tests
- **Regression (parent AC10)**: `<scratch>/task-289.4/ac10.pl` at `6bff8c26`
  against 289.1's `.cwf/` (`c4c8dea5`), in a scratch clone clamped by
  `fix-security`. Every exit 0, stdout non-empty and byte-stable over three runs;
  stdout and stderr IDENTICAL for status text, `--depth=-1`, JSON and
  `validate --verbose`.
- **Performance (parent AC11)**, median of three (new / old): status text 1.105 /
  1.070 s, `--depth=-1` 1.131 / 1.123 s, JSON 1.141 / 1.119 s, validate 4.988 /
  5.663 s. Status is within 3%, i.e. noise; validate is about 12% faster, as
  Workflow now walks once where it listed the top level and walked as well.
- **Security (NFR4)**: TC-5, 5c, 7b, 9, 15, 17, 18b/c, 19/19c/19d pass: no raw
  control byte reaches output, no symlinked phase file is read or counted.
- **Usability (NFR2)**: TC-7 asserts the existing unreadable wording; TC-17 and
  TC-19b the new messages.
- **Reliability (NFR5)**: TC-6, 7, 12–14, 19b: no unreadable case reads as empty
  or missing.

## Test Failures
None.

## Coverage Report
No line-coverage tool in this project. Every b- AC (AC1–AC11) and every
design-added case has a named passing case (table above).

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/testing-exec/6bff8c26e6e6-1790873676/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass, none skipped; parent AC10 identical, AC11 recorded.

## Lessons Learned
Check a fail-first label against the red run recorded in f-, not the plan's label.
