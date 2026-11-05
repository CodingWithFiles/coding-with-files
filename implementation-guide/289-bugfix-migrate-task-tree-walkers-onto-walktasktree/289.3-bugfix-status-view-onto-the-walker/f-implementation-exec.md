# status view onto the walker - Implementation Execution
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.2
- **Review Anchor**: aa61051226d7c16ac1df1c17463b5312488f6268
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

[Reference to planning file, updated with actual results]

## Step Results

### Step 1: Guards, green on the unchanged code
- **Planned**: `t/status-aggregator-walker.t` guards: AC6 literals, AC3, AC4 (v2.1),
  AC4 timestamps (v2.0).
- **Actual**:
  - The `valid` fixture and the matrix live in `t/lib/CWFTest/StatusTree.pm`. The
    test and the one-off capture script both use it.
  - The literals were captured from the unchanged scripts into
    `t/data/status-aggregator-walker/golden.json`: 104 runs (2 versions × 26 argument
    lists × text and JSON), all exit 0 with empty stderr.
  - TC-1 to TC-4 pass; `prove -r t/` 2912 green.
- **Deviations**:
  - **TC-2, self-loop at `--depth=0`, is not a guard.** Today it exits 0: the old
    view never reads the level holding the link at `--depth=0`. The guard keeps the
    self-loop at `--depth=-1` and dup-siblings at both depths. The `--depth=0`
    self-loop becomes TC-2b, fail-first in Step 4 (FR2's whole-tree scope).
  - New module `CWFTest::StatusTree`. It keeps the capture code out of the tracked
    test, so the test has no re-capture path.
- **Commit**: `5ff9ad25`.

### Step 2: `skipped_subtree_text`
- **Red**: `t/taskpath.t` failed at the import (`use_ok` of `skipped_subtree_text`;
  the file stopped at test 2).
- **Actual**:
  - The function is added and exported, and `_warn_skipped` builds its line from it.
  - TC-15b pins the sentence and enumeration's stderr line byte for byte.
  - `TaskPath.pm` hash refreshed. The recorded hash matched `HEAD`'s file before
    the refresh.
- **Commit**: `cec7f601`.

### Step 3: `WorkflowFiles::list`
- **Red**:
  - `t/workflowfiles-v20.t`: both new assertions failed (a linked
    `b-requirements.md` was listed).
  - TC-7: "the linked file is not listed" failed for text and JSON.
- **Actual**: `lstat` classification. A new name that exists but is not a regular
  file ends its mapping, with no fallback. Hash refreshed (pre-check matched).
- **Deviation**: TC-7's "marker never appears" passed before the fix as well. The
  marker sits on a line `status_get` does not return, so the listing assertion
  carries the red.
- **Commit**: `42278222`.

### Step 4: `status-aggregator-v2.1`
- **Red**: every new case failed for v2.1, for the stated reason:
  - TC-2b exited 0;
  - TC-8 and TC-12 exited 13 with no stdout;
  - TC-9 had no marker;
  - TC-10 did not exit 1;
  - TC-11 did not exit 2;
  - TC-13 exited 0 with a row;
  - TC-14 had the raw ESC in both streams;
  - TC-15 had the old wording.
- **Actual**: per d- Primary Changes:
  - `enumerate_tasks` with a collecting callback, then a flat `version_compare`
    sort; selection by number; display depth from `get_depth`;
  - one `eval` with a step marker (root, walk, resolve);
  - the clamps, the report, and `EX_UNREADABLE`;
  - the exit-code header.

  TC-1 golden literals are byte-identical. Hash refreshed (pre-check matched).
- **Deviations**:
  - **Shim**: `CWFTestShim::HideDuringWalk` replaces the planned
    `VanishAfterResolve`. S4 walks before resolving, so a directory removed after
    resolution was already walked. The reachable race is the reverse: absent from
    the walk, present at resolution.
    - The shim hides the directory during `main::enumerate_tasks` only.
    - Its first version renamed to `<dir>.hidden`, which still parses as the same
      task. It now uses a dot-name, which the walker never lists.
  - **`t/phase-set-consumers.t` TC-19d** asserted that a hostile basename is still
    reported as a JSON value. That contradicts c- S5 (JSON `task` is `null` when
    withheld), and d- had listed the file as regression-unchanged. The assertion
    now checks that the task is listed with `task` null, for v2.1 here and for
    v2.0 in Step 5. The no-forged-key and parseable assertions are unchanged.
- **Commit**: `ccb5a498`.

### Step 5: `status-aggregator-v2.0`
- **Red**: with `@FIXED = VERSIONS`, every v2.0 case failed for the same reasons as
  v2.1's, and the v2.1 cases stayed green.
- **Actual**: the same changes. `calculate_progress` takes `$num`, and the header's
  exit-code list is rewritten. TC-1 is byte-identical. Hash refreshed (pre-check
  matched).
- **Commit**: `5502d947`.

### Step 6: Close
- `grep -rn "build_tree\|natural_cmp" .cwf t`: no hits (AC7).
- `cwf-manage validate` OK. `prove -r t/`: 2926 green.
- Smoke on this repository: `workflow-manager status --depth=-1` exits 0 with 299
  rows, and no withheld marker or warning.
- c- Validation:
  - [x] Order: `version_compare` replaces `natural_cmp` (identical by
        inspection); TC-1 is green.
  - [x] Integration: `workflow-manager status` passes the aggregator's exit
        through (`exec`); g- runs it.
  - [x] e- covers the design-added cases: TC-11, TC-13, TC-6 and TC-15.
- The S1 deviation (no `walk_task_dirs` export) is recorded in d-, and holds as
  implemented.

### Review fixes (after the changeset review)
- **Actual**:
  - **Shared code**: the root/walk/resolve `eval`, scope selection, vanished-task
    check and unreadable report move into
    `CWF::StatusAggregator::Core::view_scope` and `unreadable_text`. That module
    already exists for logic shared by v2.0 and v2.1. Both aggregators now call it,
    and `EX_ERROR`, `EX_UNRESOLVED` and `EX_UNREADABLE` are named there.
  - **Exit on an unknown exception**: one that `view_scope` does not recognise is
    rethrown with `$!` and `$?` cleared, so it exits 255 rather than with a
    leftover errno. A new test pins this.
  - **Smaller fixes**:
    - labelled `next`/`last` in `WorkflowFiles::list`;
    - the shim uses the `eval { …; 1 }` form, and targets `Core`'s imported
      `enumerate_tasks`;
    - TC-2b runs under the 10 s alarm;
    - TC-15b skips through `permissions_enforced`;
    - the stale "unfiltered" comments are corrected.
  - Hashes refreshed for `Core.pm`, `WorkflowFiles.pm` and both aggregators;
    `Core`'s recorded hash matched `HEAD` beforehand.
  - Results: validate OK; `prove -r t/` 2927 green; TC-1 golden literals still
    byte-identical.
- **Deviation**:
  - d- planned no change to `CWF::StatusAggregator::Core`. Sharing the new block
    is the fix two reviewers asked for, and reuse outranks a second copy.
  - b-'s "v2.0 keeps its own script" still holds: both scripts remain.
- **Commit**: `ef5f220e`.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met (the parent AC10 and AC11
      comparisons run in g-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/changeset-reviews/implementation-exec/aa61051226d7-1790843311/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/changeset-reviews/implementation-exec/aa61051226d7-1790843311/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/changeset-reviews/implementation-exec/aa61051226d7-1790843311/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/changeset-reviews/implementation-exec/aa61051226d7-1790843311/misalignment.md`

Every finding's disposition is in its report's Author Response.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Six commits, `5ff9ad25`..`ef5f220e`. Both status aggregators now take the tree from
`enumerate_tasks`, through the shared `view_scope`:
- an unreadable subtree is reported, with exit 3;
- an unreadable root is exit 1;
- an unreadable level met during resolution is exit 2;
- a broken tree is exit 65 at any depth;
- names and Status values are clamped.

Valid-tree output is byte-identical to the literals captured before any change.
`build_tree` and `natural_cmp` are gone, and v2.0's phase roster no longer
follows links.

## Lessons Learned
- `return` inside `eval {}` must return true, or the eval reads as failed with an empty
  `$@`.
- Perl's `die` exits with a leftover `$!`; clear `$!` and `$?` before rethrowing to get
  a predictable 255.
- A test shim that renames a task directory must use a dot-name; `<dir>.hidden` still
  parses as the same task.
