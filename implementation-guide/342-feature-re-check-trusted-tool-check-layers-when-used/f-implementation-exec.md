# Re-check trusted tool-check layers when used - Implementation Execution
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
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

### Step 1: `CWF::IO`
- **Actual**: `is_exposed`, the `refuse_exposed` read option and `call_in_child`, as planned. TC-1 to
  TC-3 are in `t/io.t`.
- **Deviations**: none.

### Step 2: `CWF::ToolCheck` and `CWF::ToolCheck::Layer`
- **Actual**: as planned. The size limit is 65,536 bytes.
- **Deviations**: none.

### Step 3: the plugins
- **Actual**: as planned.
- **Deviations**: none.

### Step 4: the hook
- **Actual**: as planned. `--check` ran on this repository's live hook after the source changes.
- **Deviations**: none.

### Step 5: the seeder and the install
- **Actual**: as planned.
- **Deviations**: none.

### Step 6: the document
- **Actual**: the new section and all listed passages. `sandboxing.md`, `glossary.md` and the
  `cwf-config` skill hold none of the statements AC7 lists, so they are unchanged.
- **Deviations**: none.

### Step 7: close
- **Actual**: the search found one comment in `CWF::Validate::Hooks` that named the removed
  `read_layer_file`, and test comments that spoke of the alarm; all corrected. Hashes recorded.
- **Deviations**: none.

### Tests
- The source of Steps 1 to 5 was written before the tests of Steps 2 to 5, not after them as the
  plan says. To make up for it, the new hook and seeder tests were also run on a copy of the old
  code. There the cases for exposed and unusable layers, the 5 MB layer, the slow patterns and the
  three seeder groups failed. That run was stopped by its time limit before TC-16 and TC-17
  finished, so those two were not seen to fail.
- Whole suite after the fixes of the first review round: 205 files, 4342 tests, PASS.
- `t/lib/CWFTest/NoChild.pm` makes `fork` or `pipe` fail for `call_in_child` alone (TC-12).

### Review rounds
- **First**: 13 findings, two important. The denial for an exposed layer gave repair steps without
  saying that they are the user's, so the main agent could have trusted the file again by itself;
  and the test of a child that leaves its process group never left it. Both fixed; the test was
  then seen to fail with the kill removed. One minor finding declined.
- **Second**: 6 minor findings on two points of wording: why `--check` hides the advice on
  `activation`, and who repairs a damaged layer. The fixes follow this phase's commit and are
  reviewed in g-.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (nothing deferred)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven steps are done. `cwf-manage validate` reports OK.

## Lessons Learned
Tests written after the code have to be seen to fail on the old code, which costs more than writing them first.
