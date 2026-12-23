# Review changeset can miss a hidden submodule - Implementation Execution
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Failing tests first
- **Actual**: `t/hidden-submodule.t` ran on the unfixed code: 169 checks failed. The defect shows
  through CwF's own helpers, in all three places a setting can live:
  - An added, removed or moved submodule was missing from the changeset, and the closure gate, the
    commit hook's check and the squash check all passed it.
  - A waiver commit that itself moved a submodule passed as a seal that changes no file.
  - A closed phase read as closed over an unreviewed move.
  - `cwf-seal work` said "nothing to commit" over a staged move.
  - An edited submodule was passed too, with `all` and with `dirty`.
- Passing already, kept as guards: every answer with no setting (AC3's baseline), what must not
  stop (TC-9), and the changelog's command (TC-13).
- An untracked-only submodule with `ignore = none` was refused; it no longer is, as b- settled.

### Step 2: The rule
- **Actual**: as planned, in `capture_git`, `status_records`, `dirty_records`, `cwf-seal` and the
  changeset helper's dirty note.

### Step 3: The check and the advice
- **Actual**: as planned. Both callers stop when the check fails, judged by the `eval`'s success.

### Step 4: Documentation, hashes, checks
- **Actual**: the five files matched their recorded hashes before the edit, and their last commit
  was the previous task's squash. Hashes refreshed; modes as recorded.
- Full suite: 198 files, 3,999 tests, all passing, no expectation changed.
- `cwf-manage validate --verbose-baseline` prints the same as before.
- **AC6**: the fix was taken out one part at a time, in a scratch copy with fresh hashes:
  `capture_git`, `status_records`, `dirty_records`, the new check's value, the staged check, the
  dirty note, the v2.1 stop, the `cwf-seal` stop, its `--add` paths, their `:(literal)`, the
  new-side test and the stop on a failed check. Each made at least one more test fail than the
  unchanged copy.

### Step 5: Fix round
- The security reviewer found a tracked file replaced by a submodule, which git also leaves out
  when staging, and which the check let through. The robustness reviewer found that `--add=./x`
  and an absolute path escaped the check. Both were confirmed, tested failing first, and fixed.
- The check, its failure and the message became one function, `CWF::Seal::submodule_refusal`.
- c-'s D4 and e-'s TC-7 and TC-10 now say this.

## Deviations
- A v2.1 task's exec rounds are already refused ("seals review v2.2 tasks only"), so the v2.1 stop
  matters for its plan rounds only. The tests drive it through one.
- The commit hook's check is run as its helper, `cwf-commit-closure-check`, not through a real
  `git commit`; `t/commit-closure.t` covers the hook itself.
- Size: 79 edit-lines in the five code files (68 added, 11 deleted) against 80 expected. Net 57
  against the goal of 40. The check with its message and the comments are the difference.

## Blockers Encountered
None. Two failures on the way were the tests' own: parallel children shared one message file, and
a suite started as a shell background job ignores SIGINT, which one existing test sends.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (the changelog entry is j-'s)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Step Results.

## Lessons Learned
A rename in the code has to be searched for in the phase files too: one was missed in four places.
