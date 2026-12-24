# Block releases with known security issues - Testing Execution
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] TC-20, the owner's push

## Test Results

### Functional Tests
Full suite at f1e31fea, after the fixes from f-'s second review: 203 files, 4,318 tests, all pass.

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 to TC-6 | The record, `retire`, `add`, `modify`, `validate` | `t/backlog-security-impact.t` | PASS |
| TC-7 to TC-12 | Closing a phase, finishing a task, the recorder | `t/deferred-security-finding.t` and `t/seal-closure.t` | PASS |
| TC-13 to TC-18 | The release check, by hand and through `git push` | `t/cwf-release-check.t`; the terminal cases of TC-16 ran and were not skipped | PASS |
| AC7 | An agent's push that skips the hook | `t/trust-files.t`; also denied on a fresh and an updated install | PASS |
| Installer | The hook and its part | fresh and updated installs | PASS |
| AC9 | The documents | Read against the list in b-: the glossary entries, "Author findings" and the exec skills agree | PASS |
| TC-19 | Ratings | 377 entries in both files, the same set; the owner confirmed the levels | PASS |
| TC-20 | The owner pushes a release tag | In their own terminal, on a scratch clone and remote. The tag with three medium issues open was refused, naming each. The other listed 5 fixed and 38 low issues, asked, and was pushed on `yes`; only that tag reached the remote | PASS |

### Non-Functional Tests
None: b- sets none.

### Size against plan
- **Expected size**: 900 (d-)
- **Measured size**: 1210 production edit-lines (f-, 4514bc7..27b9629)
- **Outcome**: within

## Test Failures
None in this phase.

## Coverage Report
Every acceptance criterion has a test case above. Not covered by the suite: `git ls-remote` against this project's real remote,
which the first real release will exercise.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All test cases pass, the owner's two steps included. One review round, on the fixes from f-'s second round: security,
best-practice and privacy found nothing.

## Lessons Learned
Tell the owner which values in a live test are invented.
