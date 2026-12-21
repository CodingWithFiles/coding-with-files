# History scan misses reused-content file names - Testing Execution
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Test Results

Full suite: 193 files, 3,942 tests, all passed. `cwf-manage validate`: OK.

### Functional Tests

| Test ID | Test Case | Failed before the change | Status |
|---------|-----------|--------------------------|--------|
| TC-1 | A name is found when another path has its content, in four forms | yes, all four | PASS |
| TC-2 | Content is judged under each path, a pair once | yes, all three forms | PASS |
| TC-3 | Every scan checks a submodule's name | yes | PASS |
| TC-4 | No setting hides a submodule | yes | PASS |
| TC-5 | The commit check handles submodules | yes | PASS |
| TC-6 | `verify` fails on such a file name; `rewrite` stops before it starts | yes | PASS |
| TC-7 | A scan in a subdirectory gives what it gives at the top | yes | PASS |

### Non-Functional Tests

| Test ID | Test Case | Failed before the change | Status |
|---------|-----------|--------------------------|--------|
| TC-8 | A record that cannot be parsed stops the scan | yes, except the header (guard) | PASS |
| TC-9 | A missing blob stops the scan | guard | PASS |
| TC-10 | No output holds the term | checked in the cases above | PASS |
| TC-11, TC-12 | Places, first commit and bare repository as before | guard | PASS |
| TC-13 | Scan time | not applicable | PASS |

**TC-13**: the history scan of this repository with a synthetic term list, one scanner after the
other over the same refs.

| Scanner | Time | Findings |
|---------|------|----------|
| at `0eceb283` | 331 s | 662 |
| changed | 328 s | 662 |

The two outputs are identical byte for byte, so nothing is lost, and no name in this
repository's history was being missed for these rules. One run each: the times show no
slowdown near the limit of 10%, not that the change is faster. Reading the change shows one git
process for each batch of contents and none for each entry.

### Size against plan
- **Expected size**: 120 (d-)
- **Measured size**: 182 production edit-lines (f-, 0eceb28..97b6078)
- **Outcome**: over
- **Reason**: estimate: replacing the old parsers counts their removal as well, and the comments
  above them were rewritten. The scanner grew by 25 net lines, under the goal of 40

## Test Failures
None in this phase. The one failure in f- was a wrong expectation in the new TC-6 case.

## Coverage Report
Every acceptance criterion of b- has a case or a recorded result above. No review ran in this
phase, as nothing under review changed since f-'s round.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All cases and the full suite pass.

## Lessons Learned
Identical output from the two scanners is only evidence once the scripts' hashes show that they differ.
