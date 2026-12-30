# Install and update fixes - Implementation Execution
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2

## Goal
Make the documented install, update, undo and remove steps commit all of CwF's files and none of the user's private ones, and end without an unexplained failure, as `d-implementation-plan.md` sets out.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Tests first
- **Actual**: `t/install-guide-commands.t` is new; `t/cwf-manage-fix-security.t` and `t/cwf-manage-update-end-to-end.t` are edited. Against the old text all three failed: the new test found no block with the `.githooks` line, and four edited assertions failed by name.
- **Deviations**: none

### Step 2: `cwf-manage`
- **Actual**: `restore_block` holds the save advice, the restore lines and the pointer to the link lines, and both refusals print it. `fix-security` ends `recorded files: OK`. The sha256 is refreshed.
- **Deviations**: none

### Step 3: `INSTALL.md`
- **Actual**: every item of the plan's list is in.
- **Deviations**: step 5's text on another checkout says to delete *all* of CwF's untracked links there, not only those git names. The trial showed why: git names only the links that clash, so the link of a skill the release dropped stayed behind and pointed at nothing.

### Step 4: `/cwf-init` and `README.md`
- **Actual**: as planned.
- **Deviations**: none

### Step 5: Validation
- **Suite and validate**: the full suite passes; `cwf-manage validate` reports OK.
- **Trials**: whole installs and updates in throwaway projects, each running the guide's and the skill's own lines; `g-testing-exec.md` records them.
- **Second clone with untracked links (D12)**: the pull is refused and changes nothing; after the named links are deleted it succeeds.
- **Open task (D10)**: a project from v2.0.328 with task 2's requirements round open was updated on that branch. Nothing was left in `git status`, `validate` reported OK, and the round opened again on the same 5 files, with 97 release files set aside.
- **Assertions that already held**: each was run against a copy broken on purpose, and only the assertion meant to catch it failed. The live ending printed on a dry run: "does NOT falsely claim the files are OK". The advice printed twice in the sha256 refusal: "says to save .githooks parts, once". The `.githooks` exclusion dropped: "it alone is not staged" and "the last line names it", in both the skill and the guide.
- **zsh**: not installed, so the link block was only read for it.
- **Old wording**: the search finds no other place that quotes `fix-security`'s old ending, `Git 1.7`, "links are untracked" or the old `git add` lines. The remaining `validate: OK` lines are `validate`'s own.

### Review
- **Round 1**: nine findings, seven applied. One was important: a moved hook left untracked made every later code review refuse to open, and the refusal suggested committing it. The guide and `/cwf-init` now offer two choices, commit it once read or name it in `.git/info/exclude`, and a test checks both against the review's own rule. The others: the order of Method 1's removal lines, which failed in zsh, and four gaps in the new test.
- **Round 2**: no findings from any of the six.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, but for those that `g-testing-exec.md` records
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 354
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The guide, `/cwf-init`, the README and `cwf-manage`'s messages are changed, and a new test runs the guide's own lines. See Step Results.

## Lessons Learned
Read which assertion failed, not only that one did.
