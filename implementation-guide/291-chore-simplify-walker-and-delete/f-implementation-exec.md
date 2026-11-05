# simplify walker and delete - Implementation Execution
**Task**: 291 (chore)

## Task Reference
- **Tracker ID**: internal-291
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/291-simplify-walker-and-delete
- **Template Version**: 2.2
- **Review Anchor**: b34696fb9321f339a8365d50d26357609ecf3f87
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

Four steps, per d's steps table. The running net production SLOC was measured after each step from the Baseline Commit (d5d37561) to the working tree. The counter is a scratch script at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-291/sloc-tree.pl`. It counts `.cwf/lib` and `.cwf/scripts` only and excludes comments, POD and blank lines.

| Step | Planned running | Measured running |
|---|---|---|
| 1 delete | −100 | **−96** (past the −80 stop threshold, so the work continued) |
| 2 walker | −105 | **−115** |
| 3 lint row | −97 | **−105** |
| 4 docs/hashes | −97 | **−105** |
| review fixes | — | **−96** |

Final per-file figures, after the review fixes: Common.pm +3, TaskPath.pm −61, PerlConventions.pm +10, delete −48. Workflow.pm and Consistency.pm each swap one line for one line, so they show 0.

## Step Results

### Step 1: delete (D2, D3, D4)
- **Planned**: `capture_git` gains `stderr => 'merge'`. Delete's `_verify_target`, `check_realpath_contained`, `render_problems`, Call 1, `kept_message` and the `remove_tree` step E are replaced by the git-status content check and an unlink/rmdir step E. `delete_blockers` and DeleteSwap are removed, and the containment test is rewritten.
- **Actual**: done as planned.
  - HEAD is read once through `capture_git`, and a failed read refuses. Step A reuses it, and step A's backtick is gone.
  - Every git call in the content check refuses through `git_failed`.
  - The unused `$detached` flag (read only by `kept_message`) is removed.
  - `t/common.t`: the croak case now uses `tee`, and a positive `merge` case is added.
  - `t/task-workflow-delete-containment.t` is rewritten to TC-6 and TC-8 to TC-18. The unchanged cases are kept: symlinked, unreadable and missing target, and the 289.5 TC-1a/1c handlers.
- **Deviations**:
  - **The content check sits after check 9, not before it.** D2 placed it after check 8, before check 9. In that position it pre-empted merged-suite TC-9: a missing branch-tip object makes `git status` fail first, so the case gets a different refusal. TC-19 requires the merged suite to stay unchanged. Check 9 only reads, so running the content check after it changes nothing else: it is still before every change.
  - **One refusal message for every content refusal.** b-FR4 asks for the remove-by-hand advice when the layout is undeterminable. Every content refusal now ends "Nothing was changed. Remove what is listed by hand, then rerun." That covers the undeterminable case, where every file is listed, and the TC-18 rerun case, with no conditional.
  - `Validate::Workflow` uses `qr/\A\d/` (the same regex as today's `/^\d/`), not `qr/\A\d.*\z/s`. The two are equivalent; this one is the shorter spelling of the original.
  - The removed `write-protected subdirectory` test covered the deleted `remove_tree` path. That content is now refused rather than removed (b-NFR3: tests of deleted code are deleted).

### Step 2: walker (D1)
- **Planned**: `include` (a Regexp, default every name) replaces `select`. `_list_dir` is inlined into `read_task_level`. `$TASK_DIRNAME_RE` is hoisted as one `qr` that `parse_dirname` matches with. The two callers and `_task_walk` are ported.
- **Actual**: done as planned.
  - The `exclude` comment is at the `include` argument doc.
  - Consistency's now-unused `parse_dirname` import is removed.
  - `t/taskpath.t`: the walker cases are ported. TC-W8 (a `select` callback dying) is deleted with `select`. New cases cover TC-1/TC-2 (include and default), TC-3 (a string include, and `select` as an unknown key) and TC-4 (parse_dirname and include agree, including a trailing newline and a Unicode digit).
- **Deviations**: none.

### Step 3: lint row (D5)
- **Planned**: row `task_tree_second_listing`, applying to `CWF/TaskPath.pm` alone, with pattern `qr/\bopendir\b.*\bopendir\b/s`.
- **Actual**: done as planned. It is written as an exempt-all-but-TaskPath row ("row 8b"). The `t/validate-perl-conventions.t` cases cover TC-21 and TC-22, a second opendir in another file, and the live tree.
- **Deviations**: none.

### Step 4: docs, hashes, verification
- **Actual**:
  - `docs/conventions/perl.md`: Workflow's `include`, the walker contract and row 8b.
  - `.claude/skills/cwf-delete-task/SKILL.md`: the new refusal case, and exit-2 text with no `remove_tree`.
  - The BACKLOG entry "Repoint task-workflow.d/delete at CWF::Common::path_contained" is retired to CHANGELOG under Task 291, with a note, via `backlog-manager retire`.
  - `script-hashes.json`: 6 entries refreshed (Common, TaskPath, Consistency, PerlConventions, Workflow, delete). Per-file pre-refresh check: `git log d5d37561..HEAD -- <the 6 paths>` is empty, so the only change is this task's working tree.
  - `delete` is restored to its recorded 0500 after an in-place move needed write access.
  - `prove -r t/`: PASS, 147 files, 2972 tests.
  - `cwf-manage validate`: OK.
- **Deviations**: none.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (net SLOC −105 < 0; final confirmation in g)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable): no c-phase (chore)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review Fixes Applied
Every finding was advisory. All were applied after the round, so g's reviewers see the result. The changes:
- **delete**:
  - HEAD is read with `symbolic-ref -q` and compared with `refs/heads/<branch>` (robustness 3). A tag named like the branch no longer hides HEAD, and a new test covers it.
  - The remedy now names an action for each record kind: remove an untracked or ignored entry, restore or commit a changed one, check out the task branch for a tracked one (robustness 1).
  - The status-failure message carries git's first output line through `diag_path` (robustness 2).
  - An undeterminable phase set is named in the refusal (misalignment 1).
  - Step E uses `removed_or_partial` instead of a ternary with side effects (best-practice 3).
- **Common.pm**: the stderr values are checked with a `%CAPTURE_GIT_STDERR` hash lookup (best-practice 1).
- **Workflow.pm and taskpath.t**: `qr/\A\d/a` (best-practice 2).
- **Row 8b**: its residuals are stated (misalignment 2).
- **perl.md**: the stale `select` sentence is fixed and the duplicate paragraph dropped (improvements 1).
- **TaskPath.pm**: the duplicate header claim is cut to a pointer (improvements 2).
- **SKILL.md**: matches the new remedy.

Afterwards: hashes refreshed (5 files), `prove -r t/` PASS (147 files, 2973 tests), `cwf-manage validate` OK, net −96.

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/291-chore-simplify-walker-and-delete/changeset-reviews/implementation-exec/b34696fb9321-1790983958/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/291-chore-simplify-walker-and-delete/changeset-reviews/implementation-exec/b34696fb9321-1790983958/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/291-chore-simplify-walker-and-delete/changeset-reviews/implementation-exec/b34696fb9321-1790983958/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/291-chore-simplify-walker-and-delete/changeset-reviews/implementation-exec/b34696fb9321-1790983958/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four d-steps landed with tests green and validate OK. Net production SLOC is **−96** against the Baseline Commit after the review fixes (target −80, strict requirement < 0). The two plan deviations (the content check's position, and one refusal message) are recorded under Step 1.

## Lessons Learned
- Moving a check within an ordered refusal pipeline needs the tests that pin that order listed in the plan; the check-8 placement collided with merged-suite TC-9.
- Fixes applied after the review round are seen by no reviewer; say so in the record.
