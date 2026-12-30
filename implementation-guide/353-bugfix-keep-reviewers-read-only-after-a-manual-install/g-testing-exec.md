# Keep reviewers read-only after a manual install - Testing Execution
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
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
Run after the fixes for f-'s nine findings, which this phase's round reviews.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 to TC-7 | The check, and `--check` | As e- | As expected | PASS | `t/pretooluse-bash-tool-check-compose.t`, `t/tool-check-compose.t`, `t/tool-check-layer.t`, `t/agent-scope-lint.t` |
| TC-8 to TC-16 | The comparison, the merge, `seed-agent-scope` | As e- | As expected | PASS | `t/tool-check-seed.t`; TC-9 also through the hook. TC-16 changed after f-'s review |
| TC-17, TC-18 | The controls on the merge | As e- | As expected | PASS | `t/trust-files.t`, `t/cwf-claude-settings-merge.t` |
| TC-19 to TC-21 | The installer | As e- | As expected | PASS | `t/install-bash-reinstall.t` |
| TC-22 | Search for statements of the old behaviour | None left | None left | PASS | By hand, each hit read |
| TC-23 | Both manual methods and a clone of each, empty home directory | A call off the list refused, one on it not | As expected, four of four | PASS | By hand; before this task, neither call was refused |

The new cases also ran on the code before this task: `t/tool-check-compose.t`, `t/pretooluse-bash-tool-check-compose.t` and `t/install-bash-reinstall.t` fail there.

### Non-Functional Tests
The hook's time limits (`t/tool-check-layer.t`, TC-13 and TC-14) pass with the shipped list as one more layer.

### Size against plan
- **Expected size**: 550 (d-)
- **Measured size**: 944 production edit-lines (f-, c4f9c4a..a05e8dd)
- **Outcome**: over
- **Reason**: estimate: d- counted the new code, and too little for the text that it replaces: the guide, the comments and the old drift report are rewritten or removed

## Test Failures

None.

## Coverage Report

The whole suite passes: 206 files, 4,464 tests. `cwf-manage validate` is OK. Each acceptance criterion of b- has at least one case.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
After a wording fix, read the sentences beside it.
