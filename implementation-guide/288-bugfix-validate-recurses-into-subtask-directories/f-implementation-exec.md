# validate recurses into subtask directories - Implementation Execution
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.2
- **Review Anchor**: c6482013b4d845d2180a2f3c64408f7ea06e6a80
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
Steps 1–5 of `d-implementation-plan.md`, all executed tests-first.

## Step Results

### Step 1: Setup
- **Actual**: `docs/conventions/perl.md` has no manifest entry; the five `.cwf/lib`
  modules do. Baseline `cwf-manage validate --verbose` captured to
  `<scratch>/task-288/validate-before.txt` before any source edit.

### Step 2: Walker (AC8–AC11)
- **Actual**: TC-W1–W8 added to `t/taskpath.t`; red first (`Undefined subroutine
  &CWF::TaskPath::walk_task_tree`). `walk_task_tree`, `_read_level` and `_descend`
  added and exported; the three enumerator comments updated; the header carries the
  read-only caveat. Green, with the permission and symlink cases run, not skipped.

### Step 3: Workflow (AC1–AC6, AC12, AC13)
- **Fail-first evidence** (pre-fix `Workflow.pm`, `t/validate-workflow.t`): red —
  TC-V1, TC-V3, TC-V4 (every Readable assertion), TC-V8 (all five root cases,
  including the symlinked valid root, whose subtask went unchecked), TC-V9, TC-V10,
  TC-V11, TC-V12's `file` and `fix`. Green before the fix (guards) — TC-V2, TC-V5,
  TC-V6, TC-V7, TC-V4's `off_set_scan()` snapshot, TC-V12's `actual`.
- **Actual**: root gate is `lstat`/`ENOENT`; `opendir` failure skips the loop, not
  the walk; `_walk_subtasks` does the one trapped walk (symlinked root: `abs_path`
  then `stat`); `_unreadable` carries Consistency's wording; header comments updated.
- TC-S1 added to `t/cwf-manage-phase-set-history.t`: an unsearchable root exits 1,
  prints `[WORKFLOW] implementation-guide/` with `**Readable**`, and the `[SECURITY]`
  line for a tampered module still prints.

### Step 3a: Status clamp (AC14; FR7)
- **Actual**: TC-C1 in `t/tasklayout.t` red first, then `clamp_status_value` added
  and exported. `_label` and the new `_check_file($abs, $rel_dir, $file)` signature
  in place; both callers pass a `rel_dir`. The existing suffix asserts
  (`t/validate-workflow.t:116,129`) needed no change.

### Step 3b: Tie-breaks (AC15; FR8)
- **Fail-first evidence**: TC-I1, TC-I2 and TC-I4 red within one process — the ten
  calls returned more than one `top` (`9` and `7`), so no `PERL_HASH_SEED`
  variation was needed. TC-I3 (guard) green before and after.
- **Actual**: recency sort gains `mtime` then `version_compare`, then the
  `score > 0` filter, then the kept top-5 cap; progress sort gains
  `version_compare`; `version_compare` added to the `:11` import.

### Step 4: Conventions text
- **Actual**: `PerlConventions.pm` row 6 `expected`/`fix` name `walk_task_tree`;
  `perl.md` § Directory enumeration names it, carries the read-only caveat, and
  records that Workflow's subtask walk passes `/^\d/` as `select`.

### Step 5: Hashes and validation
- **Actual**: `sha256` refreshed for `TaskPath.pm`, `Validate/Workflow.pm`,
  `Validate/PerlConventions.pm`, `TaskLayout.pm`, `TaskContextInference.pm`; no
  `permissions` key added. `prove -r t/`: 141 files, 2873 tests, PASS.
  `cwf-manage validate --verbose`: `OK`, and **byte-identical** to the baseline
  (FR4 lines unchanged; AC7). The five real subtasks under 275 and 283 are now
  Status-checked and clean.

### Deviations
- **TC-V4 placeholder**: `e-` still says `(unprintable task directory)` for a
  subtask name failing the clamp; the test asserts `(unprintable task path) [1/1.3]/`,
  which is what `c-` D5/D6 specify. `e-` wording is stale, not the code.
- **TC-V10 fixture names**: `1.1-bugfix-a\e`, not `1.1-a\e` — the latter does not
  parse (`parse_dirname` needs `num-type-slug`), so it could not carry `[1/1.1]`.
- **TC-C1 status set**: `CWF::TaskState` keeps its map in a lexical with no
  accessor, so the test takes `load_config`'s `status-values` (the same loader
  TaskState uses) plus the default names, each filtered through
  `status_is_valid` — a stale list fails rather than passing vacuously.
- **TC-I2/TC-I4**: 10 calls, not 20 (the `d-` floor). Five tied tasks rather than
  two, so a hash-ordered pass is at most one-in-five per call. The file's 13 s wall
  time is pre-existing (12 s at HEAD), not from these cases.
- **`t/validate-workflow.t`** gains `use utf8;` so the em dash in the Consistency
  wording matches.
- TC-S1 was not run against pre-fix code end to end (the fixture copies the live
  `.cwf/`); its failure cases are covered red at unit level by TC-V8.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (walker migration stays in
      BACKLOG by owner decision; the three retirements happen at `j-`)

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/changeset-reviews/implementation-exec/c6482013b4d8-1790665871/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/changeset-reviews/implementation-exec/c6482013b4d8-1790665871/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/changeset-reviews/implementation-exec/c6482013b4d8-1790665871/improvements.md`

### Robustness Review

**State**: no findings

### Misalignment Review

**State**: findings

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/changeset-reviews/implementation-exec/c6482013b4d8-1790665871/misalignment.md`

## Review Dispositions
Applied after the round (the round reviewed the pre-fix changeset):
- **Security 1** (a phase file name ending in `\n` passes `_is_workflow_file`'s `$`
  and reached `file`/`fix` unclamped): applied. `_label` now clamps the file part
  with `clamp_name`, placeholder `(unprintable file name)`; TC-V10a added.
- **Security 2** (a symlinked root is resolved while the walker promises
  containment): applied as documentation. `perl.md` states containment holds below
  the start only, and resolving a linked start is a read-only caller's decision.
- **Best-practice 1** (`qw(… a\ b …)` splits, so TC-V4's guard missed the 0000
  directory): applied; the list is quoted strings.
- **Best-practice 2** (unchecked `chdir`/`utime`/`chmod` in new test code): applied.
- **Best-practice 3** (unknown option keys accepted silently): applied;
  `walk_task_tree` croaks naming them; TC-W7 asserts it.
- **Improvements 1 / Misalignment 2** (`_touch` duplicates `write_file`): applied;
  `_touch` is a one-line wrapper over `CWFTest::Fixtures::write_file`.
- **Improvements 2** (`tree` could be `write_file`): rejected. `write_file` writes
  `:raw`, and TC-V11 writes wide characters (misalignment reached the same view).
- **Misalignment 1** (unreadable-violation text hand-copied from Consistency, with a
  different label shape): deferred, recorded on the walker-migration BACKLOG entry
  (subtask 3). Two copies is below the Rule of Three, and Consistency moving onto
  the walker is where one builder belongs.
- Robustness advisories (an unreadable phase file reads as "missing Status"; a 0400
  root keeps `listed=1`): pre-existing or intended by FR4; no change.

After the fixes, the five affected test files pass and `cwf-manage validate
--verbose` is still byte-identical to the baseline. Refreshed `sha256` for
`TaskPath.pm` and `Validate/Workflow.pm`.

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`walk_task_tree` shipped, with Workflow as its first caller. Subtasks are now
Status-checked. Unreadable directories are `WORKFLOW` violations at every depth, the
root included. Violation labels and Status values are clamped, and recency/progress
ties are deterministic. All AC tests pass. `validate` on this repository is unchanged.

## Lessons Learned
- Fixes applied after the review round changed production code that no lens re-read.
- Allowlists guarding output anchor with `\z`; `$` lets a trailing newline through.
