# validation and remaining walker sites - Implementation Execution
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.2
- **Review Anchor**: 159e05dcd0987147aaab8b8df2a45395df4fe324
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
Ten steps, nine commits (Step 10 is the close and commits nothing of its own). Each
step ended with `prove -r t/` green and `cwf-manage validate` OK; each hashed file
was refreshed in its own step's commit, and each edited script's recorded mode kept.

| Step | Commit | Subject |
|---|---|---|
| 1 | `3a1bf25c` | guards: AC11 literals, `format_output` literals, builders moved |
| 2 | `00e4313d` | `resolve_task_root`, `report_label` |
| 3 | `d7633980` | `Validate::Workflow` on one walk |
| 4 | `0b0c7e45` | `Validate::Consistency` on the walker; `cwf-manage` trap removed |
| 5 | `72144f6a` | the `-d` pre-gates |
| 6 | `de2b3916` | task inference |
| 7 | `9eb0d9cc` | the BACKLOG title lookup |
| 8 | `4e62a692` | `cwf-checkpoint-commit` |
| 9 | `c53e7834` | `PerlConventions` row 8, `perl.md` |

## Step Results

### Step 1: Guards
- **Planned**: move `repo_with`/`validate_repo` into `CWFTest::Fixtures`; AC11
  literals at the library and command layers over `build_valid` trees; `format_output`
  literals.
- **Actual**: as planned. The trees and the observer live in a new
  `t/lib/CWFTest/ValidateTree.pm`, shared by `t/validate-walker.t` and the one-off
  capture (`<scratch>/task-289.4/capture-golden.pl`), as 289.3's `StatusTree` is.
  Six trees: `valid`, `junk` (TC-V3's `9x-junk/9x.1-y`), `missing-status` (depth 1
  and 2), `invalid-status` (depth 1 and 2), `off-set`, `recorded`. Captured once
  into `t/data/validate-walker/golden.json`; never re-captured.
- **Deviations**:
  - `install_cwf($repo)` is a third helper beside the two moved ones, so a
    `StatusTree` repo can take a `.cwf/` copy too.
  - The observer replaces a carp's ` at <file> line N.` with ` at <SRC>.`: a
    `compare` carp in the `junk` tree carries `Workflow.pm`'s line number, which
    moves with every edit.
  - The command layer copies the working tree's `.cwf/`, so it is red mid-step
    whenever a hashed file is edited and not yet refreshed (an integrity
    violation in the copy). Seen once in Step 1's first full run; each step's
    in-commit refresh clears it.

### Step 2: `resolve_task_root` and `report_label`
- **Planned**: export the resolver; move `_label` to `TaskLayout::report_label`.
- **Actual**: as planned. **Red**: `t/taskpath.t` and `t/tasklayout.t` fail at the
  import ("not exported") on the unchanged lib (run with the lib stashed).
- **Deviations**: none.

### Step 3: `Validate::Workflow` on one walk
- **Planned**: one walk, two passes, the root via the resolver; TC-5 fail-first;
  TC-8 guards; re-point `t/taskpath.t:1231`.
- **Actual**: `_walk` returns the nodes or the root's one violation; pass 1 over
  depth-1 nodes, then the collected unreadable violations, then pass 2. An unreadable
  depth-1 directory enters `{dirs}` and `{unchecked}` from `on_unreadable`. **Red**:
  TC-5 (a top-level `a-task-plan.md` linked to a file with Status `Bogus` was
  reported). The `:1231` guard now drives `_walk`. AC11 literals unchanged.
- **Deviations**: TC-8's `r--` root was planned as a guard and is fail-first: today
  `off_set_scan->{listed}` is 1 for an `r--` root (its `readdir` works) while the
  walk reports the root unreadable. It is now 0, as S2 specifies.

### Step 4: `Validate::Consistency` on the walker
- **Planned**: one walk, silent on unreadable, clamped violations; delete
  `cwf-manage`'s trap; rewrite TC-20/21; AC1, AC2, AC5 and the pairing.
- **Actual**: as planned. `_build_node` takes the walker node and reads `files`;
  `file` is `report_label` (`**Task**`) or the task path plus `/` (branch,
  completeness); `**Task**` values `clamp_name`, branches `clamp_task_path`,
  withheld as `(withheld)`. **Red**: TC-6, TC-7/7d (every unreadable directory
  reported twice, CONSISTENCY and WORKFLOW), TC-7b (twice), TC-9 (raw ESC,
  absolute paths). TC-5c green (guard). `t/taskpath.t:1221-1224` deleted; `:1226`
  re-pointed at Consistency's walk call.
- **Deviations**:
  - Consistency has no POD, so the pairing is recorded in its header comment
    only (S3 said header and POD).
  - TC-7c (under `8x-junk/`) was green before: Consistency never walked
    `8x-junk`. It stays as the planned assertion.

### Step 5: The `-d` pre-gates
- **Planned**: `PhaseSetHistory:111/167`, `compare`, `record-phase-sets:74`.
- **Actual**: as planned. **Red**: TC-12/12b (`no-task-base` and
  `git-unavailable` under a `000` or `r--` ancestor), TC-13 (`compare`: the
  "missing" carp, and an `r--` task directory answered `determined => 1` with every
  file absent), TC-14 (exit 1 "no implementation-guide directory found"). Guards
  TC-12c and TC-14b green throughout.
- **Deviations**:
  - TC-13 uses one directory per case: `compare`'s carp is once per directory,
    so a second case on the same path would be silenced by design.
  - `t/tasklayout.t`'s NFR1 counter counted `opendir` **attempts**; with open-first
    an absent directory is attempted, not listed. It now counts successful opens,
    which is the listing NFR1 means.
  - `record-phase-sets` first took the croak's first line with `split /\n/`,
    which `PerlConventions` row 5 rejects; it is a match.
  - The stash used to show the red reset `record-phase-sets` to 0700; restored
    to its recorded 0500 in the same step.

### Step 6: Task inference
- **Planned**: `list_md_files` in `_infer_workflow_step`; `lstat` mtime scan; one
  shared warning; output clamps.
- **Actual**: as planned. The warning reads "[CWF] TaskContextInference: cannot read
  task directory <diag>: Permission denied; it is left out of inference". **Red**:
  TC-15 (raw ESC), TC-16 (a link's target dated the task), TC-17 (no warning at
  all). Step 1's `format_output` literals unchanged.
- **Deviations**: none. Note: the second pass of `_infer_workflow_step` now breaks
  an mtime tie by name order (the listing is sorted), not `readdir` order.

### Step 7: The BACKLOG title lookup
- **Planned**: `resolve_num` plus `is_supported_type`; delete the two helpers;
  rewrite TC-AC5c; fix three comments.
- **Actual**: as planned. **Red**: TC-AC5c (exit 1 "multiple directories match",
  raw ESC), TC-18 ("cannot read <path>/" rather than the tree), TC-18b (raw ESC
  in the quoted title). `load_config` is no longer imported.
- **Deviations**:
  - TC-AC8d asserted the old refusal (`derived title 'foo:bar' …`). The refusal
    now names the directory clamped (S7), and a name with `:` fails the clamp, so
    it reads `the title derived from implementation-guide/(withheld)/ …`.
  - A fourth stale comment, `t/backlog-bootstrap-changelog.t:23-27` on the
    removed type cache, was removed.

### Step 8: `cwf-checkpoint-commit`
- **Planned**: `phase_files` lists first through `list_md_files`; `next_wf_file`
  lists before `resolve`; TC-19 to TC-19d.
- **Actual**: as planned; `of_phase` filters by letter. **Red**: TC-19b (the
  post-commit hook case printed "'f' is not a phase of this task type", the
  robustness review's prediction), TC-19c (raw ESC), TC-19d ("status update
  failed" rather than "found 0").
- **Deviations**:
  - **TC-19 is a guard, not fail-first.** The plan expected "found 0" today. In
    fact resolution refuses a task it cannot read before `phase_files` is
    reached, by number and by task-path alike ("could not be read … cannot
    enumerate tasks", exit 1, nothing written). The pre-commit unreadable branch
    is defensive; its message is the one TC-19b asserts post-commit.
  - TC-19b uses phase `f`: the fixture's `a-` is already Finished, so phase `a`
    had nothing to commit.
  - The premise of TC-19d was that `status_set` writes through a link; it already
    refuses ("Refusing to write through a symlink"). The change is still the
    planned one: the link no longer counts as the phase file.

### Step 9: The walker guard
- **Planned**: row 8, row 6's text, `perl.md`.
- **Actual**: as planned. **Red**: TC-20 (neither call fired). TC-20b/c/d green.
  The header's rule map also gains row 7, which it had never listed, and its
  "THREE of these" count (stale at eight rows) became "Rows 1-8".
- **Deviations**: none.

### Step 10: Close
- **Actual**:
  - `grep` for `_scan_task_dirs`, `_load_supported_types`, `_collect_nodes`,
    `_walk_subtasks` over `.cwf t docs`: no hits.
  - Parent AC10/AC11 (`<scratch>/task-289.4/ac10.pl`, 289.3's with the paths
    changed), this tip against 289.1's `.cwf/` (`c4c8dea5`): every exit 0,
    stdout non-empty and byte-stable over three runs, stdout and stderr
    IDENTICAL for all four commands. Medians (new / old): status text 1.098 /
    1.066 s, `--depth=-1` 1.157 / 1.121 s, JSON 1.153 / 1.130 s, validate
    `--verbose` 4.882 / 5.698 s.
  - `prove -r t/` green (Step 9 run); `cwf-manage validate` OK.

### Review fixes (`4139bfa5`)
Every finding of the round below was applied except two, rejected with reasons in
the reports' Author Responses (`compare` on `read_task_level`; `_shown` against
`PhaseSetHistory::_clamp`). Applied:
- `CWF::TaskPath::unreadable_detail`: one parser for an unreadable croak, at the
  three new sites; it also strips Carp's location under a whitespace path, which the
  three regexes did not.
- `CWF::TaskPath::list_files`: `_get_dir_max_mtime` lists through it instead of a
  hand-written copy of `read_task_level`'s contract. The inference warning now
  reads "[CWF] TaskContextInference: cannot read <diag>: <errno>; it is left out of
  inference" (the croak's detail).
- `Validate::Workflow` gives the off-set and record checks the configured root
  again: Step 3 had passed the resolved one, so under a symlinked
  `implementation-guide/` every task was counted unrecorded instead of skipped as
  `task-dir-symlink`. A new case was red first.
- `record-phase-sets`' trap checks for a broken tree first; Consistency's `select`
  returns `scalar @p`; `perl.md` states each enumerator's own contract; the new
  checkpoint-commit tests capture git in list form and give the post-commit hook
  its path through a file; two BACKLOG items no longer list deleted helpers.
- The preserved reports, staged by `review-report-preserve`, went into `4139bfa5`
  with the fixes; the Author Responses go in with the checkpoint.

`prove -r t/` green and `cwf-manage validate` OK after the fixes.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/implementation-exec/159e05dcd098-1790873069/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/implementation-exec/159e05dcd098-1790873069/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/implementation-exec/159e05dcd098-1790873069/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/implementation-exec/159e05dcd098-1790873069/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/changeset-reviews/implementation-exec/159e05dcd098-1790873069/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as planned in nine commits plus one of review fixes; every b- AC has a
passing case. Deviations are recorded per step above; none changes a requirement.

## Lessons Learned
A stash used for a red run resets a recorded mode; restore it after the pop. Count
successful opens, not attempts, when asserting no extra directory reads.
