# Stop v2.2 migration running target repo programs - Testing Execution
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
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

## Changed since the f- round
The nine findings applied from that round:
- The refusal for an unreadable object says when git did not run or did not finish, and names a submodule as
  a possible cause.
- The cause table is gone; the messages use the cause `record_state` returns.
- The remark about conversions no longer says "above".
- The tests assert each route's exit status, use the shared git, permission and mode helpers, and lose one
  repeated subtest.

Found in this phase:
- TC-9 covered a link in place of a phase file only; it now covers one under a review directory too.
- TC-8's unreadable directory did not check that the directory is named; it does now.
- `--help` prints only the usage and the options, so the new "What is refused" section is seen only with
  `perldoc`. The `--write` option's text now says what is refused.

## Test Results

### Functional Tests
All in `t/migrate-v21-to-v22.t` (23 subtests), git 2.43.0.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | monitor, filters, submodule, hooks | PASS | nothing started in the three runs |
| TC-2 | fetch routes | PASS | five planned, and a missing commit object |
| TC-3 | the markers can fire (manual) | PASS | see below |
| TC-4 | the operator's environment | PASS | see below |
| TC-5 | the project config | PASS | |
| TC-6 | accepted | PASS | |
| TC-7 | refused for its content | PASS | |
| TC-8 | refused for its state | PASS | |
| TC-9 | links in the migration's own places | PASS | |
| TC-10 | undo | PASS | existing cases, unchanged |
| TC-11 | unreadable objects | PASS | |
| TC-12 | SHA-256, split index, linked worktree | PASS | |
| TC-13 | survey and text (by reading) | PASS | the "no git call" rows checked in the code |

**TC-3**: the new test file was run against the code as it was before this task. The marker ran in these runs:

| Route | Report | Report, stopped elsewhere | `--write` |
|---|---|---|---|
| file monitor | | yes | yes |
| filter, `clean` | | yes | yes |
| filter, `process` | | yes | yes |
| submodule's monitor | | yes | yes |
| `uploadpack`, `core.sshCommand`, `ext::`, transport alias | yes | | yes |
| missing commit object | yes | yes | yes |
| hooks | | | |

The object in the bundle was fetched in both runs made. No call before the fix starts a hook, so hooks are
exempt (AC2).

**TC-4, each guard taken out in turn** from the new script:
- without the removal of inherited git variables, the `GIT_COMMON_DIR` case fails;
- without the empty `core.fsmonitor` in the private config, the relative-path case fails.

**Existing tests**: the only existing line changed in the file is its import list.

### Non-Functional Tests
- **Security**: TC-1 to TC-4.
- **Reliability**: PASS. The target's index is byte-identical after each refused `--write`, and no temporary directory
  is left after a report or after an exit on a missing object.
- **Usability**: PASS (TC-7, TC-8, TC-11).

### Size against plan
- **Expected size**: 210 (d-)
- **Measured size**: 265 production edit-lines (f-, 89744b4..80baaaf)
- **Outcome**: within

## Test Failures

None open. While the tests were written:
- the marker program first read its input, so as a transport it hung the old script; it no longer reads;
- the mode guards were first taken after the mode was changed, and left directories that could not be removed.

## Coverage Report

Every row of FR4's table and each of AC1's routes has a case. Not tested: an older git, and macOS.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
Comparing the plan's cases with the tests one by one found two gaps that the review round had not.
