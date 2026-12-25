# Stop v2.2 migration running target repo programs - Implementation Execution
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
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

### Step 1: Failing tests
- **Actual**: eleven subtests added to `t/migrate-v21-to-v22.t`; no existing line changed.
- **Deviation**: the code was written before the tests. Both were then run against a copy of the tree as it was
  before this task, which gives the same evidence (Step 6).
- **Added**: a route the plan did not list, a missing commit object. The old script fetched it.

### Step 2: The private git directory
- **Actual**: as planned (`own_git_dir`, `%own`, the `$git` closure and `changed_paths`).

### Step 3: Unreadable objects
- **Actual**: as planned (`unreadable`, `at_head`, `head_modes`, `head_paths`). `record_state` lost its own
  `ls-tree` and `%CAUSE` its `git-failed` entry.

### Step 4: The dirty check
- **Actual**: as planned. Whether a file opens is decided by reading it with `CWF::IO::read_bytes`, so
  each file is read twice on a `--write`. The closing remark about conversions is the last entry of the list
  `changed_paths` returns, so it has no new result.

### Step 5: Text
- **Actual**: as planned. The migration's help has two new sections, "What is refused" and "A repository
  you do not trust".

### Step 6: Validation
- **Old script**: every marker but the hooks' fired in at least one of the three kinds of run; the bundle's object
  was fetched; a relative monitor path and `GIT_COMMON_DIR` each started the target's program.
- **New script**: nothing started.
- The recorded sums and modes are refreshed; `cwf-manage validate` is OK.

## Notes
- The private config does not carry a target's `core.ignoreCase`, `core.precomposeUnicode` or `core.symlinks`.
  On a file system that needs one of them, a name or link can read as changed and the tree is then refused. Not tried on macOS.

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (measured in g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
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
Run a new test file on the old code as well: it found a marker that would have hung as a transport.
