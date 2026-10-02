# fix the f- review findings - Implementation Plan
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.1
- **Review Anchor**: 4bfcbecb61081093b47edd62d19af786644b8410
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement fix the f- review findings following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — D1: both handlers anchored,
  with `rethrow_if_broken` first; the resolve handler's message is built with
  `unreadable_detail`.
- `.cwf/lib/CWF/PhaseSetHistory.pm` — D2: `report_label` at both label sites. The fix
  text offers the `approve-phase-set` command only for a clamped path.
- `.cwf/lib/CWF/TaskLayout.pm` — D2: the `report_label` comment no longer counts its
  callers.
- `.cwf/lib/CWF/WorkflowFiles.pm` — D3: `list` croaks on a non-ENOENT `lstat` failure;
  `use CWF::TaskPath ();` with the load cycle noted; the contract comment is updated.
- `.cwf/lib/CWF/TaskPath.pm` — D4: the `enumerate_tasks` `Returns:` doc. D7:
  `$TASK_NUM_RE` gets `/aa`.
- `.cwf/scripts/migrations/record-phase-sets` — D5:
  - One local sub, `root_unreadable($err)`, holds D1's three lines, prints
    "cannot read the task root (…)" and exits `EX_USAGE`.
  - **Both** traps call it, so both are anchored: the existing resolve trap (lines
    79–85), and a new trap that collects `enumerate_tasks`' list *before* the loop
    (`my @tasks; eval { @tasks = enumerate_tasks(...); 1 } or do { ... }`, then
    `for my $task (@tasks)`).
  - The trap covers only the enumeration. A per-task error inside the loop is never
    relabelled "cannot read the task root".
  - The constants' comment and the POD `EXIT STATUS` are updated.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — D6:
  - `_hook_code`, with `_check_hook_trap` matching on its output.
  - **Roots.** Each `@HOOK_ROOTS` entry is `stat`-ed. ENOENT skips it; any other errno
    is `hook_unreadable`. A root that exists but is not a directory is skipped, as
    today's `-d` does.
  - **The `wanted` callback.** For a directory, a mode that is not both readable and
    searchable is `hook_unreadable`. This check sits *before* the existing
    `return unless -f … && !-l …` guard. For a file, a failed `_slurp` is
    `hook_unreadable`.
  - **Warnings.** A `local $SIG{__WARN__}` around the hook `find` turns each File::Find
    "Can't opendir(<path>)" warning into a `hook_unreadable` row for that path, unless
    the mode check already reported it. Every other warning is passed on. So an opendir
    failure that the mode check misses (a race, EMFILE) still yields a row.
  - **Paths.** Every `hook_unreadable` path is repo-relative and passed through
    `CWF::TaskPath::diag_path`.
- `.cwf/lib/CWF/Validate/Consistency.pm` — D8: the fix text drops `$dir_name`.

### Supporting Changes
- `.cwf/security/script-hashes.json` — sha256 for all eight files above (all are
  tracked; the two scripts keep their recorded permissions).
- `t/lib/CWFTestShim/BrokenTreeAt.pm` — optional `CWF_TEST_DIE_MSG`.
- Tests:
  - `t/task-workflow-delete-containment.t` (AC1)
  - `t/phase-set-history.t` (AC2)
  - `t/workflowfiles.t` (AC3)
  - `t/taskpath.t` (AC4 reading; AC7)
  - `t/record-phase-sets.t` (AC5: the ancestor case's expected exit moves 3 → 1)
  - `t/validate-perl-conventions.t` (AC6)
  - `t/validate-consistency.t` (AC8, extending TC-9)
- `BACKLOG.md` — already amended at c- (`3ed5a306`'s anchored rule).

## Implementation Steps
### Step 1: Fail first
- [ ] Write every new test case before its fix, run it, and record that it is red. The
      exceptions are the cases marked *regression* in b- and the AC4 reading check.
- [ ] Permission-based cases (AC1(a), AC3, AC5, AC6):
      - skip when running as root, using the suite's existing idiom
        (`t/workflowfiles.t:157`);
      - restore modes through a guard that runs even when an assertion dies, before
        `tempdir` cleanup. This follows `mode_guard` in
        `t/task-workflow-delete-containment.t`.
- [ ] AC5 also runs the unreadable-*subtask* case against the new trap: it still
      exits 3.

### Step 2: Fixes, one item at a time, each followed by its test file going green
- [ ] D7 (`/aa`).
- [ ] D4 (doc).
- [ ] D2 (PhaseSetHistory, TaskLayout comment).
- [ ] D8 (Consistency).
- [ ] D1 (delete, shim).
- [ ] D5 (record-phase-sets).
- [ ] D3 (WorkflowFiles).
- [ ] D6 (PerlConventions). `cwf-manage validate` must still report no `hook_trap` or
      `hook_unreadable` row on this repo.

### Step 3: Integrity
- [ ] `sha256sum` each edited `.cwf/` file. Edit its entry. Run the pre-refresh
      `git log` check per file (`hash-updates.md`).
- [ ] Restore each edited script's working mode to its recorded ceiling.

### Step 4: Green line
- [ ] `prove -r t/` passes in full.
- [ ] `cwf-manage validate` is OK.
- [ ] Net SLOC delta with the parent's counter (`task-289/sloc.pl`), against the 289.5
      baseline, is recorded in f- (NFR3 target ≤ +40).

## Code Changes
The handler shape for delete's resolve trap. `record-phase-sets`' `root_unreadable`
has the same three lines, then its print and `exit EX_USAGE`:

```perl
eval { ($task, $rerr) = resolve_arg(...); 1 } or do {
    my $err = $@;
    CWF::TaskPath::rethrow_if_broken($err);
    die $err unless index($err, $CWF::TaskPath::UNREADABLE_PREFIX) == 0;
    die_err(CWF::TaskPath::unreadable_detail($err) . ' — refusing to delete');
};
```

The other changes are one or two lines each at the named sites. Their before and after
are visible in the diff.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `6ae49dc7ce1bcd042a4fee8f5a900842ae35b399`
Run key: `6ae49dc7ce1b-1790928157`

Mechanical check: one advisory, `task-289/sloc.pl`, which is a scratch-directory script
rather than a repository path. No change.

### Security Review

**State**: findings

Summary: the new hook_unreadable validator rows show names read from a directory listing without escaping control bytes, unlike the task-tree validators; low severity, fixed with one diag_path call per row

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/implementation/6ae49dc7ce1b-1790928157/security.md`

### Best-Practice Review

**State**: no findings

Summary: plan follows the Perl best-practice sources on eval trapping, croak-on-failure, regex /aa, empty imports, scoped warnings and test-first; the existing string-prefix error convention is out of scope

### Improvements Review

**State**: findings

Summary: record-phase-sets would carry two copies of the same unreadable-root handler, the old one still unanchored; one local sub used by both traps is smaller and consistent

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/implementation/6ae49dc7ce1b-1790928157/improvements.md`

### Robustness Review

**State**: findings

Summary: record-phase-sets' new task-root trap has no stated extent, and wrapping the existing loop would relabel a per-task unreadable error as an unreadable root (exit 1, not partial); silencing File::Find's opendir warning leaves a race or EMFILE failure reporting no hooks; a hook root that is a regular file is unspecified; mode-based tests lack the root-skip and mode-restore guards

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/implementation/6ae49dc7ce1b-1790928157/robustness.md`

### Misalignment Review

**State**: findings

Summary: record-phase-sets would classify the same unreadable croak two ways (substring match in the resolve trap being edited, start-anchored match in the new enumerate_tasks trap), and the plan's code-shape wording implies both are anchored, contradicting the design and BACKLOG text

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/implementation/6ae49dc7ce1b-1790928157/misalignment.md`

## Decomposition Check
No signal triggers: about 2 h of local edits, one person, no isolated risk.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–4 executed in order; deviations in f- (TC-6 fixture moved; two test-only corrections).

## Lessons Learned
See j-retrospective.md § Key Learnings.
