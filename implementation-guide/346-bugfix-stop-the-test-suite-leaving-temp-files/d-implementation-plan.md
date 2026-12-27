# Stop the test suite leaving temp files - Implementation Plan
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Template Version**: 2.2

## Goal
Change the test library so that a test file cleans up after itself, and take out the clean-up that this
replaces.

## Trade-offs
- **Spends / buys**: spends a little `Efficient` (one directory a process); buys `Correct` (nothing left,
  and a leak fails) and `Simple` (one clean-up in place of thirteen).
- **Expected size**: about 35 lines added to the test library and `pretooluse-payload-capture.t`, about 110
  removed from thirteen tests; about 80 lines of new test cases
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Files to Modify
### Primary Changes
- `t/lib/CWFTest/Fixtures.pm`: D1 to D4, before the privacy-home block, so that home lands in the
  directory too; the `@SCRATCH_PARENTS` list and its `END` block go, and the comment on `scratch_leaf` says
  what now removes the scratch
- `t/pretooluse-payload-capture.t`: D5

### Supporting Changes
- The thirteen tests that c- lists: the clean-up list, what fills it and what empties it go, with the
  comments that describe them and imports that nothing else in the file uses. The check for an empty root in
  `security-review-classify.t` stays; its comment gives the reason that remains, live scratch. `chdir` in an `END` block stays, as do removals that are part of a
  test case
- `t/cwftest-fixtures.t`: test cases for the clean-up

- **Deletes**: @CLEANUP_OUT, @CLEANUP_SCRATCH, @CLEANUP_PARENTS, @CLEANUP_SYMLINK, @SCRATCH_PARENTS, @SCRATCH_LITTER

## Implementation Steps
### Step 1: The clean-up
- [ ] Write the test cases of e- in `t/cwftest-fixtures.t`; see them fail
- [ ] Change `Fixtures.pm`: make the directory, resolve and check its path, only then ask `scratch_parent`
  and keep both paths; at exit compare names from a directory listing as literal text (no `glob`, which
  splits on spaces), remove, look again, report. A scratch base that does not exist holds nothing to
  remove; any other failure to list it is named on stderr and fails the test file. See the cases pass

### Step 2: The test that writes to `/tmp`
- [ ] Change the subtest as D5 says; where `/tmp` is not writable, skip the two new assertions. Ask under
  `use filetest 'access'`: plain `-w` reads the mode bits only, and says yes on a read-only mount
- [ ] Run the file where `/tmp` is writable and where it is read-only

### Step 3: The clean-up that is no longer needed
- [ ] Take it out of the thirteen tests and `Fixtures.pm`
- [ ] Run those tests, each with the count of assertions it had before

### Step 4: Validation
- [ ] Full run in a new, empty `TMPDIR` with `/tmp` writable: compare the temp area before and after (AC1)
- [ ] `cwf-manage validate`

## Code Changes
None shown: c- describes the block, and the rest is removal.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The steps ran in order. Review then changed the path check and the report of what could not be removed.

## Lessons Learned
Ask of each new test what it does when the code is not there yet, if it deletes anything.
