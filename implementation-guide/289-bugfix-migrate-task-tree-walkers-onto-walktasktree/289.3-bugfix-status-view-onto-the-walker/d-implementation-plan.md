# status view onto the walker - Implementation Plan
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.1
- **Review Anchor**: 0fa83f1cba9cf28cccff2156d4d3619d8689bb46
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Implement status view onto the walker following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Fail-first, as in 289.2: each fix commit carries its tests, and the red run (before
the fix) is recorded in `f-`. Guards go first, green on the unchanged code, so any
later change to valid-tree output fails them.

## Deviation from c- S1 (implementation review)
c- S1 exported `_task_walk` as `walk_task_dirs`. The plan instead uses the
**already-exported `enumerate_tasks`**, with a collecting `on_unreadable`, and one
flat `sort { version_compare($a->{num}, $b->{num}) }` over its records.
`record-phase-sets` already uses that call shape for the same "collect and carry on"
need.

The flat sort is exactly depth-first number order on any tree that reaches it:
- every number part is at least 1 (`$TASK_NUM_RE`), so a parent sorts before its
  children;
- `misnumbered` ties each number to its parent's;
- `duplicate` rules out ties.

c- S2 already relies on numbers encoding the hierarchy. The intent of S1 holds:
- no third copy of the walk or of the comparator;
- `walk_task_tree` is unchanged;
- the records already carry `num`, `type`, `slug` and `full_path`.

This removes the rename, the new export, and the edits to `enumerate_tasks` and
`find_descendants`.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm` (c- S3): a new exported
  `skipped_subtree_text($shown)`. `_warn_skipped` builds its line from it, and that
  line stays byte-identical.
- `.cwf/lib/CWF/WorkflowFiles.pm` (S6): `list` classifies each name with `lstat`.
  - The new name exists but is not a regular file: skip the mapping, with no v1.0
    fallback.
  - The new name is absent: try the old name, as today, also by `lstat`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` (S2–S5):
  - `build_tree` and `natural_cmp` are deleted. The import of `list_task_dirs` goes;
    `enumerate_tasks`, `version_compare`, `get_depth` and `skipped_subtree_text` come
    in.
  - Main follows c- Data Flow, in one `eval` (S4):
    1. `find_base_dir`;
    2. `enumerate_tasks($root, on_unreadable => collect)`, then the flat sort;
    3. resolution.
  - Rows are selected by number. Display depth is `get_depth` minus the scope top's
    depth.
  - Clamps:
    - the slug, `(withheld)`;
    - JSON `task`, `null`;
    - Status in text and JSON, `(withheld)` / `null`.
  - The `Unknown status` warning reads `in task <num>, <phase file>`, with the value
    clamped.
  - The unreadable report goes out in text and in JSON `unreadable`.
  - Exits per S2–S4, with `EX_UNREADABLE => 3` as a named constant.
- `.cwf/scripts/command-helpers/status-aggregator-v2.0`: the same changes.
  `calculate_progress` takes `$num` for the warning.
- **Exit-code headers, both scripts** (best-practice review): v2.0's `Exit codes`
  block is **rewritten**, not extended, and v2.1 gains the same block:
  - 0, complete;
  - 1, usage error, absent root or unreadable root;
  - 2, task-id unresolved, including an unreadable level met while resolving;
  - 3, partial (an unreadable subtree, reported);
  - 65, broken task tree.

### Supporting Changes
- `.cwf/security/script-hashes.json`: `sha256` for the four files above, each in the
  commit that changes it. Run `sha256sum`, then edit (`hash-updates.md` § "How").
  First, run `git log --oneline <last-hash-set>..HEAD -- <path>` and confirm the
  intervening commits (§ "Pre-refresh verification").
- Tests:
  - **new `t/status-aggregator-walker.t`**: system-level, parameterised over
    `v2.0` and `v2.1`. Fixtures are built with `CWFTest::Fixtures`
    (`create_git_repo`, `create_task_dir`, `create_task_chain`, `write_file`,
    `mode_guard`, `permissions_enforced`, `run_cmd`). The shapes come from the parent
    `e-` table and `t/taskpath.t`'s fixtures. No local re-implementation.
  - **new `t/lib/CWFTestShim/VanishAfterResolve.pm`**: the 289.2 shim pattern
    (`PERL5OPT=-M…`, an `INIT` block). It replaces `main::resolve_num_first` with
    a wrapper that calls the original, then removes the resolved directory, so the
    S2 "vanished" case runs end to end.
  - `t/taskpath.t`: `skipped_subtree_text`, and `_warn_skipped`'s stderr line pinned.
  - `t/workflowfiles-v20.t`: `list` with a linked new name, and with a linked new
    name beside a regular old name.
  - Regression, unchanged: `t/status-missing-phase.t`, `t/statusaggregator.t`,
    `t/versionrouter.t`, `t/phase-set-consumers.t`, and `t/workflowfiles.t` (the
    other `list` caller). None asserts the old warning wording (grep: only `unlike`
    on the prefix).

- **Deletes**: build_tree, natural_cmp

## Implementation Steps
### Step 1: Guards, green on the unchanged code (commit 1)
- [ ] `t/status-aggregator-walker.t`, guard subtests, both versions:
  - **AC6 (FR5)**. The `valid` fixture is `1`, `2`, `10`, a subtask `2.1` and a
    nested `2.1.1`, all with configured Status values only: **no unknown status**,
    because S5's accepted wording change would otherwise turn this guard red. The
    matrix:
    - no task-id: `--depth=0|1|-1`, `--limit=1`, `--sort=numeric|date|modified`,
      `--workflow`;
    - task-id by number `2` and nested `2.1`, by slug, and by task-path. Each runs
      with the default depth (a task-id implies `-1`), with explicit `--depth=0` and
      `--depth=1`, and with `--limit=1`;
    - `--format=json` for each.

    For each run, stdout, stderr and the exit code must match literals captured from
    the **unchanged** scripts. The temp path is substituted in. Timestamps are pinned
    by `utime` with no commits, so the mtime fallback is used and the literals are
    stable.

    **The literals are captured once, here, and never re-captured.** Any later edit
    to one is a deviation, justified in `f-`.
  - **AC3 (FR2)**: `self-loop` and `dup-siblings`, at `--depth=0` and `-1`, text and
    JSON: exit 65, `BROKEN TASK TREE` on stderr, empty stdout. A 10 s `alarm` guards
    against a loop.
  - **AC4, v2.1**: `link-file` with `--workflow` and both date sorts: the marker
    never appears, and the order is unchanged.
  - **AC4, timestamps, v2.0**: the link target's mtime would reorder the tasks; the
    order is unchanged.
- [ ] `prove -r t/` green. Commit.

### Step 2: `skipped_subtree_text` (commit 2)
- [ ] `t/taskpath.t`:
  - `skipped_subtree_text('x')` returns the sentence;
  - `enumerate_tasks`' default stderr line for an unreadable subtree is pinned byte
    for byte (a permission case).

  Run red (the import fails), and record it.
- [ ] Add the function and rewire `_warn_skipped`. Hash refresh `TaskPath.pm`. Green.
      Commit.

### Step 3: `WorkflowFiles::list` (commit 3)
- [ ] Red first, record:
  - `t/workflowfiles-v20.t`: a linked `b-requirements.md` is not listed; a linked
    `b-requirements.md` beside a regular `requirements.md` lists neither;
  - `t/status-aggregator-walker.t`, AC4 v2.0 with `--workflow`: the marker reaches
    no output.
- [ ] `lstat`-based classification. Hash refresh. Green. Commit.

### Step 4: `status-aggregator-v2.1` (commit 4)
- [ ] Fail-first cases in `t/status-aggregator-walker.t` for v2.1, each run red
      first. Every permission case skips when `permissions_enforced()` is false
      (root), and restores its modes with `mode_guard`.
  - **AC1**:
    - `unreadable` and `unsearchable`, text and JSON:
      - the other tasks are listed, with the report line or the `unreadable` key;
      - exit 3;
      - `tasks[]` holds only readable tasks;
      - stderr carries no Perl warning. The assertion matches `Use of
        uninitialized` and `at \S+ line \d+`, not "stderr is empty", because a
        slug or path task-id legitimately prints `_warn_skipped`'s line.
    - The same with the directory below `--depth=0`, beyond `--limit=1`, and
      outside a filter naming a different task.
    - An unreadable directory named with ESC: shown as `(unprintable task path)` in
      text and `null` in JSON.
  - **AC2**: an unreadable root and an unsearchable root, without a task-id and
    with one (number and slug): exit 1, `Error: cannot read the task root`, empty
    stdout.
  - **S4**: a numeric task-id whose resolution meets an unreadable level: exit 2,
    `Error: cannot enumerate tasks: part of the task tree is unreadable`.
  - **S2**:
    - the named task's own directory unreadable: header, no rows, the report,
      exit 3;
    - vanished, through `VanishAfterResolve`: exit 2, `Error: no task matches
      identifier`, empty stdout.
  - **AC5**:
    - `esc-name`: its slug carries ESC and a C1 byte (`\x9b`), and the task holds
      an unknown Status;
    - `esc-status`: a Status with ESC and `\x9b`.

    Run with `--workflow`, text and JSON. Then **assert on stdout and on stderr
    separately**:
    - no 0x1B and no 0x9B byte in either;
    - no `\u00` control escape in the JSON;
    - `(withheld)` in the text and `null` in the JSON;
    - stderr's `Unknown status` line names `task <num>` and never the slug.
- [ ] Implement per Primary Changes. Hash refresh. `prove -r t/` green, the Step 1
      guards included. Commit.

### Step 5: `status-aggregator-v2.0` (commit 5)
- [ ] Run the Step 4 cases for v2.0 (the test is parameterised), red first.
- [ ] Implement, including the rewritten header. Hash refresh. Green. Commit.

### Step 6: Close
- [ ] `grep` shows no `build_tree` or `natural_cmp` left in `.cwf/` or `t/` (AC7,
      and the Deletes line).
- [ ] `cwf-manage validate` OK. `prove -r t/` green.
- [ ] In `f-`, tick the c- Validation items and record the S1 deviation.

## Code Changes
Not illustrated. c- S2–S6 and the steps above fix each change, and the code is the
documentation. The one non-obvious shape is S4's single `eval`. It follows 289.2's
trap pattern: `rethrow_if_broken`, then the prefix check, then rethrow.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

The parent's AC10 (scratch clone, `.cwf/` swapped, byte-identical) and AC11 (timings)
run in g-.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
No signal triggered (see c-). Five commits on one branch.

## Plan Review — implementation

Plan revision reviewed: `100bf6533c0a86a828d389b6708e17115acefa5e`
Run key: `100bf6533c0a-1790840352`

### Security Review

**State**: findings

Summary: status-view plan's control-byte tests do not say they check stderr or use a C1 byte, so a regression of the unknown-status warning back to printing the slug-bearing path could pass

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/implementation/100bf6533c0a-1790840352/security.md`

### Best-Practice Review

**State**: findings

Summary: v2.0 status-aggregator exit-code header only gains 3 and 65, leaving exit 1 as "invalid arguments" and exit 2 as "task not found" though both now also signal unreadable task trees

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/implementation/100bf6533c0a-1790840352/best-practice.md`

### Improvements Review

**State**: findings

Summary: exporting and renaming the internal walk is unneeded — the already-exported enumerate_tasks with a collecting callback, followed by one version_compare sort, yields the same depth-first number order (task numbers encode hierarchy and have no zero parts or duplicates), as record-phase-sets already does; the planned walk-equivalence test is circular

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/implementation/100bf6533c0a-1790840352/improvements.md`

### Robustness Review

**State**: findings

Summary: the walk_task_dirs-equals-enumerate_tasks unit test cannot pass on a 1/2/10 fixture because enumeration keeps its top level in name order, and the aggregators must call the walk without that flag; the byte-identity guard skips the nested task-id depth path and can be re-captured; permission-based tests need a root skip and mode restore

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/implementation/100bf6533c0a-1790840352/robustness.md`

### Misalignment Review

**State**: findings

Summary: the vanished-task case is left as possibly untestable although 289.2's PERL5OPT shim seam (CWFTestShim) already drives exactly such script-level races; new test should also name the shared CWFTest::Fixtures helpers; otherwise reuse is aligned

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/implementation/100bf6533c0a-1790840352/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six steps executed (`5ff9ad25`..`ef5f220e`). Deviations: TC-2's depth-0 self-loop
was not a guard and became fail-first TC-2b; `CWF::StatusAggregator::Core` changed
(planned unchanged) to hold the shared `view_scope`.

## Lessons Learned
A guard case must be checked green on the *unchanged* code before it is called a guard;
TC-2 at depth 0 only passed because the old view never read that level.
