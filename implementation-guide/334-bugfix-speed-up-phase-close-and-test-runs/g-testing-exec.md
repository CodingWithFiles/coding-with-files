# Speed up phase close and test runs - Testing Execution
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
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
Run on `44824f6d`, f-'s last code, on an idle machine. The one change made since is under Test Failures.

### Functional Tests
| Test ID | Expected | Actual | Status |
|---|---|---|---|
| TC-1 to TC-11 | Failed calls are told apart and never kept | In the suite | PASS |
| TC-12 to TC-19 | A reused answer follows every listed change | In the suite | PASS |
| TC-20 | A close's gates see a commit made between them | No test of its own; existing `t/seal-closure.t` subtests do this (f-) | PASS |
| TC-21 | Repository-wide calls do not grow with the tasks | In the suite | PASS |
| TC-22 | A close at most 2,500 git calls, `validate` 2,000 | 2,001 and 1,771 | PASS |
| TC-23 | Old and new print the same | `validate` identical; the close identical but for the commit id | PASS |
| TC-24 | Each violation and refusal has a test | Table in f-; one gap found and filled | PASS |
| TC-25 | Subtests and assertions unchanged by the split | Compared in f- | PASS |
| TC-26 | The split files pass alone | See below | PASS |
| TC-27 | No write in the checkout or on a shared path | None in the checkout; one shared log, used by one test file only | PASS |
| TC-28 | `CLAUDE.md` has the parallel command, `shell-hygiene.md` no job count | Both so | PASS |

TC-26: `t/history-scrub.t`, `t/exec-changeset-reviewers.t`, `t/security-review-changeset.t` and one of the
two new scrub files passed here, each in its own `prove`; the third scrub file was last run alone in f-,
and has not changed since.

### Non-Functional Tests
TC-29, medians of three. "Before" is `09afcf2e`, timed in f- in alternated pairs. The final code was timed
by itself, then once more against the old: close 96.1 s to 21.6 s, `validate` 93.2 s to 17.8 s.

| | Before | After | Ratio | Target | Status |
|---|---|---|---|---|---|
| Close, elapsed | 96.4 s | 21.4 s | 0.22 | 0.33 | PASS |
| `validate`, elapsed | 93.2 s | 18.3 s | 0.20 | 0.33 | PASS |
| Suite, elapsed | 150.7 s | 61.2 s | 0.41 | 0.50 | PASS |
| Suite, CPU | 845.8 s | 673.4 s | 0.80 | 0.75 | Missed; accepted by the owner in f-, at 0.83 |

- **TC-30**: the suite passed in all three `-j16` runs: 197 files, 3,977 tests.
- **TC-31**: 116 net production lines, against the goal of 150.

### Size against plan
- **Expected size**: 220 (d-)
- **Measured size**: 457 production edit-lines (f-, 09afcf2..44824f6)
- **Outcome**: over
- **Reason**: estimate: too low for how much code is replaced and not added (in `.cwf/lib` and
  `.cwf/scripts`, 272 lines in and 156 out), and it could not foresee the header reads found in step 7

## Test Failures
- **A new warning**, seen in the traced suite: "Use of uninitialized value" from `Seal::task_context`. The key
  of a kept context held the task's number, which is undefined for a directory whose name has none. No
  answer was wrong. The path alone names the task, so the number is gone from the key. An assertion in
  `t/validate-reads.t` fails on the old code. The full suite then passed again, and `cwf-manage validate`
  is OK.

## Coverage Report
Every row of c-'s D5 and D8 has a test, as e-'s tables name them. No coverage tool is used here.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every test passes. Three of the four time targets are met; the fourth, the suite's CPU time, is the one the
owner accepted.

## Lessons Learned
Read the suite's stderr against the old code's, not only its result: that is where the new warning was.
