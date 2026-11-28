# pre-release clean-up and version bump - Testing Plan
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Review Anchor**: 10d5d26f170132dd9f808949a48ddded56e0c895

## Goal
Define test strategy and validation approach for pre-release clean-up and version bump.

## Test Strategy
### Test Levels
- **Acceptance**: one check per b- acceptance criterion (AC1–AC6), run at g- against the
  task branch. Each is a command whose output is recorded in g-.
- **Regression**: the existing suite, `prove -rQ t/`, unchanged. No unit or integration
  test is added: the change has no behaviour (b- NFR5), and no test asserts the edited
  strings (confirmed at d-).

### Test Coverage Targets
- Every b- AC has a test case below; every FR2 statement is checked by content.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1)**: CHANGELOG headings
  - **Given**: the f- retitles are done
  - **When**: `grep -n "^## Task 31[013]:" CHANGELOG.md`, and `git diff 967db700 --
    CHANGELOG.md`
  - **Then**: the three headings equal b- FR1's strings; the diff touches only those three
    heading lines. 314's heading is checked at j-, once its title is set.
- **TC-2 (AC2)**: no unversioned removal promise
  - **Given**: the f- edits are done
  - **When**: `git grep -n -i "next minor" -- . ':!implementation-guide' ':!BACKLOG.md'
    ':!CHANGELOG.md' ':!t'`, and the same at `967db700`
  - **Then**: every line returned now is also returned at `967db700` with the same file
    and text, and is on FR2's exempt list; none of the twelve FR2 statements remains.
    The six full-form statements contain `v2.1` and `v2.0.314`; the six short-form ones
    contain `v2.1` (checked by `git grep -n "v2\.1"` on each file).
- **TC-3 (AC3)**: `grep -n '"last_released"' README.md` shows `v2.0.313` and the
  neighbouring `major_minor` shows `v2.0`.
- **TC-4 (AC4)**: `backlog-manager list` still lists "Remove the Task 306 old-name
  aliases at the next minor release" by that title; its body (Read at the entry) names
  `v2.1` and `v2.0.314`; the new FR4b entry is listed and names
  `resolve_task_title_from_dir`.
- **TC-5 (AC6)**: with a copy of `CHANGELOG.md` saved to the scratch leaf, re-run the
  313 retitle call with the same title file; `cmp` shows the file unchanged.

### Non-Functional Test Cases
- **Security (NFR4, AC5)**: `git diff 967db700 -- .cwf/security/script-hashes.json`
  changes exactly nine `sha256` values, for the nine files NFR4 names, and nothing else;
  `cwf-manage validate` reports OK. The f- record holds the pre-edit validate and the
  nine per-file `git log` results.
- **Reliability (NFR5)**: `prove -rQ t/` passes (run in the background).
- **Usability (NFR2)**: the `cwf-manage` message is one sentence containing "(reported,
  not a violation)"; each edited help line is still one line (`git diff` shows a
  one-for-one line replacement in the six help sites).
- **Version (AC5, FR5)**: at j-, after `cwf-version-bump`, `last_released` is
  `v2.0.314`, and `git grep -n "v2\.0\.314"` over the twelve FR2 files finds only the six
  full-form sites.

## Test Environment
### Setup Requirements
- The task branch; baseline `967db700` for comparison. Scratch files under
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-314`.

### Automation
- None added. `prove` and `cwf-manage validate` are the existing gates.

## Validation Criteria
- [ ] TC-1 to TC-5 pass
- [ ] Security, reliability and usability checks pass
- [ ] Version check passes at j-

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
