# Re-check trusted tool-check layers when used - Testing Execution
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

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

| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 to TC-3 | `t/io.t` | PASS | The case of a child that leaves its group was seen to fail with the kill by number removed |
| TC-4 to TC-6 | `t/tool-check-compose.t` | PASS | |
| TC-7 (AC1) | `t/tool-check-layer.t` | PASS | Failed on the old code: the exposed file's code ran |
| TC-8, TC-9 (AC2 to AC4) | `t/tool-check-layer.t` | PASS | 14 states, both trusted layers, three kinds of caller. Failed on the old code |
| TC-10 | `t/tool-check-layer.t` | PASS | Failed on the old code |
| TC-11 (AC4) | `t/tool-check-layer.t` | PASS | Failed on the old code |
| TC-12 | `t/tool-check-layer.t` | PASS | The old code has no child to fail |
| TC-18 to TC-20 (AC6) | `t/tool-check-seed.t` | PASS | Failed on the old code |
| TC-21 (AC6) | `t/install-bash-reinstall.t` | PASS | |
| TC-22 (AC7) | search and reading | PASS | No statement AC7 lists is left in code, tests or documents |

TC-19 is run through `seed`, not `on` and `off`: these two write the project-local `active`
themselves, so the user-global layer never decides what they print.

### Non-Functional Tests
Time (AC8), from the start of the hook until its output closes; the limit is 2.5 s.

| Test ID | Measured | Old code |
|---------|----------|----------|
| TC-13, all layers at the limit | 0.24 to 0.64 s | not failing |
| TC-14, a checked-in layer of 5 MB | 0.08 s | failed |
| TC-15, slow patterns | 0.09 to 0.75 s | failed; the call was allowed |
| TC-16, `perl` rules that do not end | 0.75 s | 8 s (stopped by the test) and 30 s |
| TC-17, guidance that nearly fills a layer | 0.21 s | not failing |

`t/tool-check-layer.t` takes about 12 s.

### Size against plan
- **Expected size**: 650 (d-)
- **Measured size**: 1044 production edit-lines (f-, f0b8a9f..a3ee72e)
- **Outcome**: over
- **Reason**: estimate: 480 of the lines are removals, many of them comments on the old read and on
  the alarm, and the estimate was too low for them. The code and documents added come to about 560
  lines.

## Test Failures
One, not of the product. A full run gave a failure in `t/cwf-manage-update-end-to-end.t`, TC-27: the
subtest died before its first check. Its fixture copies this repository, and the document and the hash
file were being edited while it ran. The file passed alone, and then the whole suite passed with the
files left untouched: 205 files, 4342 tests.

## Coverage Report
Every state of a layer is tested in each trusted layer of both plugins that read layers, and every
result of `call_in_child` is tested. A file that belongs to another account is tested on the
judgement alone, as planned, since a second account is not available.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-22 pass, the whole suite passes, and `cwf-manage validate` reports no violation.

## Lessons Learned
The full suite needs a repository that nobody edits while it runs.
