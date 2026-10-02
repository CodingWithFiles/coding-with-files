# status view onto the walker - Design
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.1
- **Review Anchor**: f2ca883d0370d3fd36701e343e4e95f59698313a
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Define architecture and design decisions for status view onto the walker.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Scope of this document
This document refines the parent's `c-` D8 for the two aggregators and
`WorkflowFiles::list`. Parent D3 (exit 65, unless a caller traps it), D4 (the walker
contract) and D5 (the resolved root) are binding and unchanged here.

## Key Decisions
### S1 — The tree comes from `CWF::TaskPath`'s existing ordered walk
- **Decision**:
  - `_task_walk` (`TaskPath.pm:780`) is exported **as it is**, under the public name
    **`walk_task_dirs($start, $on_unreadable[, $top_by_name])`**. It is the one
    walk-group-re-sort loop: it calls `walk_task_tree` with the strict-name `select`,
    and returns full paths in number order (`version_compare`) at every level, depth
    first. Its two callers, `enumerate_tasks` and `find_descendants`, change only in
    the name they call.
  - Both aggregators' `build_tree` and `natural_cmp` are deleted. `version_compare`
    is the same comparison line for line: split on `.`, missing parts count as 0,
    compare with `<=>`. So the order is unchanged (FR5). b- AC6 and the parent's AC10
    are the gate; no separate equivalence check is needed.
- **Rationale**: misalignment and improvements review. D8's "re-sort with their
  existing `natural_cmp`" was a means, not a requirement. The requirement is the
  order, and a third and fourth copy of the loop is what parent NFR3 is there to
  stop. This refines D8 and does not change its outcome.
- **Not a walker contract change**: `walk_task_tree` is untouched.

### S2 — Display scope: walk everything, then select by number
- **Decision**: the walk always starts at the resolved root (`find_base_dir`, called
  once), so FR1 and FR2 see the whole tree. What is shown is then selected by task
  number, read from each path's basename with `parse_dirname`.
  - **Why the number is enough**: `check_task_level` breaches `misnumbered` unless a
    child's number extends its parent's by one level, and a breach exits 65 inside
    the walk. On any tree that reaches selection, the number therefore encodes the
    hierarchy.
  - **Scope**:
    - without a task-id: every task;
    - with one: the tasks whose number equals the resolved `num`, or starts with
      `"$num."`.

    This is the same `1` against `10` boundary today's filter uses.
  - **Display depth**: `get_depth($num)` minus the depth of the scope's top. That is
    the resolved record's `depth` with a task-id, and 1 without one. `--depth` keeps
    display depth ≤ N, and the indent is two spaces per level, as today.
  - `--sort`, `--limit`, `--workflow` and the output code run unchanged on the
    selected rows.
- **A named task that yields no row** (robustness review):
  - if its own directory is unreadable, it is in the unreadable report. The view
    prints the header, no rows and the report, and exits 3;
  - otherwise (it vanished after resolution), the view prints `Error: no task
    matches identifier` and exits 2. It never prints an empty view with exit 0.

### S3 — Unreadable: report and continue, exit 3
- **Decision**:
  - `$on_unreadable` collects each skipped path (relative to the root). The walk
    finishes, and the selected tree prints in full.
  - **Text**: after the tree, one blank line, then one line per skipped directory,
    in walk order:
    `skipping <path> and its subtasks — it could not be read`.
  - **JSON**: a top-level `"unreadable": [ <path>, … ]` beside `tasks`, present
    **only** when the list is non-empty, so valid-tree output is byte-identical. It
    is never a `tasks[]` entry.
  - `<path>` goes through `clamp_task_path`. One that fails the clamp is shown as
    `(unprintable task path)` in text, the marker `Validate::Workflow` and
    `PhaseSetHistory` already use, and as JSON `null`. The entry is never dropped.
  - **Exit 3**, after printing. That is the code 289.2 gave `record-phase-sets` for
    the same condition (`EX_UNREADABLE => 3`). It is distinct from 0, 1, 2 and 65,
    is named as a constant at the site, and passes through `workflow-manager status`
    (`VersionRouter.pm:71` `exec`s the aggregator).
  - The scope is the whole tree, whatever the display filter (b- FR1).
- **Wording (NFR2)**: the phrase moves into `CWF::TaskPath` as one exported
  function, `skipped_subtree_text($shown)`. It returns `"skipping $shown and its
  subtasks — it could not be read"`. `_warn_skipped` (enumeration) and both
  aggregators call it, each passing its own rendering of the path:
  - `diag_path` for the stderr diagnostic;
  - the clamp for report text.
- **Plan-review step 0d** (best-practice review): 0d already takes its degraded
  branch on any non-zero exit, so exit 3 lands there. b- FR1 accepts that
  consequence. 0d's line 99 describes the unknown-status warning, which still exits
  0, so `plan-review.md` stays as it is.

### S4 — Order of operations, and the errors on the way
One `eval` around steps 1–3 below, with three dispositions:
- a `BrokenTree` is rethrown (`rethrow_if_broken`), giving exit 65 and the banner;
- an `$UNREADABLE_PREFIX` croak is handled as the step says;
- anything else is rethrown.

The steps:
1. **`find_base_dir`**, once. Its value goes to the walk and to resolution, so both
   see one root string.
2. **The walk, before resolution.** An unreadable root croaks here: `Error: cannot
   read the task root <diag_path(root)>`, exit 1. That is the code the absent-root
   case already uses, and the line is a diagnostic, so it uses `diag_path`. Walking
   first means an unreadable root is never misread as a resolution failure.
3. **Resolution** (`resolve_num_first`, with the same root), only with a task-id.
   - A returned reason exits as today: 2 for `unresolved`, otherwise 1.
   - `resolve_num` croaks `$UNREADABLE_PREFIX` when a level it lists is unreadable.
     That is the same condition `resolve_any` already reports as
     `$PART_UNREADABLE`. So the view prints `Error: $PART_UNREADABLE` and exits 2,
     as for that reason.
   - Slug and path forms enumerate, and an unreadable subtree warns on stderr
     through `_warn_skipped`. That is 289.2's behaviour, left unchanged.

### S5 — Clamps (FR4)
Report text: clamped value or marker in text, JSON `null` when withheld.

| Field | Where | Clamp | Withheld as |
|---|---|---|---|
| slug | text tree line | `clamp_name` | `(withheld)` |
| `task` (basename) | JSON | `clamp_name` | `null` |
| Status value | `--workflow` text and JSON | `clamp_status_value` | `(withheld)` / `null` |
| unreadable path | text and JSON | `clamp_task_path` | `(unprintable task path)` / `null` |

- `num` and `type` pass the strict name rule (digits and dots; `[a-z]+`), so they
  need no clamp. Phase-file names come from the phase set (constants), not from
  `readdir`.
- The code-review `why`, `window` and `phase` values are bound by their reader's
  grammar (security review, b-), so they are not clamped again.
- **The `Unknown status` warning (stderr)** names the task by **number** and the
  phase file by its phase-set name, as the zeroed-phase warning beside it already
  does: `Warning: Unknown status "<v>" in task <num>, <phase file>`. The value goes
  through `clamp_status_value` (`(withheld)` when it fails). No slug-bearing path
  is printed. `diag_path` would pass C1 bytes (security review).
  - **A visible change**: this line's wording changes wherever an unknown status
    exists, valid tree or not. b- FR5's byte-identity holds for trees without one;
    parent AC10 shows whether this repository has any.
- The internal `--limit` key keeps the raw slug. It is never printed.

### S6 — v2.0's `WorkflowFiles::list`: `lstat`, not `-f`
- **Decision**: a mapping counts only when `lstat` says its name is a regular file.
  - A symlinked phase file is treated as absent: it is not listed, read or counted.
    That is v2.0's existing shape for a phase it does not hold. It differs from
    v2.1's `Missing` row because v2.0 lists only the files it holds.
  - **No fallback past a link** (robustness review): if the new name exists but is
    not a regular file, that mapping is skipped. Its old (v1.0) name is not tried,
    so a link cannot be shadowed by a stale file. The new name being absent falls
    back to the old one, as today.
- `get_task_timestamps` (both versions) is unchanged: `list_md_files` already
  excludes links (289.2). The timestamp half of b- AC4 is a guard.
- **Accepted window**: as b- FR3 states. There is no `O_NOFOLLOW` open; the readers
  are the shared `status_get` and `code_review_disposition_get`.

### S7 — Threat categories (FR4(a–e))
- **(a) and (b), command execution**: no new command. `get_task_timestamps` keeps
  `git` with an argument list and no shell, and its pathspec stays the enumerated
  regular files.
- **(c), untrusted text into agent context**: S5's clamps and S3's withheld markers.
  The output is terminal-safe, not inert to a model (parent NFR4).
- **(d), environment**: no new environment variable is read.
- **(e), filesystem trust**: S6 and the walker (no link is followed). The accepted
  window is stated in S6.

## System Design
### Component Overview
- **`CWF::TaskPath`**: `walk_task_dirs` (the exported `_task_walk`) and
  `skipped_subtree_text` (new). It owns the walk, the order, the FR3 check and the
  wording.
- **`status-aggregator-v2.1` / `-v2.0`**: root, walk, resolve, select (S2), measure,
  clamp (S5), print, then report (S3) and exit.
- **`CWF::WorkflowFiles::list`**: the v2.0 phase-file roster, classified by `lstat`.

### Data Flow
1. Parse the options.
2. `find_base_dir`, then `walk_task_dirs(root, collect)`. A broken tree exits 65; an
   unreadable root exits 1 (S4).
3. With a task-id: `resolve_num_first(…, root)` (S4).
4. Select the scope and depth by number (S2). Build each row from `parse_dirname`
   of the basename, then `calculate_progress`.
5. `--workflow`, `--sort` and `--limit` work as today, on the rows.
6. Print the tree, clamped (S5), then the unreadable report (S3).
7. Exit 2 if a named task yielded no row and was not reported unreadable; 3 if
   anything was skipped; otherwise 0.

## Interface Design
- `CWF::TaskPath::walk_task_dirs($start, $on_unreadable[, $top_by_name])`: the
  existing `_task_walk`, unchanged, exported.
- `CWF::TaskPath::skipped_subtree_text($shown)` returns the sentence.
- Status JSON gains an optional top-level `unreadable` array of strings or `null`.
  The `tasks[]` shape is unchanged.
- Status exit codes:
  - 0: complete;
  - 1: error (usage, absent root, unreadable root);
  - 2: unresolved task-id, including an unreadable level met while resolving;
  - **3: partial (an unreadable subtree)**;
  - 65: broken tree.

## Constraints
- The parent prohibitions in b- Constraints hold. `walk_task_tree` itself is
  unchanged.
- Hash-tracked: both aggregators (script `sha256`), plus `TaskPath.pm` and
  `WorkflowFiles.pm` (lib, `sha256` only).

## Decomposition Check
- [ ] **Time**: No. · [ ] **People**: No. · [ ] **Complexity**: No.
- [ ] **Risk**: No. · [ ] **Independence**: No.

No decomposition.

## Validation
- [ ] Design review completed (plan review below)
- [ ] Order: `version_compare` and `natural_cmp` are identical by inspection. b- AC6
      and parent AC10 are the gate.
- [ ] Integration: `workflow-manager status` passes exit 3 through. Step 0d takes
      its degraded branch on exit 3 (accepted, b- FR1) and ignores the top-level
      key it does not read.
- [ ] e- covers what this design added beyond b-'s ACs:
      - the named-task-absent exit 2;
      - the unreadable-level-during-resolution exit 2;
      - the no-fallback-past-a-link case;
      - the number-and-phase `Unknown status` warning.

## Plan Review — design

Plan revision reviewed: `6f923b4f5e2e3f262d494fa19dc9ea7618632061`
Run key: `6f923b4f5e2e-1790839985`

### Security Review

**State**: findings

Summary: status view's unknown-status warning would print a slug-bearing path through the control-byte repair renderer (which passes C1 bytes) instead of naming the task by number as the adjacent warning does; design does not state per-category threat coverage

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/design/6f923b4f5e2e-1790839985/security.md`

### Best-Practice Review

**State**: findings

Summary: new exit 3 for any unreadable subtree is not reconciled with plan-review step 0d, which treats every non-zero status exit as an unavailable enumeration and documents the helper as exiting zero

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/design/6f923b4f5e2e-1790839985/best-practice.md`

### Improvements Review

**State**: findings

Summary: exporting the existing path-returning walk as-is is enough — task numbers already encode hierarchy (enforced by the misnumbered check), so changing the walk to return nodes and editing its two existing callers adds churn for no gain; the pre-deletion comparator-equivalence check duplicates what inspection and the byte-identical AC already prove

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/design/6f923b4f5e2e-1790839985/improvements.md`

### Robustness Review

**State**: findings

Summary: the unreadable-root exit 1 is lost whenever a task-id is given, because number-first resolution croaks outside the guarded eval; an unreadable or vanished named task gives an undefined, possibly exit-0 empty view; scope matching by rel depends on an unstated shared root; a symlinked v2.0 phase file can fall back to its v1.0 name

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/design/6f923b4f5e2e-1790839985/robustness.md`

### Misalignment Review

**State**: findings

Summary: status display depth is specified as a new path-segment count although TaskPath's exported get_depth and the resolved record's depth already supply it; otherwise reuse of the walk, wording, clamps and exit codes is aligned

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/design/6f923b4f5e2e-1790839985/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed (S1–S6), with one correction: S4's walk-then-resolve order made
the planned "vanish after resolve" race unreachable; the reachable race is the reverse,
tested by the `HideDuringWalk` shim. S5's JSON `null` clamp changed TC-19d in
`t/phase-set-consumers.t`, which d- had wrongly listed as unchanged.

## Lessons Learned
When a design fixes an order of operations, derive the reachable races from that order
before naming test shims.
