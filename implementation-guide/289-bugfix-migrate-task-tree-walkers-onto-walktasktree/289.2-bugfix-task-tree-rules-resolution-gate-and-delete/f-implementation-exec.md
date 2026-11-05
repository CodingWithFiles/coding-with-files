# task tree rules, resolution, gate and delete - Implementation Execution
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.2
- **Review Anchor**: af003443237f94cd7777291de1eebb4246b6e39c
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Eight commits, one per step, in the planned order. Every commit ended with
`prove -r t/` green and the sha256 of every changed tracked file refreshed in
that commit. From commit 4 on, `cwf-manage validate` reports exactly one
violation (see Blockers).

| Step | Commit | Subject |
|---|---|---|
| 1 | `17b59afc` | delete removes only a task directory it has checked |
| 2 | `f8acd360` | one strict task-name rule |
| 3 | `1fb95d1f` | the task-tree check, not yet wired |
| 4 | `98dee7cb` | postures for a broken task tree, before the check is wired |
| 5 | `6739fbac` | wire the task-tree check into every enumeration |
| 6 | `85af8eba` | records from the walk; unreadable subtrees reported |
| 7 | `94dd9786` | one path renderer: cwf-apply-artefacts uses diag_path |
| 8 | `9c407a67` | document the enforced task-tree invariant |

## Step Results

### Step 0: Baseline
- **Actual**: at `e56e7d48` (the plans only, after `cb42fb3b`): 141 files, 2874 tests,
  PASS; `validate` OK (10 baselined).

### Step 1: `delete`
- **Actual**: `t/task-workflow-delete-containment.t` and the shim
  `t/lib/CWFTestShim/DeleteSwap.pm`. Red: all five subtests, 60 failing assertions (every
  blocker case deleted or half-deleted; every swap mode removed the directory). Then
  `diag_path` public, `read_task_level` with `links`, `is_task_shaped`,
  `$TRAP_BROKEN_TREE`, `delete_blockers`, and `_verify_target` at Call 1 and Call 2.
- **Deviations**:
  - **Call 1 sits after Check 5**, as `c-` S6 says, and replaces Check 3's position in
    effect. Check 5 (`find_children`) now passes an unreadable-prefix croak through
    to Call 1, which names it. Without that, a `000` target died at Check 5 with an
    errno exit.
  - **Resolution is trapped** for the unreadable prefix: resolving a `000` task croaked
    (its format read) with an errno exit. It is now a `die_err` refusal (exit 1).
  - **Shim mode (d)**: `delete_blockers` returning `()` means "no blockers", which is a
    legitimate allow, so it cannot exercise the step-E else-branch. Mode `die` (a plain
    error from the re-check) exercises it instead. Mode `chmod` covers TC-1.6.
  - **Blocker kind `hidden`** (a dot-named entry) joins `link`, `task` and `unreadable`.
  - "missing" and "not a directory" targets do not resolve, so they are refused at
    resolution ("no task matches"). `_verify_target`'s own branches for them are
    reachable only through a race. With the stack naming the task, a missing target
    is the existing rerun path (`task-workflow-delete-stack.t` E3), so the test
    clears the stack for those two cases.
  - The exit-code header names 65, and says exit 2 at step E carries no rerun advice.

### Step 2: The name rule
- **Actual**: red on every `validate`/`parse_dirname`/`parse_branch` case. TC-2.2
  (`resolve_num('01')`, `next_task_num('01')`) passed red: they were already undef,
  because `01` never equalled a parsed `1`. They are guards.
- **Deviation**: TC-2.4 said `canonical_task_num` answers "as it did".
  `t/backlog-structure.t` asserted that `0` and `10.0` are canonical. Under D1 a zero
  component is not a task number, so the test moves them to the refused list.

### Step 3: The check, not wired
- **Actual**: red, as "undefined subroutine". The live-tree guard (TC-3.6) passes:
  this repository's tree has no breach.
- **Banner**: its first line is `[CWF] BROKEN TASK TREE`, then a rule (changed in
  Step 5, so that a caller reporting one line reports the header; D3 says the block
  "starts with" it).

### Step 4: Postures
- **Actual**: the trap line in all twelve hook files, by a script that inserts it
  after a unique anchor (the last `use` line) and keeps each file's mode.
  `rethrow_if_broken` at all six prefix traps and every S4 catch-all, plus
  `Consistency.pm:156`. `cmd_validate`'s body moved into `_validate_tree`, which runs
  under the trap, with `_print_violations` shared. `tree:broken` is
  `PlanningGuard::DENY_TREE_BROKEN`. The PerlConventions `hook_trap` row is a
  required-presence check over `@HOOK_ROOTS`.
- **Red**: TC-4.1 (conventions row) and TC-4.3 (prefix traps) failed against
  commit 3.
- **Deviation**: `t/validate-perl-conventions.t` TC-U7's fixture is a hook path, so it
  gained the trap line to keep its count of one.
- **Finding, corrected**: `d-`'s Findings said the installed git hook copy "lives
  outside git". It does not: `.githooks/post-checkout.d/10-cwf-task-stack` is tracked.
  See Blockers.

### Step 5: Wire the check
- **Actual**: `list_task_dirs` and `list_md_files` on `read_task_level`;
  `walk_task_tree` checks its start level and every task node's level;
  `next_task_num` reads its level once and checks it. Its per-entry level filter was
  deleted here rather than in Step 6, because the rewrite made it dead. Red: every
  TC-5.1/5.2/5.3/5.6/5.7 case, against the unwired code. The live-tree guard still
  passes, and this repository's `validate` does not exit 65.
- **Tests that planted breaches on purpose** now expect the broken tree, and fixtures
  that only needed another task get a valid one:
  - `t/taskpath.t`: the Tier C fixture's top-level `1.1-…`, TC-7, TC-9(c), TC-10,
    TC-W2, `resolve_num_first`, and Task 282 TC-9;
  - `t/validate-workflow.t`, `t/validate-consistency.t`, `t/subtask-gate.t` TC-18,
    `t/taskcontextinference.t` TC-6, `t/taskstack.t` A8;
  - `t/phase-set-history.t` (two TC-13s), `t/phase-baseline.t` TC-6;
  - `t/record-phase-sets.t` TC-29d/e/k, `t/inheritance-task-id.t`,
    `t/security-review-classify.t`;
  - `t/task-workflow-delete-merged.t` TC-23 and the containment symlinked-target
    case, both now exit 65.
- **Lost coverage, stated**: `phase-set-history.t`'s "same-number tasks deleted
  together keep their own origins" depended on two current task 53s. That state is
  now a broken tree, so the case asserts the stop instead. The history logic for
  duplicate numbers in *past* commits is no longer tested.
- **Fix found by TC-5.2**: `validate`'s integrity report was buffered behind the
  banner. STDOUT is now flushed before the banner.
- **TC-5.4** (a broken tree met only at Call 2) passes against the unwired code too:
  `delete_blockers` already refuses the nested task directories. It is a guard.
- **The post-checkout part** on a broken tree takes its own error path, which exits 1
  (git keeps the checkout). That is its own code, not 65, and the test pins it.

### Step 6: Identity, gate, history, inference
- **Actual**:
  - `_task_record` is the one builder. Its `brief` option gives enumeration's cheap
    shape, and it tolerates an unreadable directory (format undef) so the gate sees
    that child;
  - `enumerate_tasks` and `find_descendants` are one walk each (`_task_walk`),
    keeping today's order: top level by name, below by number;
  - `find_children` of an unknown number is `()`;
  - `resolve_any`'s compensation is deleted, and `$PART_UNREADABLE` added;
  - `find_base_dir` and caller bases go through `_resolve_root`;
  - the gate's `clamp_status_value // '(withheld)'`, with `_clamp_status` deleted;
  - PhaseSetHistory's per-directory `tree-unreadable` row;
  - `record-phase-sets` exits 3 with the directory named;
  - `_infer_workflow_step` uses `read_regular`;
  - the `resolve_num_first` comment is corrected.
- **Red**: TC-6.2, 6.3, 6.4, 6.5, 6.6 and 6.7 failed against commit 5. TC-6.1 passed
  (guard: a non-task-shaped link was already ignored, and the task-shaped one is a
  breach since commit 5).
- **Deviations and fixes the tests found**:
  - **Security regression, fixed in this commit**: resolving the root (D5) removed
    the symlink from `ReportPreserve`'s textual root walk. A task tree symlinked to
    `.claude/skills` would have been written into
    (`t/report-preserve.t` TC-5). `ReportPreserve` now re-roots the resolved task
    directory under its textual task-tree path before the walk. `record-phase-sets`
    had the same class of issue: its decisions and its `DirWalk` write path use the
    textual base. It now re-roots each enumerated directory, and anchors at the git
    root whenever `find_base_dir` leads there. `perl.md` records the rule.
  - **`resolve_any` reports**: its `on_unreadable` both flags and warns. A callback
    that only flagged would have dropped the report on a successful resolution
    (TC-5.5).
  - **An unreadable top-level task is no longer enumerated at all**. The walk skips
    the node, where the old code listed task N and skipped only its subtasks. So
    resolving a `000` task by number now answers `$PART_UNREADABLE`, and `delete`
    of a `000` or `r--` target refuses at resolution with that reason.
  - **`t/phase-baseline.t` TC-10**: an unreadable task directory now makes the history
    source incomplete (a `tree-unreadable` row), so only the gone off-set task counts
    as stale (1, was 2). This is the conservative direction the test's own title
    states.
  - **`record-phase-sets`' `exit`**: `exit $status != … ? … : …` parsed as
    `(exit $status) != …`. It is parenthesised.
  - **Permission drift** on `record-phase-sets` (0700 after editing, against a
    recorded 0500) was clamped on sight with `cwf-manage fix-security`.
- **Inference's "same-number collapse"**: as `d-` recorded, there was nothing to
  delete (`TaskContextInference:395,440` are number-keyed hashes, correct now that
  numbers are unique).
- **`_coalesce`'s "two directories share task-num" message** is unreachable now. It is
  left in place: harmless, and outside D7's list.

### Step 7: `_safe` fold
- **Actual**: the 14 calls now use `diag_path` (imported). Every argument is defined
  on its path (`:1066` keeps its own `// ''`), so the output is unchanged. Both
  `cwf-apply-artefacts` test files pass unchanged.

### Step 8: Docs
- **Actual**: glossary (the task-num rule, the task-path note, and the task level,
  task-shaped and broken task tree entries), the numbering abstraction (invariant
  enforced; the `01` leak replaced by the leak that remains), `perl.md` (name rule,
  root resolution, re-rooting writers). Both tracked docs rehashed.

### Step 9: Re-check
- **Callers** re-grepped (`validate`, `parse_dirname`, `parse_branch`,
  `list_task_dirs`, `find_children`, `find_base_dir`; 35 files). All go through the
  strict rule and the checked listing. Two root consumers compare paths textually and
  were fixed in Step 6. The status aggregators and the context-inheritance backends
  are 289.3's and 289.4's.
- **Catch-all `eval`s on a trapped path**: no new site.
  - `workflow-manager.d/gate:79` and `TaskLayout::record_candidate` sit on untrapped
    paths, where `broken_tree` exits 65 itself, or reach no walk.
  - `ReviewCapture.pm:486` stays a catch-all by design (S4).
- **AC12** runs in `g-`.

### Review fixes (commit `95f3246a`)
All five lenses reported findings. Applied:
- **delete removal**: `remove_tree` drops `safe => 1`, which silently skipped
  a write-protected entry, so `delete` reported the directory removed and
  popped the stack while it remained. Absence is now checked, and a failed
  removal has its own rerun message. The changed-directory message no longer
  points at a hand edit of the stack. A broken tree met at step E prints its
  whole banner.
- **re-rooting**: `CWF::TaskPath::reroot` is the one re-root, now with three
  users. The third, `PhaseSetHistory`, would have lost every task path under a
  symlinked root without saying so.
- **smaller fixes**:
  - `is_broken_tree` replaces three copies;
  - the In Progress match uses `[ \t]*`;
  - `find_children` returns through an array;
  - `_task_record` uses a bare `return`;
  - `diag_path` now covers the remaining raw-path lines in `cwf-manage` and
    `cwf-apply-artefacts`;
  - perl.md documents the hook-trap rule.

Rejected, with reasons, in each report's Author Response:
- the first-line helper merge;
- `canonical_task_num` removal;
- `delete_blockers`' single read;
- the D3 trap design, a trade-off the parent design accepted;
- `_validate_tree`'s positional arguments.

New tests:
- a write-protected subdirectory;
- history under a symlinked root (red without the fix);
- an empty Status line.

The suite now has 2908 tests.

## Blockers Encountered
- **Owner step outstanding (blocks a green `validate`)**: since commit 4, validate
  reports one SECURITY violation. The tracked installed copy
  `.githooks/post-checkout.d/10-cwf-task-stack` differs from its template
  `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`, which gained the
  trap line. It is the expected, planned refresh, surfaced rather than smoothed. The
  owner runs `.cwf/scripts/cwf-manage update` (it re-applies the artefacts) in their
  own terminal on this branch and commits the refreshed copy. Every other validate
  check is green at every commit.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met (AC12 runs in g-; the owner refresh is
      outstanding)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/changeset-reviews/implementation-exec/af003443237f-1790837264/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/changeset-reviews/implementation-exec/af003443237f-1790837264/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/changeset-reviews/implementation-exec/af003443237f-1790837264/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/changeset-reviews/implementation-exec/af003443237f-1790837264/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/changeset-reviews/implementation-exec/af003443237f-1790837264/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: owner refresh of the installed post-checkout copy, needed before g- closes (see Blockers)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Eight commits as planned, plus one for the review findings (`95f3246a`). 144 test
files and 2908 tests pass (baseline 141 and 2874).
The parent's `d-implementation-plan.md` correction (the inference fix moved from
289.4 to 289.2, the owner's decision) rides in this phase's checkpoint commit.

The owner step in Blockers was done in g-; `validate` is OK from `48301e74`.

## Lessons Learned
`remove_tree(safe => 1)` reports success while leaving entries behind; check absence
after removal. Record dead code made by an invariant as it is found.
