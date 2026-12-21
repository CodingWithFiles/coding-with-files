# add refs and identity options to history scrub - Testing Execution
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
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
`prove -v t/history-scrub.t`: 30 subtests, PASS, none skipped.

### Functional Tests
| Test | Proves | Status | Notes |
|------|--------|--------|-------|
| TC-1 | AC1 | PASS | |
| TC-2 | AC2 | PASS | adds a `HEAD` detached at an unlisted branch's tip |
| TC-3 | AC2 | PASS | |
| TC-4 | AC3 | PASS | |
| TC-5 | AC3 | PASS | differs from e-: `git fsck` refuses an `a>b` name with or without `--identities`, so no run on it verifies; the test asserts that is the only failure and the committer is unchanged |
| TC-6 | AC4 | PASS | |
| TC-7 | AC7 | PASS | literals recorded from the unchanged tool, two runs identical |
| TC-8 | AC5 | PASS | a label cannot malform an identity (its brackets are removed); the reachable malformed case is an identity with no `<…>` |
| TC-9 | AC6 | PASS | |
| TC-10 | AC6 | PASS | |
| TC-11 | AC10 | PASS | adds a `HEAD` detached at a branch's tip |
| TC-12 | NFR2 | PASS | |
| Symbolic `HEAD` whose branch name holds a term | FR7 | PASS | added in f- review |
| A name or header holding a term inside a longer word | FR7 | PASS | added in f- review |
| A ref name git would refuse | FR7 | PASS | added in f- review |
| An inherited `GIT_DIR` | NFR5 | PASS | added in f- review |

AC6 says a plain run's `verify` verdict is otherwise as today. It is now stricter in one way: a term in a ref name or an object header fails it. Such a run was reported as verified before, against the tool's stated purpose.

### Non-Functional Tests
- **Privacy (AC8)**: every new case but TC-7 and TC-12 asserts that no output, report or map holds a term.
- **Reliability (NFR5)**: ORIGIN's refs and objects are unchanged in every run and stop that the shared checks cover.
- **Full suite (AC9)**: `prove -rQ -j16 t/`: 193 files, 3932 tests, PASS. `cwf-manage validate`: OK.

### Size against plan
- **Expected size**: 160 (d-)
- **Measured size**: 344 production edit-lines (f-, 499fd6d..852298a)
- **Outcome**: over
- **Reason**: estimate: the first version alone was net 233 lines, so d- underestimated the options and `verify` checks; bought: the f- review rounds added net 39 for the `HEAD`, ref-name and `GIT_DIR` gaps.

## Test Failures
None open. TC-5 as planned failed at `git fsck`; see its note.

Found while testing, outside this task: `cwf-privgrep history` misses a file name holding a term when another path has the same content. It is in `BACKLOG.md` as "History scan misses a file name whose content another path already had".

## Coverage Report
No line-coverage tool is used here. Every FR2, FR4, FR5, FR8 and FR9 stop or failure in e- has a case. No case makes git itself fail, so the fixed messages for a failed ref move, `HEAD` move or prune are not exercised.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- Every planned case passes, TC-5 as amended above. The full suite passes on the final code (193 files, 3932 tests).
- Review: round 1 had one security finding: `verify` skipped a header named `type` or `object` whatever it held. A header is now skipped only when its value is the one git defines, with a test. Round 2 found nothing.
- a-'s success criteria are met, with TC-8's note on the malformed-label criterion.

## Lessons Learned
A skip by header name alone let private text through; judge the value as well.
