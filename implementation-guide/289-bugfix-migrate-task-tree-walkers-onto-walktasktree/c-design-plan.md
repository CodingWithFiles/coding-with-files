# migrate task-tree walkers onto walk_task_tree - Design
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.1
- **Review Anchor**: 3e0cbf9d91571361d000ea50a2b1764af5fe3c28
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for migrate task-tree walkers onto walk_task_tree.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Scope of this document
This is the **parent** design: the shared contract every subtask builds on, and the
decisions that must be made once. Each subtask's own `c-` designs its sites within it
and must not change anything decided here; a needed change comes back here first.

This revision replaces the first design round (reports kept under
`plan-reviews/design/4e0108553080-1790762999/`), after the owner widened the scope:
a broken tree dies, and the task 1s are re-hierarchied. The first round's D1 ("two
questions, two answers": identity by number, containment by path) is **withdrawn**.
FR3 makes a tree where number and position disagree impossible to walk, so one rule,
the number, answers both questions.

## Key Decisions

### D1 — One strict task-name rule, in one place
- **Decision**: one task-number pattern, `$TASK_NUM_RE`
  (`[1-9][0-9]*(?:\.[1-9][0-9]*)*`), defined once in `CWF::TaskPath` and used by:
  - `validate()`, the argument check: it rejects leading zeros, and `Backlog.pm`'s
    own no-leading-zero add-on is deleted;
  - `parse_dirname`, which becomes the FR2 rule, `\A($TASK_NUM_RE)-([a-z]+)-(.+)\z`
    (`/aa`);
  - `parse_branch`, for the `<type>/<num>-<slug>` branch shape.

  `resolve_num`'s own check, the aggregators' `[a-z]+` and `task_type_of` all
  delegate to `parse_dirname`, and the `task_type_of` comment on the unresolved
  strict/loose disagreement is replaced.
  A second predicate, `is_task_shaped($name)`, keeps today's loose shape
  (`\A\d+(?:\.\d+)*-\w+-.+\z`). It exists only so the FR3 check can recognise a name
  that *looks* like a task and fails the strict rule.
- **Rationale**: FR2. One definition, and every other name test calls it.
- **Trade-offs**: `resolve_any` feeds raw identifiers to `parse_dirname`. A
  leading-zero or upper-case identifier stops resolving, which is correct under FR2.

### D2 — The FR3 check: one function, run on every task level
- **Decision**: `check_task_level($parent_num, $level)` in `CWF::TaskPath`. `$level`
  is what `read_task_level` returns, and `$parent_num` is `''` for the task root. It
  finds every breach **at that level**, then reports them together:
  - a task-shaped **link** (any link, whatever its name passes);
  - a task-shaped directory that fails `parse_dirname`;
  - a task directory whose parent number (`get_parent`, with `undef` normalised to
    `''` in this one function) is not `$parent_num`;
  - two task directories with the same number.

  A level is a **task level** when its directory is the task root or a task directory.
  Only task levels are checked. `plan-reviews/` and other non-task directories are not
  task levels (FR4 covers a task directory hidden inside one).
- **Recognising a level from its directory's basename alone**, with no comparison
  against `find_base_dir()`, so non-default bases and temp fixtures work:
  - not task-shaped: the task root (parent `''`);
  - task-shaped but failing `parse_dirname`: a breach, reported on its parent's level
    (or on its own, when it is the start);
  - passing `parse_dirname`: a task directory, with its number as the parent number.

  A test uses a non-default base path.
- **Where it runs**:
  - `walk_task_tree`: the start's own level, when the start is the root or a task
    directory, and every task node's level. A task walk therefore dies at the first
    broken level, before yielding anything.
  - `list_task_dirs`: every one-level listing of task directories.
  - Between them these cover resolution, enumeration, the gate, allocation, the status
    view, `validate` and inference, which all list through one or the other.
- **Rationale**: FR3, NFR3 (one implementation). The check needs only names and
  `lstat` kinds, which `read_task_level` already has, so it adds no filesystem reads
  (NFR1).

### D3 — How a broken tree fails: exit 65, unless a caller traps it
- **Decision**:
  - A breach calls `CWF::TaskPath::broken_tree(\@breaches)`. By default it prints the
    banner to STDERR and calls `exit 65` (`EX_DATAERR`; no CwF code uses 65 today). It
    is immediate: no partial result, no caller can carry on. `exit` still runs `END`
    blocks, so temporary-file cleanup is kept.
  - A caller that must keep a posture sets `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1`.
    `broken_tree` then dies with a `CWF::TaskPath::BrokenTree` object instead. The
    object carries the breaches. Like `CWF::TaskState::Refusal`
    (`TaskState.pm:1620-1634`), it overloads `""` to the banner, so an uncaught
    instance still prints readably. Callers recognise it with `blessed && isa`, as
    `record-phase-sets:248` does for `Refusal`.
  - The trapping callers, stated as rules so that a new file cannot fall outside
    them:
    - **`cwf-manage validate`** (FR3, owner): prints its computed `@security`
      section, then the banner, then exits 65. No task-tree validator output is
      printed.
    - **Every hook script**, whether a Claude Code hook under `.cwf/scripts/hooks/` or
      a git hook part, sets the trap unconditionally at its top. Whether a hook
      *reaches* a walk changes as modules change, so the trap does not depend on it.
      Each hook's existing error path then applies:
      - the planning-write guard denies;
      - the fail-open capture hooks log and exit 0;
      - the post-checkout part prints its failure.

      The write guard maps a `BrokenTree` to a new `PlanningGuard` token in its
      `class:detail` scheme, `tree:broken`, owned by `PlanningGuard` like its other
      deny reasons. To let the object reach it, `TaskContextInference`'s catch-all
      `eval` (`:46`) rethrows `blessed && isa CWF::TaskPath::BrokenTree`, and so does
      every other catch-all `eval` on a trapped path. 289.2 lists each one it
      changes.
    - **`delete`'s step-E re-check** (FR3's "a command that changes anything"): traps
      and turns a `BrokenTree` into `die_partial`.
  - **Enforcement**: a test runs every hook registered in `.claude/settings.json`,
    plus the post-checkout part, against a broken-tree fixture and asserts that none
    exits 65. A `PerlConventions` row also requires the trap statement in every file
    under `.cwf/scripts/hooks/` and in every git hook part.
- **The banner**: a framed, multi-line block that starts with
  `[CWF] BROKEN TASK TREE`. It lists each breach as rule, then entry. Entries are
  rendered with `_diag_path`. The fix follows: `git mv` to a valid name and number; if
  a number changes, update each moved file's `**Task**:` field and run
  `cwf-manage update-phase-baseline`. Last comes a one-line pointer to Task 289's
  `1-chore-rollup` as the worked example.
- **Rationale**: FR3 wants one fixed exit code everywhere. An uncaught Perl `die`
  takes its code from `$!`, which is unpredictable. Wrapping every entry point would
  touch a dozen scripts and still miss the next one. Exiting from the one function
  that detects the breach guarantees the code, and the two traps are opt-in and
  visible where they sit.
- **Rejected**:
  - an exception every script catches, since a new script would forget and leak an
    errno-coded exit;
  - `exit` with no trap at all, since `validate` and the write guard would then lose
    their required behaviour;
  - an always-thrown object whose exit code is set by assigning `$!` just before an
    uncaught `die` (best-practice advisory): an intermediate `eval` that rethrows
    resets `$!` on the way out, so the code is not guaranteed.

  The library-level `exit` has in-tree precedent (`SubtaskGate.pm:35`).

### D4 — Walker contract: one additive field, one public level reader
- **Decision**:
  - `walk_task_tree` nodes gain **`links`**: the names of the symlinks directly inside
    that directory (never followed). `delete` needs them, because a non-task-shaped
    link does not break the tree but must still stop a delete.
  - `_read_level` becomes public as **`read_task_level($dir)`**. It returns
    `{ files, dirs, links }` classified by `lstat`, returns `undef` if `$dir` is absent,
    and croaks with `$UNREADABLE_PREFIX` if `$dir` cannot be listed **or searched**.
  - `list_task_dirs` and `list_md_files` are re-expressed on it. They no longer return
    symlinks, and an `r--` directory croaks. They keep their list/scalar contract.
  - `list_task_dirs` runs `check_task_level` (D2). The parent number is derived from
    its directory's basename through `parse_dirname`, or `''` for the task root.
- **Unreadable stays a string-prefixed croak.** Six trap sites already use
  `$UNREADABLE_PREFIX`. Only the new broken-tree failure is an object, because its
  callers need its data (D3).
- The walker still leaves "which directories to descend into" to `select`. The
  **name rule** is no longer the caller's: `perl.md`'s sentence saying it is gets
  amended (NFR3).

### D5 — The task root: one resolver, `find_base_dir`
- **Decision**:
  - `find_base_dir`'s git-root branch resolves `implementation-guide` itself:
    - if absent, it returns `undef`, as today;
    - if present, it runs `Cwd::abs_path` and then `stat`;
    - a dangling or unresolvable link croaks with `$UNREADABLE_PREFIX`.
  - A **caller-supplied** base goes through the same private helper, so fixtures and
    `delete` get the same answer. `Validate::Workflow`'s inline copy goes, in 289.4
    with D10.
  - A symlinked root is not a broken tree (FR3). Containment and FR3 hold below it.
  - The relative-path fallback (`TaskPath.pm:52-53`, `-d` today) goes through the
    same resolver, so a dangling relative root does not read as "not a CwF repo".
- **Rationale**: one root, one path space. `perl.md` is amended: every caller may
  resolve the root, and a writer still re-verifies its target.

### D6 — Decision paths
- **Subtask gate**: children are `list_task_dirs(<parent full_path>)`, already FR3-
  checked, so number and position agree. A record is built from the path
  (`parse_dirname`, `detect_format`) with no re-resolution. An unreadable child blocks,
  as `compare` already does. Status values go through `clamp_status_value`, and
  `_clamp_status` is deleted.
- **`delete`** (`.cwf/scripts/command-helpers/task-workflow.d/delete`):
  1. **Before any cleanup (before step A)**: `lstat` the target, refusing if it is a
     symlink, missing or not a directory, and record its dev/ino. Then run
     `read_task_level(target)` and `walk_task_tree(target, select => all dirs)`.
     Refuse on any link at any level, any task-shaped directory at any depth, and any
     unreadable directory. A refusal here changes nothing. A broken tree has already
     died with exit 65 when the target was resolved.
  2. **Step E, just before `remove_tree`**: repeat step 1 through one named function,
     `_verify_target`, which a test can wrap to swap the target (the FR4 seam).
     `check_realpath_contained` is kept; today it sits inside the `-d` block at
     `delete:461-462`, and that block goes. Because the branches are already gone, a
     failure here goes through `die_partial`. That includes a `BrokenTree`, because
     `_verify_target` sets the trap (D3). A rerun then refuses at step 1, or dies
     with exit 65 when it resolves the target.
  3. **Target vanished by step E**: today's behaviour stays (skip removal, pop the
     stack).
  4. **Accepted residual**: a window remains between `_verify_target` and
     `remove_tree`. It is accepted because `remove_tree` (`safe => 1`) removes links
     rather than following them.
  5. All refusal and removal messages render paths with `_diag_path`
     (`delete:128-130` and `:469-474` print raw paths today).
- **Allocation**: a broken level dies before a number is handed out. A symlink named
  like a task is now a breach, which removes the first round's "allocation counts
  symlinks" exception.
  - `next_task_num`, inside `TaskPath`, calls `read_task_level` once and runs
    `check_task_level` on it. It takes both the task directories and its fail-closed
    "directories seen, none a task" flag from that one result.
  - `find_first_free` counts through `list_task_dirs`.
  - Filters the check makes dead are deleted: `next_task_num`'s per-entry parent
    filter (`:1273-1278`) and `find_first_free`'s "skip dotted" filter (`:1359`).
  - `$saw_dirs_ref` is removed.

### D7 — Identity after FR3
- **Decision**: one private record builder turns a walker node into today's record
  shape (`parse_dirname` plus `full_path` and `detect_format`). Siblings are
  re-sorted with `version_compare` to keep today's order.
  - `enumerate_tasks` is one `walk_task_tree` from the resolved root, mapped through
    the builder, so only an unreadable subtree is lost.
  - `find_descendants($num)` is one `walk_task_tree` from `resolve_num($num)`'s
    `full_path`, mapped the same way.
  - `find_children` and `find_siblings`' top-level branch build records from
    `list_task_dirs` through the builder. No path re-resolves a number, so the
    hand-written recursion goes.
  - `enumerate_tasks`' `on_unreadable => CODE` is **optional**. Without it, a warning
    goes to STDERR as today, because `resolve_any` must survive one unreadable subtask.
    `PhaseSetHistory` records a violation from the callback, and `record-phase-sets`
    exits non-zero after its report.
- **Deleted only where FR3 makes it dead**:
  - `TaskContextInference`'s same-number collapse;
  - `resolve_any`'s same-number compensation (the dedupe-by-`full_path` rationale at
    `:579-581` and the full-path comparison at `:613-624`).
- **`resolve_any`'s ambiguity branch stays**: shared slugs still reach it (178/179
  and 189/232 in this repository). A test pins that a shared slug is refused as
  ambiguous. Each deletion is listed in 289.2's `f-`.

### D8 — Status view
- **Decision**:
  - Both aggregators build their tree from `walk_task_tree(<resolved root>, select =>
    parse_dirname defined)`, so FR3 dies inside the walk.
  - They re-sort siblings with their existing `natural_cmp`, grouping by parent `rel`,
    so the order is byte-for-byte unchanged (FR10).
  - `on_unreadable` adds a row naming the directory and sets a non-zero exit, in text
    and JSON.
  - Names, slugs, paths and Status values are clamped (FR6).
  - v2.0 and v2.1 are both migrated (owner decision).

### D9 — The re-hierarchy (289.1)
- **Decision**:
  - `git mv` each task-1 directory into a new `1-chore-rollup/`:
    - `1-feature-cig-commands-implementation` becomes
      `1-chore-rollup/1.1-feature-cig-commands-implementation`;
    - `1-bugfix-cig-command-permissions` becomes `1.2-bugfix-cig-command-permissions`;
    - `1-chore-documentation-updates-project-status` becomes
      `1.3-chore-documentation-updates-project-status`.
  - Only fields that `validate` compares with the directory change, e.g.
    `**Task**: 1 (feature)` to `1.1 (feature)`. 289.1's `d-` lists every such field
    before editing.
  - `1-chore-rollup/` is created by the existing helper, `task-workflow create
    --task-type=chore --task-num=1 --description=rollup`, which copies the chore
    phase set (a, b, d, e, f, g, j) from the template pool:
    - a- and j- are made Finished with `cwf-set-status`, saying it is an
      administrative rollup created by Task 289 and naming the three moves;
    - b–g are Skipped, each with a one-line reason.

    This happens in its own commit, before the move.
  - The move commit contains only renames, so `git log --follow` and rename
    detection keep each file's history. The `**Task**:` field edits follow in a
    third commit.
  - The owner runs `cwf-manage update-phase-baseline` on the 289.1 branch.
    `phase-baseline.json` then names the new paths. 289.1's `g-` records that the
    same warnings are hidden as before.
  - A second scan (the tree-check script from planning) shows no FR3 breach before
    289.1 closes.
- **Rationale**: FR9. 289.1 lands before any code that would die on the old tree.
- **Open for 289.1's own design**: whether the phase-set history check treats a moved
  task differently (its git history now starts with a rename), and which baselined
  warnings that changes.

### D10 — `validate` reports an unreadable directory once
- **Decision**:
  - `Validate::Workflow` is the single reporter of unreadable task directories,
    including the root.
  - Its hand-rolled top-level `opendir` loop is **deleted**. Depth 1, and its off-set
    and `%SCAN` bookkeeping, come from the same walk. Its inline root resolution is
    replaced by `find_base_dir` in the same edit.
  - `Validate::Consistency` moves onto the walker and **skips** an unreadable subtree
    (root included), leaving the report to Workflow. Its hand-copied wording is
    deleted.
  - Both `select` the D1 rule, so they admit the same directories, and a test pins
    "exactly once".

### D11 — `-d` pre-gates: one rule, applied per site in 289.4
- **Decision**: remove a `-d` gate wherever the following open or `opendir` branches
  on the errno. Where the gate guards a fail-closed decision, keep it, but say
  "unreadable" on EACCES and "missing" only on ENOENT, with the reason at the site.

### D12 — Guard against a new hand-rolled task-tree walker (AC12)
- **Decision**: a new `CWF::Validate::PerlConventions` row, call-shaped. Outside
  `TaskPath.pm`, calls to `list_task_dirs(` and `read_task_level(` are allowed only
  in hard-coded allowlisted files, each with its reason (`SubtaskGate.pm`,
  `task-workflow.d/delete`, and any the subtasks add), in the `@GRANDFATHERED` idiom.
- **Stated residuals**, recorded at the row: recursion written on `opendir`,
  `File::Find`, `IO::Dir` or `bsd_glob` is not caught. `perl.md` keeps "which
  enumerator answers your question" as the author's decision.

## System Design
### Component Overview
- **`CWF::TaskPath`**:
  - rules: `parse_dirname` (strict), `is_task_shaped`, `check_task_level`, and
    `broken_tree` with `CWF::TaskPath::BrokenTree` and `$TRAP_BROKEN_TREE`;
  - walking: `read_task_level`, and `walk_task_tree` (+`links`, runs the check);
  - root: `find_base_dir` (resolves the root);
  - listing: `list_task_dirs` (checked) and `list_md_files`;
  - identity: `resolve_num`, `find_children`, `find_descendants` and
    `enumerate_tasks`, all path-built;
  - allocation: `next_task_num` and `find_first_free`.
- **Decisions**: `CWF::SubtaskGate`, `task-workflow.d/delete`.
- **Reports**: status aggregators v2.0/v2.1, `WorkflowFiles::list`,
  `CWF::Validate::{Workflow,Consistency}`, `PhaseSetHistory`, `record-phase-sets`,
  `TaskContextInference`, `Backlog.pm`, `cwf-checkpoint-commit`.
- **Trapping callers**: `cwf-manage validate`, every hook script (Claude Code and
  git), and `delete`'s step-E re-check.
- **Guard**: `CWF::Validate::PerlConventions`.

### Data Flow
1. `find_base_dir()`, or a supplied base, gives the resolved root. It croaks on a
   dangling link and returns `undef` if the root is absent.
2. `read_task_level` classifies one directory. At a task level, `check_task_level`
   runs, and a breach calls `broken_tree`, which exits 65 or throws when trapped.
3. The walker or `list_task_dirs` returns checked nodes, and each unreadable directory
   goes to the caller's `on_unreadable`.
4. Callers render names through the clamps (reports) or `_diag_path` (diagnostics).

### Subtask order and ownership
| Subtask | Decisions |
|---|---|
| 289.1 | D9 |
| 289.2 | D1–D7 (`delete` first); `perl.md`, numbering-abstraction and glossary amendments (NFR3), including new glossary entries for **task level**, **task-shaped** and **broken task tree** |
| 289.3 | D8 |
| 289.4 | D10–D12 and the remaining 289.4 sites in `b-`'s mapping; `perl.md` note for D12 |

289.1 lands first, because the tree must be valid before D2 exists. 289.2 lands next:
289.3 and 289.4 use `read_task_level`, the check and the resolved root.

## Interface Design
```
parse_dirname($name)            -> ($num, $type, $slug) | ()        # strict (FR2)
is_task_shaped($name)           -> bool                              # loose shape
read_task_level($dir)           -> { files, dirs, links } | undef    # croaks $UNREADABLE_PREFIX
check_task_level($parent_num, $level) -> ()  | broken_tree(...)
broken_tree(\@breaches)         -> exit 65, or die CWF::TaskPath::BrokenTree if trapped
walk_task_tree($start, select => CODE, on_unreadable => CODE)
                                -> ( { full_path, rel, num, files, links }, ... )
find_base_dir()                 -> resolved dir | undef              # croaks on dangling link
enumerate_tasks($base?, on_unreadable => CODE?)
list_task_dirs($dir)                                                  # - $saw_dirs_ref; checked
```

## Constraints
- Core Perl, POSIX, `use utf8;`; `sha256` refreshed in-diff for every tracked file.
- The walker never follows symlinks and stays read-only.
- Clamping reuses `clamp_name`, `clamp_task_path` and `clamp_status_value`;
  diagnostics and the banner use `_diag_path`.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes.
- [x] **Risk**: isolate? Yes: 289.1, 289.2.
- [x] **Independence**: Yes, in the order above.

## Validation
- [ ] Design review completed
- [ ] Integration points verified in 289.2: every caller of `parse_dirname`,
      `list_task_dirs`, `find_children` and `find_base_dir` is re-checked for the
      strict rule, the check and the resolved root.

## Plan Review — design

Plan revision reviewed: `75c186a579a5c8f1f2d51e00d8b96979a5d0a814`
Run key: `75c186a579a5-1790778360`

### Security Review

**State**: findings

Summary: broken-tree default exit 65 escapes eval and is non-blocking for PreToolUse hooks, so the write-guard's fail-closed posture rests on a hand-named trap list (already wrong: only the write guard reaches a walk) with no mechanical check; delete's pre-removal re-verify can exit 65 after branch deletion, bypassing the promised partial-state report

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/design/75c186a579a5-1790778360/security.md`

### Best-Practice Review

**State**: findings

Summary: advisory — the shared task-path library exits the process (code 65) by default on a broken tree, so a caller that forgets the opt-in trap flag, including hooks reached indirectly, loses its required behaviour; needs a test per trapping caller

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/design/75c186a579a5-1790778360/best-practice.md`

### Improvements Review

**State**: findings

Summary: the design deletes resolve_any's ambiguity branch though duplicate slugs still reach it; find_descendants keeps a hand-written recursion one walk would replace; allocation reads its directory twice and keeps filters the tree check made dead; the rollup's seven phase files are left to hand-writing when template-copier can create them

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/design/75c186a579a5-1790778360/improvements.md`

### Robustness Review

**State**: findings

Summary: design deletes resolve_any's ambiguity branch as unreachable, but shared slugs (178/179, 189/232) still hit it, so a slug lookup, including delete's, could pick the wrong task; the list of trapping hooks is wrong and inference's catch-all eval swallows the broken-tree object; delete's final re-check exits 65 and skips its partial-cleanup path; how the check recognises the task root is undefined

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/design/75c186a579a5-1790778360/robustness.md`

### Misalignment Review

**State**: findings

Summary: the strict name rule adds a third task-number grammar beside TaskPath::validate (which still admits leading zeros) and Backlog's no-leading-zero wrapper; the write guard's new bare token ignores PlanningGuard's class:detail token set and the eval-to-deny path the hook already has; the new exception class does not cite TaskState::Refusal as its model; the new terms task level, task-shaped and broken task tree are not assigned to the glossary

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/design/75c186a579a5-1790778360/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
No subtask came back to design. The croak-and-classify contract held, but left each
caller repeating the classification idiom (about +102 SLOC); see BACKLOG "One
unreadable-directory handler in TaskPath, not one per caller".

## Lessons Learned
See j-retrospective.md § Key Learnings.
