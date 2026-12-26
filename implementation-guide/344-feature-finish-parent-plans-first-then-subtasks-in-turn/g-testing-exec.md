# Finish parent plans first, then subtasks in turn - Testing Execution
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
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

### Functional Tests
All in `t/planned-subtasks.t` unless another place is named.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | absent, `none`, a list | PASS | |
| TC-2 | each damaged form | PASS | 20 forms, a symlink and a directory; none quoted |
| TC-3 | near misses that are no damage | PASS | |
| TC-4 to TC-8 | the gate's list, its order, a parent that is a subtask | PASS | |
| TC-9 | the phase commit and the squash refuse | PASS | |
| TC-10 | the present refusal, word for word | PASS | |
| TC-11 | every task directory here, before and after | PASS | 375 directories, a scratch script, no difference |
| TC-12 | each row of D4's table | PASS | |
| TC-13 | today's `Next phase:` line, after `e-` and after `f-` | PASS | after `f-` added in this phase |
| TC-14, TC-15 | after a subtask's last phase and its squash | PASS | |
| TC-16 | the nine skills' shared line | PASS | `t/workflow-manager-control.t`, TC-4.8 |
| TC-17 to TC-20 | in order, each cause, Skipped and Cancelled, a parent in `f-` | PASS | Cancelled, and the parent let go again, added in this phase |
| TC-21 to TC-23 | bad reasons, reasons written as they are, a template that cannot hold one | PASS | the missing template added in this phase |
| TC-24 | the stack refuses first | PASS | with an empty stack, not a sibling's branch; both take the same path to exit 4 |
| TC-25 | a top-level task is never asked | PASS | |
| TC-26 | a change of the list, before the first subtask and between two | PASS | the first added in this phase |
| TC-27 | the listed search | PASS | command and result in f-, Step 5; repeated here with the same result |
| TC-28 | a new task's list is not filled in | PASS | the five types |

Full suite: `prove -rQ -j16 t/`, 206 files, 4367 tests, pass.

### Non-Functional Tests
- **Security**: PASS. The marker text in a list, in a directory name and in an error is never printed.
- **Reliability**: PASS. A gate that dies inside `control`, unreadable branches and an undetermined phase set
  each give fixed words and name no phase.
- **Usability**: PASS. Each refusal was read once: each says what to do, where the list is and where the rule is.

### Size against plan
- **Expected size**: 330 (d-)
- **Measured size**: 574 production edit-lines (f-, 3466361..071780a)
- **Outcome**: over
- **Reason**: estimate: the wording of each cause, the module's documentation and the guide's section were left out of the estimate

## Test Failures
None left. During `f-` the tests found that `control` did not take a subtask's squash as closing it (fixed in `CWF::Seal`).

## Coverage Report
Not measured by a tool. Each acceptance criterion of `b-` has at least one case above.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 28 cases pass.

## Lessons Learned
Going through the plan case by case against the test file found the missing variants in a few minutes.
