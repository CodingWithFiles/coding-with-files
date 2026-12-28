# Keep launch ledger readable on reviewer resume - Testing Plan
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Keep launch ledger readable on reviewer resume.

## Test Strategy
### Test Levels
- **Unit Tests**: the reader and the clearing, on fixture ledgers with fixed clocks
- **Integration Tests**: the real start and stop hooks, and the classifier as a command
- **Acceptance Tests**: AC7 and AC8 by reading the changed documents against the table

### Test Coverage Targets
- **Critical Paths**: every acceptance criterion of b- has at least one test case below
- **Regression**: the full suite passes

## Test Cases
### Functional Test Cases
- **TC-1** (AC1, AC2, AC3): the first line stands. `t/run-marker-contract.t`, replacing TC-14
  - **Given**: a ledger with a second line for a reviewer, naming the same run, a later run, or an earlier one, and a line for another reviewer
  - **When**: the ledger is read
  - **Then**: it reads, the first reviewer has the first line's run, and the other reviewer has its own

- **TC-2** (AC5): a bad second line still fails the file
  - **Given**: a second line for a known reviewer whose run id is badly formed
  - **When**: the ledger is read
  - **Then**: `malformed`

- **TC-3** (AC1, AC2): resume through the real hooks. `t/pretooluse-changeset-review-capture.t`, which already has an archived earlier run and a check on held reports; d- named the stop hook's test file
  - **Given**: a reviewer launched in an earlier, archived run A, and the real start hook fired for the same reviewer under the current run B
  - **When**: that reviewer's report arrives, and another reviewer's launched in run B
  - **Then**: the first is held as late for run A, the second is captured in run B, and the ledger still reads

- **TC-4** (AC4): clearing keeps the launch line. `t/artefacthelpers.t`
  - **Given**: a launch line past retention and a resume line within it, for one reviewer
  - **When**: the next round opens
  - **Then**: the reviewer still has the launch run

- **TC-5** (AC4): clearing drops a reviewer whole
  - **Given**: a reviewer whose lines are all past retention, and one within it
  - **When**: the next round opens
  - **Then**: only the second is left

- **TC-6** (AC4): the oversize path follows the same rule
  - **Given**: the ledger of TC-4 made larger than the size limit with lines past retention
  - **When**: the next round opens
  - **Then**: the ledger reads, and the reviewer still has the launch run

- **TC-7** (regression): the capture record is still judged by line. No new test: `t/artefacthelpers.t`, "the record is compacted by retention, never reset", already checks it
  - **Given**: a capture record with lines past retention and within it
  - **When**: the next round opens
  - **Then**: only those within it are left

- **TC-8** (AC6): each failed read has its own value. `t/security-review-classify.t`, beside TC-27
  - **Given**: a ledger that is malformed, too large, or a symlink
  - **When**: the round is classified
  - **Then**: `ledger-malformed`, `ledger-oversize` or `ledger-unreadable`, and the verdicts still print. TC-27a still gives `ledger-absent` with no file

- **TC-9** (AC7, AC8): the documents agree
  - **Given**: the changed documents and comments
  - **When**: each mention of an attribution value, a repeated id or the clearing rule is read
  - **Then**: it matches the reference table and D1 and D2, or points to them

### Non-Functional Test Cases
- **Security Tests**: TC-1 covers the planted line. TC-8's malformed fixture holds a marker text, and the output does not contain it

## Test Environment
### Setup Requirements
- The fixtures the four test files already have; no database, network or new module

### Automation
- `prove -rQ -j16 t/`

## Validation Criteria
- [x] All test cases passing
- [x] TC-1, TC-3, TC-4, TC-6 and TC-8 fail on the code as it was before this task
- [x] Full suite passing, and `cwf-manage validate` OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All nine cases pass. The five meant to fail on the old code did.

## Lessons Learned
Firing the real start hook, not planting the second line, showed the fault as it happens.
