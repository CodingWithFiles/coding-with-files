# Keep deny rules and sandbox settings on update - Testing Execution
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps

## Test Results

### Functional Tests

TC-1 to TC-12 are the cases `Task 352 TC-n` in `t/cwf-claude-settings-merge.t`.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 to TC-12 | The merge, case by case | PASS | Eleven of the twelve failed on the script as it was |
| TC-13 | The trust-file denies, once each, and the retired ones | PASS | Checked by `user_denies` in the cases above, and by the file's TC-6c |
| TC-14 | Install and update, own entries | PASS | Below |
| TC-15 | The documents against the behaviour | PASS | Below |

**TC-14**, in four scratch projects, on this phase's committed work. Each starts with its own settings: `Read(./.env)` with a `sandbox` block, or a whole hand-written set for `~/.ssh` with both keys.

| Own settings | Installed new | Release before the fix | Updated from it to this one |
|---|---|---|---|
| One rule and a block | Kept | Rule and block deleted | Kept (put back by hand first) |
| A whole set | Kept, with the "kept" line | Deleted | Kept, with the "kept" line |

`cwf-manage validate` was OK after both updates.

**TC-15**: the statements of `sandboxing.md` and `INSTALL.md` are those TC-1 to TC-10 check, but for these, run by hand in a scratch project: the merge asks for both files to be committed while the feature is on; a path listed and taken off before a commit stays without a line; `git restore` and a merge clear it; a set put back by hand and committed without `cwf-project.json`, whose committed copy has the feature on, is taken for CwF's, and each removal is printed; committed with it, the set is kept. That `allowRead` reopens a denied path is Claude Code's behaviour and was not run.

### Non-Functional Tests
- **Regression**: `prove -rQ -j16 t/`: 206 files, 4451 tests, all pass. `cwf-manage validate`: OK.
- **Security**: TC-7's case with another repository's `GIT_DIR`, and TC-9's escaping, pass.

### Size against plan
- **Expected size**: about 100 lines net, in d-
- **Measured size**: not compared
- **Outcome**: no comparison: d- not an integer

The two reviewed windows held 290 and 39 production edit-lines, documents not counted. Edit-lines count deletions too, so they are not the net figure of d-.

## Test Failures

One, found by f-'s review and fixed here. With the feature off, `"enabled": true` and `"failIfUnavailable": "true"` (a string) made the merge print the "kept" line falsely: a failed test in a list of arguments was no argument at all. The new case for it failed before the fix and passes after.

f-'s other findings are fixed here too: one loop where there were two, the shared list in the test file, the duplicate cases removed, and `settings.local.json` named in the document again.

## Coverage Report

No coverage tool is used. Every branch that removes, keeps or refuses has a case.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
Write an expected value out in full. One taken from the result proves nothing.
