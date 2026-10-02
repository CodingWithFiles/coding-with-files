# migrate task-tree walkers onto walk_task_tree - Implementation Plan
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.1
- **Review Anchor**: 91b23b218b2419a720b68233299a3c26f7816feb
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement migrate task-tree walkers onto walk_task_tree following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## How this parent is executed
All code and data changes land in the subtasks. This plan fixes three things:
- what each subtask owns;
- the order the subtasks run in;
- what the parent's own `f-`/`g-` do once they are all Finished.

The subtask gate blocks the parent's `f-` until all four children are terminal. Each
subtask runs its own a–j, cites this parent's `b-` (FRs, ACs) and `c-` (D1–D12), and
**must not change a parent decision**: a needed change comes back to the parent's `c-`
first.

This revision replaces the first implementation-plan round (reports kept under
`plan-reviews/implementation/cd142d42c65a-1790763343/`). It keeps that round's
branch discipline and AC-ownership structure, re-cut for four subtasks.

## Files to Modify
### 289.1 — re-hierarchy of the task 1s (D9)
- New `implementation-guide/1-chore-rollup/`, created by `task-workflow create
  --task-type=chore --task-num=1 --description=rollup`. Its a- is written through
  `/cwf-task-plan 1`, which is the one place the explanation lives: an administrative
  rollup, the three moves, and why the other phases are skipped. a- is Finished.
  b, d, e, f, g and j are set Skipped with `cwf-set-status`, which takes no reason
  text. **Commit 1.**
- `git mv` of the three directories:
  - `1-feature-cig-commands-implementation` to `1-chore-rollup/1.1-…`;
  - `1-bugfix-cig-command-permissions` to `1-chore-rollup/1.2-…`;
  - `1-chore-documentation-updates-project-status` to `1-chore-rollup/1.3-…`.

  **Commit 2**, renames only.
- The fields `validate` compares with the directory (e.g. `**Task**: 1 (feature)` to
  `1.1 (feature)`), each listed in 289.1's `d-` before editing. **Commit 3.**
- `implementation-guide/phase-baseline.json`, refreshed by the **owner** running
  `cwf-manage update-phase-baseline` on the 289.1 branch. **Commit 4.**
- No `.cwf/` code changes.

### 289.2 — rules, the check, resolution, the gate, `delete`, hooks (D1–D7)
- `.cwf/scripts/command-helpers/task-workflow.d/delete`: **first**.
  - Before step A: `lstat` the target, record its dev/ino, then read its level and
    walk it.
  - At step E: `_verify_target`, which is trapped and routes a failure to
    `die_partial`. It keeps `check_realpath_contained`, which today sits inside the
    `-d` block at `delete:461-462`; removing the block must not remove it.
  - Every message renders paths with `diag_path` (today `:128-130` and `:469-474`
    print raw paths).
- `.cwf/lib/CWF/TaskPath.pm`:
  - `$TASK_NUM_RE`, used by `validate`, `parse_dirname` (strict) and `parse_branch`;
  - new `is_task_shaped`, `check_task_level` and `broken_tree`;
  - the `CWF::TaskPath::BrokenTree` object (modelled on `TaskState::Refusal`) and
    `$TRAP_BROKEN_TREE`;
  - `read_task_level` made public, and `links` on walker nodes;
  - `_diag_path` made public as `diag_path` (exported), for `delete`, the gate and
    the banner;
  - `.cwf/scripts/command-helpers/cwf-apply-artefacts`: its copy, `_safe` (`:966`,
    14 calls), is deleted and every call uses `diag_path` (owner decision,
    2026-09-30). The copy has drifted: it renders `undef` as `''`, where
    `diag_path` gives `(undef)`. 289.2's `d-` checks each call site for an `undef`
    input and records whether any output changes. The existing
    `cwf-apply-artefacts` tests must pass unchanged, or each difference is listed.
    The comments at `:163` and `:965` that point at the copy are updated;
  - the walker and `list_task_dirs` run the check; `$saw_dirs_ref` removed;
  - `find_base_dir` resolves the root, in both branches;
  - the record builder, used by `find_children`, `find_siblings`, `find_descendants`
    and `enumerate_tasks` (optional `on_unreadable`);
  - `next_task_num` and `find_first_free`, with their dead filters deleted;
  - `resolve_any`'s same-number compensation deleted, and its ambiguity branch kept;
  - the `task_type_of` comment.
- `.cwf/lib/CWF/Backlog.pm`: its no-leading-zero add-on deleted (it now delegates to
  `validate`).
- `.cwf/lib/CWF/SubtaskGate.pm`: children from `list_task_dirs`; `clamp_status_value`;
  `_clamp_status` deleted.
- `.cwf/lib/CWF/PhaseSetHistory.pm`, `.cwf/scripts/migrations/record-phase-sets`: the
  `on_unreadable` callers.
- `.cwf/lib/CWF/TaskContextInference.pm`:
  - its catch-all `eval` (`:46`) rethrows `BrokenTree`;
  - the same-number collapse is deleted;
  - `_infer_workflow_step` reads no symlinked phase file (moved from 289.4 by owner
    decision, 2026-10-01, so AC1's inference case is fail-first where the AC table
    puts it).
- `.cwf/lib/CWF/PlanningGuard.pm`: the `tree:broken` token.
- Hooks: every file under `.cwf/scripts/hooks/`, and
  `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`, set
  `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1` at the top. The write guard maps a
  `BrokenTree` to `tree:broken`.
  - A hook that never loads `CWF::TaskPath` must not print "used only once" under
    `use warnings`. Either it loads the module, or the variable is declared where
    the hook can reach it. 289.2's `d-` picks one and a test asserts a clean
    STDERR.
  - The catch-all `eval` in `ReportPreserve.pm:115` (around `resolve_num`) is one of
    those that must rethrow `BrokenTree`.
- `.cwf/scripts/cwf-manage` (`cmd_validate`): the trap. It prints `@security`, then
  the banner, then exits 65.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: the "hooks set the trap" row.
- Docs, amended, not added to:
  - `docs/conventions/perl.md` (D4, D5; the name-rule sentence);
  - `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`;
  - `.cwf/docs/glossary.md`: the `task-path` uniqueness note, and new entries for
    task level, task-shaped and broken task tree.
- Tests:
  - `t/taskpath.t` (AC2 trees, check, rules, root recognition, non-default base);
  - `t/subtask-gate.t`;
  - `t/task-workflow-delete-*.t`, or a new `t/task-workflow-delete-containment.t`;
  - `t/phase-set-history.t`, `t/record-phase-sets.t`, `t/taskcontextinference.t`;
  - `t/planning-guard.t`, `t/pretooluse-planning-write-guard.t`;
  - the capture-hook tests and `t/taskstack-hook.t`;
  - `t/validate-perl-conventions.t`, `t/backlog-*.t`;
  - a new `t/hooks-broken-tree.t`. Its set is **every file under
    `.cwf/scripts/hooks/` plus the git hook parts**, the same set the PerlConventions
    row covers, not the hooks registered in `settings.json`. Registration depends on
    config knobs: the planning-write guard is off in this repository, and it is the
    one hook that denies. Against a broken tree:
    - a PreToolUse hook exits **0 or 2**; an uncaught die exits 255, which is also
      non-blocking, so "not 65" is not enough;
    - the write guard exits 2 with `tree:broken`;
    - every other hook exits with its own documented code, never 65 or 255.

### 289.3 — status view (D8)
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` and `-v2.0`:
  - `build_tree` on the walker, with the natural re-sort;
  - an `on_unreadable` row and a non-zero exit;
  - clamps.
- `.cwf/lib/CWF/WorkflowFiles.pm`: `list`'s `-f` (reads symlinked phase files).
- Tests: `t/status-missing-phase.t`, `t/versionrouter.t`, `t/workflowfiles*.t`, and a
  new `t/status-aggregator-walker.t`.

### 289.4 — validation and the remaining sites (D10–D12)
- `.cwf/lib/CWF/Validate/Workflow.pm`: the top-level loop is deleted and depth 1
  comes from the walk. It becomes the single unreadable reporter, and its inline root
  resolution is replaced by `find_base_dir`.
- `.cwf/lib/CWF/Validate/Consistency.pm`:
  - moves onto the walker and skips an unreadable subtree;
  - raw `$file`/`$fnum`/`$dir_name`/`path`/`branch` are clamped;
  - its copy of the unreadable wording is deleted.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: the call-shaped D12 row.
- `-d` pre-gates (D11):
  - `PhaseSetHistory.pm:108,151`;
  - `TaskLayout.pm:451`;
  - `TaskContextInference.pm:500,526,540`;
  - `record-phase-sets:71`.
- `.cwf/lib/CWF/TaskContextInference.pm`: `task_slug` and `workflow_step` are
  clamped. (The phase-file walker's symlink fix moved to 289.2.)
- `.cwf/lib/CWF/Backlog.pm`: `_scan_task_dirs` clamps printed names and reports an
  unreadable directory instead of dying.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: `phase_files` treats an
  unopenable task directory as an error, not an empty list.
- `docs/conventions/perl.md`: the D12 note and its residuals.
- Tests: `t/validate-workflow.t`, `t/validate-consistency.t`,
  `t/validate-perl-conventions.t`, `t/taskcontextinference.t`, `t/backlog-*.t`,
  `t/checkpoint-commit-staging.t`.

### Every subtask
- `.cwf/security/script-hashes.json`: `sha256` refreshed in the same commit as each
  tracked file it changes. Lib `.pm` files have no `permissions` key.

- **Deletes**: _clamp_status
  (live references: `SubtaskGate.pm`, removed with it in 289.2; the walker BACKLOG
  entry, retired at the parent's `j-`. The rest are historical wf files and reports.)

## Implementation Steps
### Branch discipline (all subtask steps)
- Each subtask is created **only when its turn comes**, from the parent branch tip:
  - 289.1 after this parent's `e-` is committed;
  - each later subtask after the previous one is merged back.
- The parent branch takes **no commits** between a subtask's cut and its merge,
  BACKLOG edits included. A finding raised meanwhile is recorded on the subtask's
  branch.
- The merge back is `git merge --ff-only`. If it is refused, rebase the subtask onto
  the parent tip and retry. Never create a merge commit.

### AC ownership — each AC part is fail-first exactly once, in the subtask that owns its site
| AC | 289.1 | 289.2 | 289.3 | 289.4 |
|---|---|---|---|---|
| AC1 linked phase file | — | gate, inference | status view, `WorkflowFiles::list` | `validate` |
| AC2 the check's trees | — | all, in `t/taskpath.t` | — | — |
| AC3 each entry point | — | resolution, gate, `delete` (incl. step E → partial), allocation, inference, `validate` (integrity first), write guard (`tree:broken`), every hook (never 65) | status view, self-link | — |
| AC4 `delete` | — | all cases, **first** | — | — |
| AC5 unreadable/`r--` | — | primitives croak; gate refuses; history check; `record-phase-sets` | status view row + non-zero exit | `validate` violation + exit 1 |
| AC6 ESC names | — | gate, `delete`, the banner | status view text and JSON | `validate`, inference, BACKLOG scan |
| AC7 `-d` gates | — | `delete:461` | — | the D11 sites |
| AC8 one violation | — | — | — | `validate` exactly once |
| AC9 re-hierarchy | all | — | — | — |
| AC12 guard | — | hooks-trap row | — | call-shaped row |

AC3's `validate` case runs in 289.2: that is where the trap and the check land.
Validate's own migration (289.4) re-runs it as a guard.

### Step 1: 289.1 (a–j), the re-hierarchy
- [ ] `/cwf-new-subtask 289 289.1 chore "re-hierarchy the task 1s under a rollup"`
- [ ] The four commits above, in order. The owner runs `update-phase-baseline` on
      this branch; it is not deferred.
- [ ] AC9, including the tree scan showing no FR3 breach, and `validate` `OK`.
- [ ] Merge back (ff-only).

### Step 2: 289.2 (a–j), `delete` first
- [ ] `/cwf-new-subtask 289 289.2 bugfix "task tree rules, resolution, gate and delete"`
- [ ] Fail-first per the 289.2 column, AC4 before anything else.
- [ ] **Before wiring the check into the walker and `list_task_dirs`**: add a guard
      test in `t/taskpath.t` that runs the real `check_task_level` over this
      repository's live tree and requires no breaches. Only then wire it in, in its
      own commit.
      - **Recovery if it misfires anyway**: revert or stash that wiring commit. Edits
        to `.cwf/lib` are not behind the planning-write guard, so this is always
        reachable. A false positive is never "fixed" by renaming directories.
- [ ] Re-check every caller of `validate`, `parse_dirname`, `parse_branch`,
      `list_task_dirs`, `find_children` and `find_base_dir` for the strict rule, the
      check and the resolved root. Also list every catch-all `eval` on a trapped path.
- [ ] AC10 at this tip. Merge back (ff-only).

### Step 3: 289.3 (a–j)
- [ ] `/cwf-new-subtask 289 289.3 bugfix "status view onto the walker"`
- [ ] Fail-first per the 289.3 column. AC10 at this tip. Merge back (ff-only).

### Step 4: 289.4 (a–j)
- [ ] `/cwf-new-subtask 289 289.4 bugfix "validation and remaining walker sites"`
- [ ] Fail-first per the 289.4 column. AC10 at this tip. Merge back (ff-only).

### Step 5: Parent `f-` (integration)
- [ ] **Confirm nothing changed since 289.4's record**: `git diff --quiet
      <289.4 merged tip> HEAD -- .cwf` exits 0. The branch discipline makes this the
      expected result. Then cite 289.4's AC10 and AC11 records rather than repeating
      them.
- [ ] Only if that diff is non-empty, repeat the **AC10 setup** at the parent tip:
  - make one scratch `git clone` under `<scratch>/task-289/ac10/`;
  - run `workflow-manager status` (text and `--format=json`) and `cwf-manage
    validate --verbose`;
  - run `git checkout <289.1 tip> -- .cwf`, then the same three commands again;
  - only `.cwf/` differs between the runs. If `validate` hashes a changed file
    outside `.cwf/`, swap it too and name it;
  - no worktree is used, and nothing is committed in the clone.
- [ ] `prove -r t/` and `cwf-manage validate` green on the parent tip (the parent's own
      green line).
- [ ] **A difference is fixed forward**: create `/cwf-new-subtask 289 289.5 bugfix "…"`,
      which the gate then waits on, and return here once it is merged. A Finished
      subtask is never reopened, and the parent is never patched directly.

### Step 6: Parent `g-`
- [ ] Walk AC1–AC12 against the subtasks' `g-` records; each AC names its test.

## Code Changes
None in the parent itself; each subtask's `d-` carries its own before and after.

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

## Decomposition Check
Already decomposed into 289.1–289.4 (a-, b-, c-).

## Plan Review — implementation

Plan revision reviewed: `2f0a109585d9dad19619ecb9a84499898a1fb44d`
Run key: `2f0a109585d9-1790778856`

### Security Review

**State**: findings

Summary: the planned hooks-under-broken-tree test enumerates only hooks registered in settings.json, which omits the opt-in planning write guard (off in this repo) — the one PreToolUse hook with a deny posture — and asserting only "not exit 65" still passes a hook that dies with 255 and fails open

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/implementation/2f0a109585d9-1790778856/security.md`

### Best-Practice Review

**State**: no findings

### Improvements Review

**State**: findings

Summary: the parent's integration step re-runs the frozen-tree byte comparison, timings and full suite on a .cwf/ identical to the last subtask's already-recorded run (ff-only, no parent commits between), so it could verify the .cwf/ is unchanged and cite that record instead

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/implementation/2f0a109585d9-1790778856/improvements.md`

### Robustness Review

**State**: findings

Summary: no guard or recovery if the new broken-tree check misfires on this repository mid-289.2 — every walking helper would exit 65 and the write guard would deny wf edits, locking the subtask out, with the banner's git-mv fix wrong for a false positive

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/implementation/2f0a109585d9-1790778856/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan routes delete/gate/banner diagnostics through TaskPath's private _diag_path without making it public, while cwf-apply-artefacts already carries a drifted copy of it; and it claims cwf-set-status records per-phase skip reasons, but that helper only accepts a file and a status

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/implementation/2f0a109585d9-1790778856/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–4 ran as planned in order; Step 5's fix-forward rule added 289.5 after the
parent f- review.

## Lessons Learned
See j-retrospective.md § Key Learnings.
