# collapse trunk branch config keys - Testing Execution
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Template Version**: 2.2
- **Review Anchor**: 017621310adab44bea2c46b4d5e8f1465e168d92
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
"Old code" is the anchor commit a4f7dab with the new test files copied in (see
Fail-first check).

| Test ID | Test Case | Status | On old code | Where |
|---------|-----------|--------|-------------|-------|
| TC-1–5 | trunk_ref resolves: no config, key set, no major_minor, retired key alone, both keys | PASS | n/a (no trunk_ref) | `t/versioning.t` |
| TC-6–12 | invalid JSON, unreadable, dangling link, `[]`, bad shapes, `--output=x` (no file created), `a..b` | PASS | n/a | `t/versioning.t` |
| TC-13–17 | `@{-1}` literal, tag-only `release`, no main, ESC / U+009B escaped, git failure is not "no branch" | PASS | n/a | `t/versioning.t` |
| — | a `'` in the value cannot close the message quotes (security review fix) | PASS | n/a | `t/versioning.t` |
| TC-18 | TC-NF1 moved to `versioning.main_branch: ".."` | PASS | FAIL | `t/security-review-changeset.t` |
| TC-19–22 | anchor from configured trunk; retired key ignored; branch beats same-named tag; no major_minor | PASS | FAIL | `t/security-review-changeset.t` |
| TC-23–24 | invalid JSON refuses, no changeset written; no main refuses with the FR3 message | PASS | FAIL | `t/security-review-changeset.t` |
| TC-25–27 | retired `trunk` reported with replacement, value never kept, not a violation; `source-management` fix text | PASS | FAIL | `t/validate-config.t` |
| TC-28 | tag_at follows `versioning.main_branch` | PASS | PASS | `t/versioning.t` |
| TC-29 | FR5 docs grep | PASS (no hits) | — | `git grep` |
| — | delete regression (`t/task-workflow-delete-merged.t`) | PASS | — | one regex updated |

### Fail-first check (best-practice review #1)
- **Setup.** `git archive a4f7dab .cwf` was unpacked into scratch, the four new test files
  were copied beside it, and `prove` was run there.
- **Changeset tests.** Subtests 9–11 (TC-18 to TC-24) fail on the old code. Subtest 41 also
  fails, but only because the scratch tree has no `.claude/`; that failure is unrelated.
- **validate-config tests.** Subtests 5–6 (TC-25 to TC-27) fail on the old code.
- **versioning.t.** It cannot load on the old code, because `trunk_ref` does not exist there.
- **TC-28.** It passes on the old code: `tag_at` already read `main_branch`. It is kept as a
  regression guard, not as evidence of this task's change.

### Non-Functional Tests
- **Security.** TC-11, TC-13, TC-14, TC-16, TC-17, TC-21 and the quote case: PASS.
- **Reliability.** TC-3, TC-6–9, TC-22 and TC-23: PASS.
- **Usability.** Every refusal names `versioning.main_branch` or the file, and TC-14 and TC-15
  also name the default.

## Test Failures
None on the task branch.

## Coverage Report
- `prove -r t/`: 153 files, 3128 tests, all pass.
- `cwf-manage validate`: OK.
- Every refusal path in `trunk_ref` is exercised at least once.
- The `cwf-manage` obsolete-key line was run end to end (best-practice review #1):
  - A temporary `"trunk": "SENTINEL-trunk-value"` was written to the live config, and
    `cwf-manage validate` was run.
  - The output was `[CWF] validate: CONFIG - …/cwf-project.json sets 'trunk', which CwF no
    longer reads (reported, not a violation); set 'versioning.main_branch' instead`,
    followed by `validate: OK`.
  - The sentinel was not printed. The config was restored from the backup, and
    `git status` was clean afterwards.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/296-chore-collapse-trunk-branch-config-keys/changeset-reviews/testing-exec/017621310ada-1791180234/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 29 planned cases, plus the quote-escaping case, pass. The tests for this task's
behaviour changes were shown to fail against the anchor code.

## Lessons Learned
Running `git archive <anchor>` plus `prove` gives a cheap fail-first check after the fact.
Exercising the user-facing line end to end on the live config, then restoring it, costs
one run.
