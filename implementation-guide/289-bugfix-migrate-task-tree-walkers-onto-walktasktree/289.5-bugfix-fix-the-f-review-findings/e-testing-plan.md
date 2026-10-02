# fix the f- review findings - Testing Plan
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.1
- **Review Anchor**: a1199de38e5041f2b2ad920d105e5770c8554c2d

## Goal
Define test strategy and validation approach for fix the f- review findings.

## Test Strategy
### Test Levels
- **Unit**: library functions called directly. These are `WorkflowFiles::list`,
  `PhaseSetHistory::violations`, `PerlConventions::validate` (on a fixture root),
  `Consistency::validate` and `$TASK_NUM_RE`.
- **Integration**: the two scripts run as subprocesses on fixture repositories, with
  their exit status and stderr checked. These are `delete` and `record-phase-sets`.
- **Acceptance**: AC1–AC9 in b- (as amended in c-). Each maps to the cases below.

### Test Coverage Targets
- Every new or changed branch has a case: each anchored handler, each new error path,
  and each `hook_unreadable` source.
- Each case that is not a *regression* case is seen red before its fix (d- Step 1).
- Regression: the full `prove -r t/` stays green.

## Test Cases
### Functional Test Cases
- **TC-1a (AC1a)** `t/task-workflow-delete-containment.t`
  - **Given**: a fixture repository under a directory whose name contains a space,
    with its task root set to mode 0000.
  - **When**: `delete` runs.
  - **Then**: one stderr line holds "cannot read" and "refusing to delete" and no
    ` at … line N`. The exit is 1 and nothing is changed.
- **TC-1b (AC1b, regression)**: an unreadable directory inside the target is named by
  Call 1, not by Check 5. Already covered by the existing "000 subdirectory" case, which
  stays green.
- **TC-1c (AC1c, regression)**: `CWF_TEST_BROKEN_AT=main::resolve_arg` makes `delete`
  exit 65 and change nothing. So does `main::find_children`, if Check 5 reaches it.
- **TC-1d (AC1d)**: the same shim with `CWF_TEST_DIE_MSG="x: <prefix>: y"` on each
  handler's function.
  - **Then**: the error is passed on, so the exit is not delete's refusal and the
    message is not the "refusing to delete" form. Nothing is changed.
- **TC-2 (AC2)** `t/phase-set-history.t`
  - **Given**: a result with two repo-wide `tree-unreadable` entries whose `dir` values
    both fail the clamp, and whose task numbers differ. There is also one task entry
    with a withheld path.
  - **When**: `violations` is called.
  - **Then**:
    - the two repo-wide rows have different `file` values, each holding its numbers in
      `[…]`;
    - the task row's fix text holds no backticked `approve-phase-set` command;
    - a clamped task's fix text still holds it (*regression*).
- **TC-3 (AC3)** `t/workflowfiles.t`
  - **Given**: a task directory holding `a-task-plan.md`, set to mode 0400.
  - **When**: `list` is called.
  - **Then**: it croaks, the error starts with `$UNREADABLE_PREFIX`, and the directory is
    rendered through `diag_path`. With mode 0700 and the file removed, it returns `[]`
    (*regression*).
- **TC-3r (AC3, regression)**: the status view still reports a non-empty unsearchable
  task directory as unreadable. Already covered by the existing walker cases.
- **TC-4 (AC4)**: by reading. The `enumerate_tasks` `Returns:` line matches the order
  asserted by `t/taskpath.t`'s existing enumeration tests.
- **TC-5 (AC5)** `t/record-phase-sets.t`
  - a mode-0000 root and a mode-0300 root each exit 1 with "cannot read the task root",
    and nothing is written;
  - the existing unreadable-ancestor case now expects 1 (was 3);
  - an unreadable subtask still exits 3 (*regression*, against the new trap);
  - the POD `EXIT STATUS` section names both meanings (a text match on the script).
- **TC-6 (AC6)** `t/validate-perl-conventions.t`. Each of the following is one
  `hook_unreadable` or `hook_trap` row:
  - a hook whose only trap line is inside closed POD;
  - one inside POD running to end of file;
  - one after `__END__`;
  - a full-line comment holding the trap line (*regression*);
  - a mode-0000 hook file;
  - a mode-0300 subdirectory under a hook root;
  - a hook root behind a mode-0000 parent.

  Also:
  - no warning escapes the hook walk;
  - a `_check_file` rule still flags a forbidden pattern placed after a heredoc line
    reading `__END__` (*regression*, showing the source rules are unchanged);
  - this repository has no `hook_trap` and no `hook_unreadable` row.
- **TC-7 (AC7)** `t/taskpath.t`: `(re::regexp_pattern($TASK_NUM_RE))[1]` contains `aa`.
  `validate("\x{661}")` and `parse_dirname("\x{661}-feature-x")` are rejected
  (*regression*).
- **TC-8 (AC8)** `t/validate-consistency.t`, extending TC-9: the `**Task**` violation for
  `3-feature-c\e` has a fix text that contains its label and not `(withheld)`.

### Non-Functional Test Cases
- **Security**:
  - TC-1d (an error carrying the prefix text cannot relabel itself);
  - TC-6's `diag_path` rendering (a hook path holding ESC renders as `?`);
  - TC-2 (no placeholder inside a command).
- **Reliability**: every unreadable case above ends non-zero or as a violation. None
  reads as absent, empty or passing.
- **Performance (NFR1)**: by reading at f-. No new traversal.

## Test Environment
### Setup Requirements
- Temporary fixture repositories (`tempdir(CLEANUP => 1)`), git where the existing file
  already needs it.
- Permission cases skip as root (`$> == 0`). Their modes are restored by a guard that
  runs even when an assertion dies, before cleanup.
- `t/lib/CWFTestShim/BrokenTreeAt.pm`, loaded with `PERL5OPT=-MCWFTestShim::BrokenTreeAt`
  as the containment test already does.

### Automation
- `prove -r t/` (bare; `PERL5OPT=-CDSLA` comes from the settings environment).
- `cwf-manage validate` after the hash refresh.

## Validation Criteria
- [ ] TC-1a, 1d, 2, 3, 5, 6, 7 and 8 were red before their fix, and are green after.
- [ ] The regression cases are green before and after.
- [ ] `prove -r t/` passes in full.
- [ ] `cwf-manage validate` is OK.

## Decomposition Check
No signal triggers.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every fail-first case red before its fix and green after; results in g-.

## Lessons Learned
See j-retrospective.md § Key Learnings.
