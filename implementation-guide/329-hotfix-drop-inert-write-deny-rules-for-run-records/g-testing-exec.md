# Drop inert Write deny rules for run records - Testing Execution
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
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

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | generator shape | PASS | `t/trust-files.t`: 2 Edit denies per name, no Write |
| TC-2 | fresh merge | PASS | merge TC-1/TC-6 unchanged, green |
| TC-3 | retired removed, user denies kept in order | PASS | TC-6c `is_deeply` + regex |
| TC-4 | idempotent | PASS | TC-6c second run byte-identical |
| TC-5 | other Write denies kept | PASS | TC-6c literal check |
| TC-6 | docs | PASS | no "Edit and Write denies" for run records under `.cwf/docs`; `security-review.md:699` says "Edit denies" |

### Non-Functional Tests

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-7 | prove + validate | PASS | 193 files, 3905 tests; `validate: OK` |
| TC-8 | owner merge + restart, no warnings | PASS | after the owner's merge, settings hold the six Edit denies and none of the six Write ones (+1/−7); the owner restarted and confirms the warnings no longer appear |
| TC-9 | Write-tool probe refused | PASS | after the restart: "File is in a directory that is denied by your permission settings"; no `000-probe` directory afterwards |

### Size against plan
- **Expected size**: -
- **Measured size**: -
- **Outcome**: no comparison: d- not an integer ("~40 lines net"); actual +47/−8 lines (corrected at j-).

## Test Failures

None.

## Coverage Report

No coverage tool; every acceptance criterion (AC1–AC7) has a passing test case above.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-9 pass. The warnings are gone, and the Write tool is still refused on a
run-record path by the `Edit(...)` deny alone. Review round `5393ba92db35-1797773285`:
security, best-practice and privacy clean.

## Lessons Learned
The live probe confirmed what the documentation and the warning only stated: an `Edit(...)`
deny alone refuses the Write tool.
