# Install and update fixes - Testing Execution
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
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
All of it ran on the text as it stood after f-'s fixes. "Guide test" is `t/install-guide-commands.t`. The trials are whole installs and updates in throwaway projects, each in an isolated box with no network, and run the lines read out of the guide and the skill:
- **Install**: by the script with both methods, by hand with both methods, and once with the tool-check accepted
- **Update**: from `v2.0.328` with its links in git and not, from `v1.1.307`, and from the text under test, each to a scratch release with one agent more and one skill less

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Init commits an install | As e- | As expected, five of five | PASS | Only `.cwf/version` failed to stage, after the two manual methods, which do not write it. A clone of each passes `fix-security` and `validate` |
| TC-2 | A moved hook stays out | As e- | As expected | PASS | Guide test and every trial. Once `.git/info/exclude` names it, a review no longer refuses it |
| TC-3 | The user's own files stay out | As e- | As expected | PASS | Guide test and every trial |
| TC-4 | An update is one commit | As e- | As expected, four of four | PASS | From `v1.1.307`, `validate` fails on the missing key alone and passes once it is set |
| TC-5 | Links after the uncommitted undo | As e- | As expected, four of four | PASS | The hook is back with its mode, and `git status` is as before |
| TC-6 | Links after the committed undo | As e- | As expected, four of four | PASS | From the releases whose links git did not hold, the revert removed the link directories, and the block made them again |
| TC-7 | Both refusals give the same advice | As e- | As expected | PASS | `t/cwf-manage-update-end-to-end.t` |
| TC-8 | Method 1's removal | As e- | As expected | PASS | Guide test, links in git and not |
| TC-9 | The missing version key | As e- | As expected, five of five | PASS | With no block the command sets it; with an empty block `validate` says what to add |
| TC-10 | The first confirmation | As e- | As expected | PASS | One trial. The range holds only the commit of the task plan |
| TC-11 | The git version | As e- | None newer than 2.31 that every install needs | PASS | Survey below |
| TC-12 | `fix-security`'s ending | As e- | As expected | PASS | `t/cwf-manage-fix-security.t` |
| TC-13 | An update with a task open | As e- | As expected | PASS | The round opened again on the same 5 files, with 97 release files set aside. The migration's report lists that branch's two tasks |
| TC-14 | Another clone with untracked links | As e- | As expected, two of two | PASS | Deleting only the links git names left the dropped skill's link dangling, so the guide says to delete all of them |

### Survey of git options (TC-11)
The scripts and the installer were searched for options that came after git 1.7. Releases come from git's release notes; "≤ 2.31" marks one the notes do not name but the manual of git 2.31 documents.

| Option | Release |
|--------|---------|
| `rev-parse --path-format` | 2.31 |
| `--diff-merges=<how>` | 2.31 |
| `config --show-scope` | ≤ 2.31 |
| `rev-parse --show-object-format`, `--absolute-git-dir` | ≤ 2.31 |
| `%(trailers:key=…,valueonly)` | ≤ 2.31 |
| `branch --show-current` | 2.22 |
| `config --type` | 2.18 |
| `rev-parse --is-shallow-repository` | 2.15 |
| `core.hooksPath` | 2.9 |
| `:(glob)`, `cat-file --batch-check` | 1.8 |
| `--no-lazy-fetch` | later than 2.31 |

`--no-lazy-fetch` is passed only in a partial clone. An older git rejects it, and then an upgrade's files are reviewed in full, so it does not raise the minimum. No trial ran on git 2.31 itself.

### Non-Functional Tests
- **Security**: PASS, by TC-2 and TC-7.
- **Usability**: the new guide lines hold no pattern that the shell expands, checked by reading; zsh was not available.
- **Reliability**: PASS; the four restore lines still equal those that `cwf-manage` prints (`t/cwf-manage-update-steps.t`).

### Size against plan
- **Expected size**: about 250 lines added, 40 removed (d-)
- **Measured size**: 383 added, 37 removed, by `git diff --numstat`; `cwf-exec-size` makes no comparison, because d- gives no single number
- **Outcome**: over
- **Reason**: the tests took 254 lines, not 110. The guide, the skill and `cwf-manage` took 128 where 135 were planned

## Test Failures

None in the final run. The trials before f-'s review missed one fault that the review found: none of them opened a code review with the moved hook left out. The guide test now covers it.

## Coverage Report

The whole suite passes: 207 files, 4,478 tests. `cwf-manage validate` is OK. Each acceptance criterion of b- has at least one case, and each changed command line ran at least once.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 354
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Test Results.

## Lessons Learned
Read a passing trial's output: the dangling link was in a trial that reported success.
