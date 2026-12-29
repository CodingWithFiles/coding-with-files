# Keep deny rules and sandbox settings on update - Implementation Execution
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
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
- **Actual**: `t/cwf-claude-settings-merge.t` has twelve new cases, `Task 352 TC-1` to `TC-12`, for e-'s cases of the same numbers. TC-6 of the old file now commits after each merge. Against the script as it was, eleven of the twelve failed. TC-5 passed: the old code removed everything, so it also removed what TC-5 expects to go.
- **Deviations**: none.

### Steps 2 to 4: The merge script
- **Actual**: `last_sandbox_record` reads the last commit that changed `.claude/settings.json`; `reconcile_sandbox` removes only what that record shows and returns the lines to print; `reconcile_trust_denies` adds and retires its own entries only. `is_cwf_owned_deny` and `%TRUST_FILE_DENY` are gone.
- **Deviations**: a value from the settings file is decoded for printing with `CWF::IO::decode_text`, not `utf8::downgrade`. `cwf-manage validate` refused the second: text is decoded in `CWF::IO` alone. A value that does not decode is shown as it is.

### Step 5: Documents
- **Actual**: `.cwf/docs/sandboxing.md` has a new section, "What is yours and what is CwF's", and no longer says that the merge owns the whole region. `INSTALL.md` says when to commit `cwf-project.json` with the settings file, and that a user's own entries are kept. A search of the skills, templates and other documents found no other statement of the old rule.
- **Deviations**: none.

### Step 6: Hashes and the suite
- **Actual**: the `sha256` values of the script and of `sandboxing.md` are refreshed in the same commit. `cwf-manage validate`: OK. `prove -rQ -j16 t/`: 206 files, 4451 tests, all pass.
- **Deviations**: none.

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] Success criteria from a-task-plan.md met, but for those g- checks by hand (TC-14, TC-15)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed, but for the deviation above
- [x] No planned work deferred without user approval

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Step Results.

## Lessons Learned
Pass a check's answer through a scalar before it goes in a list of arguments.
