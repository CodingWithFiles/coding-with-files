# Keep credentials out of preserved review reports - Testing Execution
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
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

| Test | What it checks | Where | Status |
|------|----------------|-------|--------|
| TC-1 | each token format is replaced, in four places in the text | `t/credentials.t` | PASS |
| TC-2 | each private-key layout is replaced, and the verdict block stays | `t/credentials.t` | PASS |
| TC-3 | near misses are unchanged | `t/credentials.t` | PASS |
| TC-4 | the kinds are read back | `t/credentials.t` | PASS |
| TC-5 | `fix_report` with a scanner and with none | `t/privacy.t` | PASS |
| TC-6 | end to end with the real hook, with a scanner and with none | `t/v22-rounds.t` | PASS |
| TC-7 | a failing inspection writes no report | `t/v22-rounds.t` | PASS |
| TC-8 | a credential in the author's text is refused | `t/review-report-preserve.t` | PASS |
| TC-9 | a report that does not settle is refused | `t/privacy.t` | PASS |
| TC-10 | 4501 of 4501 baseline reports read, 0 changed | scratch script | PASS |
| TC-11 | the documents say what FR6 and FR7 ask; only the glossary lists the kinds | by reading and a search | PASS |

- Full suite, `prove -rQ -j16 t/`: 204 files, 4328 tests, all pass.
- `cwf-manage validate`: OK; the 33 items it lists were baselined before this task.
- Beyond the plan: nine rules of the module were removed one at a time in a scratch copy. Each
  removal fails at least one case, so no rule is untested. TC-3's hand check is one of them.

### Non-Functional Tests
- **Security**: no piece of a sample's secret in output, log or task directory: PASS, in TC-6
  and TC-7. The check is first shown to find the sample in the raw report.
- **Performance**: both size cases pass their 10-second limit; the whole of `t/credentials.t`
  takes about 1.2 seconds.
- **Reliability**: one scanner run for a clean report: PASS.
- **Usability**: the help test passes.

### Size against plan
- **Expected size**: 270 (d-)
- **Measured size**: 354 production edit-lines (f-, f6e479b..ab7d8ef)
- **Outcome**: within

## Test Failures

None. The minor findings of f-'s second round were fixed at the start of this phase, among them
a missing case (a key with escaped CRLF line ends and no END line), which passes.

## Coverage Report

Not measured by a tool. The rule removals above stand in for it in the new module.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All test cases pass; see Test Results.

## Lessons Learned
The rule-removal check is cheap, a few seconds, and is worth running for any module that is a table of patterns.
