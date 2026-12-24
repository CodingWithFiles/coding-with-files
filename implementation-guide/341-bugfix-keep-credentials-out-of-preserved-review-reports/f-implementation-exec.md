# Keep credentials out of preserved review reports - Implementation Execution
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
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

### Step 1: Tests first
- **Actual**: against a stub that returns its input, the token cases failed and the near misses
  passed. The layout and `fix_report` cases failed because `fix_report` did not exist yet.
- **Deviations**:
  - The end-to-end cases are in `t/v22-rounds.t`, not in the hook's test file: its fixture has
    a v2.2 task, so its rounds seal. They run the real hook and then the preserve step.
  - The samples have a module of their own, `t/lib/CWFTest/CredentialSamples.pm`, since three
    test files use them.

### Step 2: `CWF::Credentials`
- **Actual**: 135 lines, comments included. The prototype's rules, rewritten.
- **Deviations**:
  - Instead of only the capital-or-digit test, seven rules were removed one at a time in a
    scratch copy. Two removals were noticed by no test (an END line closes a key; a cut key
    stops at the verdict block), so two cases were added. Each removal now fails a test.
  - The placeholder pattern has a length limit, so that many opened brackets cost no rescans;
    a third timing covers it.

### Step 3: `CWF::Privacy::fix_report`
- **Actual**: as planned. `fix_clear` is unchanged, and a case shows that it leaves a
  credential alone, as the history rewrite needs.

### Step 4: The two writers
- **Actual**: as planned; the unused closure is gone.

### Step 5: Documents
- **Actual**: as planned.

### Step 6: Validation
- **Actual**: `cwf-manage validate` is clean, and the recorded modes are kept. Each changed
  file's version at the baseline matched its recorded hash before the refresh.
- All 4501 baseline reports read with the shipped module, none changed.
- Full suite: 204 files, 4328 tests, all passed. The two cases added after it, and a corrected
  timing case, passed on their own; g- runs the whole suite again.

### Reviews
- Round 1: ten findings, three of them important, all applied. Two reviewers found that the
  glossary promised a check of the Author Response that normally does not run. The security
  reviewer found that Slack's session cookie was only partly matched; it now has its own row.
- Round 2, on the fixes: three minor findings, applied after this phase's commit and reviewed
  in g-.
- The full suite passed again after round 1's fixes: 204 files, 4328 tests.
- 302 changed production lines at round 1, against 270 expected.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, but for retiring the backlog entry (j-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
A review report has its credentials replaced before it is kept, by the hook and by the preserve
step, with a scanner or without. The preserve step warns for each kind removed.

## Lessons Learned
A document that says "is checked" must say when: ours promised a check that normally does not run.
