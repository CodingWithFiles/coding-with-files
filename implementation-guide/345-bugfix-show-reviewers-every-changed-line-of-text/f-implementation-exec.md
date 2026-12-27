# Show reviewers every changed line of text - Implementation Execution
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

The six steps of `d-implementation-plan.md`, in order. Each step's tests were written first and seen to fail.

## Step Results

### Step 1: The shared functions
- **Planned**: `isolated_git_opts` and `mark_text_paths` in `CWF::Common`.
- **Actual**: Both added and exported, with three cases in `t/common.t`.
- **Deviations**: The temporary git directory is made under the repository's checked scratch directory, not where `$TMPDIR`
  points. The existing cases TC-TMPDIR-2 and TC-TMPDIR-3 failed with the planned form: CwF's helpers must work the
  same with `$TMPDIR` unset. The directory is still removed at exit.

### Step 2: The body and the counts
- **Planned**: One set of options for the body and each count, and the project's `diff` files marked as text first.
- **Actual**: As planned. `numstat_rows` holds the shared arguments; `mark_text_files` is called before each of the
  three counts.
- **Deviations**: None.

### Step 3: The `not-shown` record
- **Planned**: A note and a legend entry when the body has files that are not text.
- **Actual**: As planned. The final block now takes the same list of notes as the size check, so the two cannot differ.
- **Deviations**: None.

### Step 4: Refuse a hidden committed change
- **Planned**: The round trip per file, for a round not under a seal.
- **Actual**: `refuse_hidden_changes` and `converted`, and `refuse_clean_filters` can look for `smudge`.
- **Deviations**: None.

### Step 5: The plan reviewers' history
- **Planned**: The three captures use the options; header and comments corrected.
- **Actual**: As planned, with the second exemption in `PerlConventions.pm`.
- **Deviations**: The comment there also said that no call outside the check lists paths. Two do, and pass `-z`; it now
  says so.

### Step 6: Documents and hashes
- **Planned**: `security-review.md`, the helper's header, and the hashes.
- **Actual**: Done; `cwf-manage validate` reports OK.
- **Deviations**: The `--measure` text says it leaves nothing in scratch, not that it writes nothing there, because of the
  deviation in Step 1. The backlog entries are retired in j-, as planned.

### Fix round 1
- **Reviewed**: Twelve findings, two of them security, all applied. The answers are in the round's reports.
- **Security**: A rule could exempt the configuration file from the hidden-change check, and a replacement object could
  empty the list of files that the privacy step scans. Both were reproduced as failing tests, then fixed.
- **Also fixed**: In a linked worktree, the plan reviewers' history ended at the main tree's HEAD.
- **Tested later**: That the over-cap credit is declined when it cannot be measured (part of TC-16). Four fixtures here
  failed because each lacked a phase file; g- found that and added the case. The round's answer to best-practice-3
  says only a complete recorded round reaches that code, which is wrong.

### Round 2
- **Reviewed**: Eight findings, all minor, all accepted; security and privacy found nothing. The phase closes on them,
  the fixes follow the closing commit, and the g- round reviews them.
- **Known limit**: In a linked worktree, `plan-round-resolve` still reads the plan and tests cited files in the main
  tree. This predates the task and is added to the backlog entry "Task-tree root differs across helpers in a linked
  worktree".

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Text diffs and line counts are made with none of the repository's settings, and a clean, smudge or other conversion
that hides a committed change stops the round. The full suite passes (206 files, 4389 tests).

## Lessons Learned
A fix for linked worktrees broke runs from a subdirectory. A path must be resolved from the top of the worktree, not from the current directory.
