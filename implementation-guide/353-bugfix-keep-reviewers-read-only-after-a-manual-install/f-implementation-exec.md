# Keep reviewers read-only after a manual install - Implementation Execution
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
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
- **Actual**: The cases of e- are written, and today's cases for the old behaviour changed to the new outcome. The new test files, run on the code before this task, fail in TC-1, TC-2, TC-3, TC-4, TC-5, TC-7, TC-19 and TC-21
- **Deviations**: The cases were written after the code, so "fail first" was shown on a copy of the old code, not in order

### Step 2: `AgentScope.pm`
- **Actual**: As planned. `load` returns `rules`, `dropped` and `unusable`, and one refusal covers every list with no permit in force

### Step 3: The hook
- **Actual**: As planned. With an unusable trusted layer `--check` gives only the repair, not "NOTHING ENABLED" as well

### Step 4: `tool-check-seed`
- **Actual**: As planned

### Step 5: The controls on the merge
- **Actual**: As planned. The project's own `.claude/settings.json` has the four grants

### Step 6: The installer
- **Actual**: As planned

### Step 7: Words
- **Actual**: As planned. The search also found five test files whose comments gave the old reason for isolating `HOME`, and one test that held a sentence of the old guide; all changed. The note is on the open backlog entry about the drift report
- **Deviations**: The section in `INSTALL.md` is "5. CwF's reviewers", after "4. Git hooks", because three links point at the number 4

### Step 8: Validation
- **Actual**: `cwf-manage validate` is OK. The whole suite passes (206 files, 4,465 tests). TC-23: with both manual methods and an empty home directory, and in a clone of each project, the registered hook refused `touch x` from a CwF reviewer and let `wc -l README.md` through, with no file in the home directory. Before this task it let both through each time

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Step Results.

## Lessons Learned
Two commands that read one file should ask one function what its state means.
