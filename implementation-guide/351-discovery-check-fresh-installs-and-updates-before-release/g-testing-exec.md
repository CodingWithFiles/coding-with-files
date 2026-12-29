# Check fresh installs and updates before release - Testing Execution
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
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
The answer in `f-` stands. A pass here means that the record is true, not that installs and updates are clean.

### Functional Tests

| Test ID | Test Case | Actual | Status |
|---|---|---|---|
| TC-1 | The comparisons report planted faults | 9 of 9 for files, hooks and rules; 11 of 11 for the user's work; the migration's record; every empty list refused. Two of the three sets were planted after the trials (see `f-`, step 2) | PASS |
| TC-2 | The four installs are judged (AC1) | `f-`'s table has a verdict for each part of "working". What follows the owner's confirmation was tried in one of the four, and the others say "not tried". The table gives results only: the raw output stays in scratch, as c- D8 decides | PASS |
| TC-3 | The two updates are judged (AC2, AC3) | A verdict for each part. The only difference in the user's work is F1 | PASS |
| TC-4 | The migration is judged (AC4) | Both tasks listed as v2.1; the 22 changed files are the 22 in its record; task 2's `c-` round opened | PASS |
| TC-5 | The faults are reproducible (AC5) | All five, below | PASS |

### TC-5: each fault again, in new boxes

| Fault | Seen again |
|---|---|
| F1 | The rule and the `sandbox` block are gone after the install and after the update. Nothing is printed |
| F2 | Two untracked links; `fix-security` prints `validate: OK`; `validate` exits 1 |
| F3 | `git add` exits 128, nothing staged |
| F4 | The review start is refused, before and after `b-` is committed. `status` exits 1 after both manual installs. The "corrupt" message prints on `git checkout main`. After a confirmation given with `b-` committed, the round opens with 0 lines to review, so that `b-` is waived |
| F5 | All layers `absent` after both manual installs and in a clone, while `validate` says OK. `cwf-manage update` in the clone sets it up |

- F4's first run did not show the "corrupt" message. The record did not say that init's commands must run first, since they set up the git hooks. The record was corrected and the run repeated
- F4's deprecated-key warnings and the waived `b-` show only after an owner's confirmation. They were seen again in a copy taken after one, as c- D8 allows

### Non-Functional Tests

| Test ID | Test Case | Actual | Status |
|---|---|---|---|
| TC-6 | The real home is out of reach (AC6) | Names, sizes and times of the git, Claude Code and tool-check settings, skills, agents, rules, hooks and documents in the home, listed with `find` before the first recorded trial and after the last box: 773 files both times. Two differ, in time only: the bookkeeping of the skills that Claude Code synchronises. No box can see them. This repository differs only by the task's files and `BACKLOG.md` | PASS |
| TC-7 | No private detail is kept (AC7) | The task's files and the added `BACKLOG.md` lines were searched with `grep` for the real user name, host name, home path, git name and git email: 0 lines each, and a planted value is found. The only home path in them is the made-up `/home/user`. The privacy scanner is clean on every commit | PASS |
| TC-8 | Nothing that ships changed | Outside the task's files, only `BACKLOG.md` differs from `main`. `validate` is OK. The suite passes: 206 files, 4,439 tests, no file skipped | PASS |

### Size against plan
- **Expected size**: -
- **Measured size**: -
- **Outcome**: no comparison: d- not an integer

The task changes no code.

## Test Failures
None left. The one miss, in F4, is described under TC-5.

## Coverage Report
Every comparison was shown to fail, every fault was seen twice, and each acceptance criterion of `b-` has a test case. `f-` lists what was not tried.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eight test cases pass.

## Lessons Learned
Say how a count was made next to the count.
