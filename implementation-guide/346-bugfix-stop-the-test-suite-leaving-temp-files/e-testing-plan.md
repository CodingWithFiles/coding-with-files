# Stop the test suite leaving temp files - Testing Plan
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Template Version**: 2.2

## Goal
Show that a test file leaves nothing behind, that nothing else is touched, and that a leak fails.

## Test Strategy
### Test Levels
- **Unit**: `t/cwftest-fixtures.t` runs small test files as child processes, each loading the test library
- **System**: full runs of the suite, with the temp area compared before and after

### Test Coverage Targets
- Each acceptance criterion of b- and each decision of c- has a case below.

## Test Cases
### Functional Test Cases
- **TC-1 (AC2)**: a test file leaves a file, a directory, a repository's scratch and a link in the scratch
  base
  - **When**: it exits 0, and again with 3
  - **Then**: all are gone, its status is unchanged, stderr is empty
- **TC-2 (AC3)**: beside its scratch stands an entry with the same name plus one more character
  - **Then**: the entry stays
- **TC-3 (AC4)**: the leftovers of TC-1, with `remove_tree` replaced by one that does nothing
  - **Then**: exit 0 becomes 1, exit 3 stays 3, and each leftover is named on stderr
- **TC-4 (D3)**: a scratch base that does not exist, and one that cannot be listed
  - **Then**: the first passes; the second fails and is named
- **TC-5 (D4)**: a test file forks a child that ends with a plain `exit`
  - **Then**: the parent still has its files
- **TC-6 (D2)**: the directory's path resolves to nothing. `remove_tree` is a no-op in this case, so that a
  broken check cannot delete live scratch
  - **Then**: loading dies, says why, and removes nothing
- **TC-7 (D5)**: `t/pretooluse-payload-capture.t`, once where `/tmp` is writable and once where it is
  read-only
  - **Then**: it passes both times, skips two assertions only where `/tmp` is read-only, and leaves no
    `-tool-check` directory in `/tmp`

### Non-Functional Test Cases
- **TC-8 (AC1)**: a full run with `TMPDIR` set to a new, empty directory, `/tmp` writable
  - **Then**: the directory is empty; no new entry in `/tmp` or the scratch base comes from the suite
- **TC-9 (AC5)**: the same run beside one of the commit before
  - **Then**: the same files pass; the number of tests differs only by the cases added here
- **TC-10**: the thirteen tests changed, each run alone before and after
  - **Then**: the same count of assertions, all passing
- **TC-11 (mutations)**: take out in turn the sweep of the scratch base, the second look, the process check
  and the path check
  - **Then**: a case above fails each time

## Test Environment
- TC-7 and TC-8 need one run outside a sandbox that makes `/tmp` read-only.

## Validation Criteria
- [ ] Every case passes
- [ ] `prove -rQ -j16 t/` passes
- [ ] `cwf-manage validate` reports OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eleven cases pass.

## Lessons Learned
A read-only `/tmp` hides a leak, so the full run has to say which kind it had.
