# fix the f- review findings - Implementation Execution
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.2
- **Review Anchor**: a1199de38e5041f2b2ad920d105e5770c8554c2d
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (subtask gate passed)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–4 of d-, as below.

## Step Results

### Step 1: Fail first
Every new case was written before its fix and run. All were red: TC-1a, TC-1d,
TC-2, TC-3, TC-5 (including the moved ancestor case and the POD check), TC-6, TC-7
and TC-8, across 7 test files.

The regression cases were green before the fixes:
- TC-1b and TC-1c (a broken tree exits 65 through both handlers);
- TC-3r;
- TC-5's unreadable subtask (exit 3);
- TC-6's comment case;
- TC-6's heredoc `__END__` source rule;
- this repository's hooks.

### Step 2: Fixes
- **D7**: `$TASK_NUM_RE` is now `qr/…/aa`.
- **D4**: the `enumerate_tasks` `Returns:` doc now matches the code
  (`_version_preorder`). No existing test asserts enumeration order below the top
  level, so this was checked by reading.
- **D2**: `report_label` at both `PhaseSetHistory` sites. The fix text for a withheld
  task offers no command. The `report_label` comment no longer counts its callers.
- **D8**: Consistency's fix text drops `$dir_name`. The now-unused `File::Basename`
  import is removed.
- **D1**: both delete handlers are anchored, with `rethrow_if_broken` first; the
  resolve handler uses `unreadable_detail`. `BrokenTreeAt` gains `CWF_TEST_DIE_MSG`.
  - Test helper changes in `t/task-workflow-delete-containment.t`: `fixture` takes
    `parent` and `cwf` (run from a copied `.cwf/` under a path with a space);
    `delete_task` takes `shim`, `env` and `script`.
- **D5**: one local `root_unreadable`, used by both traps (exit 1). The enumeration is
  collected before the loop. The POD `EXIT STATUS` and the constants' comment are
  updated.
- **D3**: `list` croaks with the prefix on a non-ENOENT `lstat` failure, rendering the
  directory through `diag_path`. `use CWF::TaskPath ();` is added with the load cycle
  noted, and `use Errno ();` is added.
- **D6**: `_hook_code`; root `stat`; a per-directory mode check before the file guard;
  File::Find's "Can't opendir" warning becomes a deduplicated `hook_unreadable` row;
  an unreadable file is a row; every path goes through `diag_path`.

### Step 3: Integrity
- The pre-refresh `git log 70c0fefd..HEAD` over the 8 files shows only 289.2–289.4.
- A scratch script checked that each file's HEAD bytes match its recorded digest
  (all 8 did), then replaced each digest textually.
- `cwf-manage validate`: OK. No permission drift; the scripts keep their recorded
  modes.

### Step 4: Green line
- `prove -r t/`: 146 files, 2961 tests, PASS.
- Net SLOC: the counter reads committed revisions, so it is measured at g- against
  this phase's checkpoint.

### Step 5: Changeset review and the fixes it led to
The round ran on 194 production lines (anchor `a1199de`), with all five lenses
reporting findings.

Applied:
- **The hook walk:**
  - the root is `lstat`-ed, and a symlinked root (dangling or not) is
    `hook_unreadable`;
  - the opendir warning is matched as the whole message, and the reason goes through
    `diag_path`;
  - any other warning goes on to the handler that was there before;
  - `_hook_code` also cuts at an indented `__END__`, or one with trailing text;
  - `hook_trap` rows from this walk go through `diag_path`;
  - `_check_hook_trap` takes the source, so the walk reports an unreadable file and the
    check has one output.
- **The `report_label` comment** is rewrapped.
- **Tests:**
  - the delete test reads the live prefix and checks both fixtures;
  - new cases for a crafted `): ESC LF` name, a symlinked root, and an indented
    `__END__`.

Rejected: building the hook walk on `read_task_level`. Row 8 of this same validator
forbids it outside TaskPath, and `walk_task_tree` would apply task-tree rules (exit 65)
to hook directories. A probe showed why the mode check stays:
- File::Find opens a 0400 directory without any warning;
- the hooks inside it then fail `-f`, so they would be skipped silently.

The reasons for each response are in the reports' Author Response blocks.

After the fixes:
- PerlConventions and TaskLayout digests were refreshed again. Their recorded digests
  were this phase's own refresh, so the swap stays within this task.
- `cwf-manage validate`: OK.
- `prove -r t/`: 146 files, 2961 tests, PASS.

### Deviations
- **TC-6's unsearchable subdirectory** is placed under the githooks root, not
  `.cwf/scripts/hooks`. Under `.cwf/scripts` the source-rule walk (`@SCAN_ROOTS`)
  also visits it and emits its own "Can't opendir" warning. That walk fails open on
  unreadable files and directories, which predates 289 and is out of scope. It is
  recorded as a BACKLOG entry, "Source-rule walk in PerlConventions fails open on
  unreadable files and directories".
- **Two test-only corrections.** TC-1a matched a UTF-8 em dash against undecoded
  stderr, so it now matches ASCII text. TC-5's POD regex now matches the wording
  written.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (walked at g-)
- [x] All requirements from b-requirements-plan.md addressed (as amended in c-)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (n/a; the out-of-scope finding is in BACKLOG)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Parent review items 2–9 are fixed in eight `.cwf/` files, with one fail-first test per
item. In summary:
- delete anchors its traps;
- PhaseSetHistory labels withheld paths with their numbers;
- `WorkflowFiles::list` fails closed;
- the `enumerate_tasks` doc is right;
- record-phase-sets gives exit 1 for an unreadable task root (including the root
  itself, which crashed with errno 13 before);
- the hook check sees only the code Perl runs, and reports an unreadable hook,
  directory, root or symlinked root;
- the task-number grammar declares `/aa`;
- Consistency renders a directory one way.

One new out-of-scope BACKLOG entry: the source-rule walk fails open.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/changeset-reviews/implementation-exec/a1199de38e50-1790929083/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/changeset-reviews/implementation-exec/a1199de38e50-1790929083/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/changeset-reviews/implementation-exec/a1199de38e50-1790929083/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/changeset-reviews/implementation-exec/a1199de38e50-1790929083/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/changeset-reviews/implementation-exec/a1199de38e50-1790929083/misalignment.md`
