# Review changeset can miss a hidden submodule - Testing Execution
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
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
"Before" is the result on the code as it was before the fix.

| Test | Case | Before | Now |
|------|------|--------|-----|
| TC-1 | the option's place | fail | PASS |
| TC-2 to TC-5, TC-12 | added, removed, moved; `all` in each of three places | fail (9 of 9) | PASS |
| the same | no setting | pass | PASS |
| TC-6 | edited, untracked-only, and the advice | fail | PASS |
| TC-7 | v2.2, staging leaves it out | fail | PASS |
| TC-8 | v2.1, staging leaves it out | fail | PASS |
| TC-9 | what must not stop | pass | PASS |
| TC-10 | `--add` with a pattern-like name, three spellings | fail | PASS |
| TC-11 | a check that cannot run | fail | PASS |
| TC-13 | the changelog's command | pass | PASS |
| TC-14 | `status` with a hidden submodule | fail | PASS |

The file replaced by a submodule (TC-7, TC-8) and the `./` and absolute spellings (TC-10) were
added in f-'s fix round, and failed on the code as it stood then.

### Non-Functional Tests
- **Failing first (AC5)**: as the table shows.
- **Nothing else changed (AC3)**: the no-setting cases pass before and after. The full suite passes:
  198 files, 3,999 tests. Under `t/` the task only adds lines: no expectation changed.
- **Each rule is held (AC6)**: 12 removals, one at a time in a scratch copy. Each made at least one
  more test fail than the unchanged copy, which fails one test because the copy lacks a file.
- **Closed phases (AC8, NFR5)**: `cwf-manage validate --verbose-baseline` prints the same as before.
- **Not run here**: a git that itself leaves a submodule out when staging. The stand-in `git`
  imitates it from git's source; this machine has 2.43, which does not do it.

### Size against plan
- **Expected size**: 80 (d-)
- **Measured size**: 95 production edit-lines (f-, b3ba296..ceba7c4)
- **Outcome**: within

The 95 counts the hash file (10) and the Perl convention (6); the five code files are 79. Net
production code is 57 lines against the goal of 40.

## Test Failures
One, not caused by the change. `t/security-review-changeset.t` TC-1.5 fails when the suite is
started as a shell background job, because such a job ignores SIGINT and the test sends one.
- **Reproduce**: `prove t/security-review-changeset.t & wait`
- In the foreground it passes. Entered in the backlog.

## Coverage Report
Every answer FR1 lists is checked in every place a setting can live, and every new stop is checked
on a hit and when the check itself fails.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
Run the suite in the foreground: as a shell background job it ignores SIGINT, and one test needs it.
