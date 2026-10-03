# simplify walker and delete - Implementation Plan
**Task**: 291 (chore)

## Task Reference
- **Tracker ID**: internal-291
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/291-simplify-walker-and-delete
- **Template Version**: 2.1
- **Review Anchor**: efd4f4b5645bea0865a4ebce07cfcd86d5492b5b
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement simplify walker and delete following the approved design and requirements.

A chore has no c-phase, so design decisions D1–D5 are made here. The owner's decisions of 2026-10-02 are applied (see a-task-plan.md):
- The net-SLOC gate is removed. The SLOC requirement is this task's acceptance criterion only.
- Untracked wf phase files are allowed.
- `exclude` is dropped.

Each place where this plan refines a b-requirement is marked **Refinement**.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Decisions
- **D1 — Single listing point (FR1, FR2, FR9).** `_list_dir` is inlined into `read_task_level`, its only caller once `delete_blockers` is gone. That leaves exactly one `opendir` in `CWF::TaskPath`. The listing keeps skipping `.`, `..` and dot-named entries as today.
  - `walk_task_tree` takes `include` (a `Regexp`, default: every name). It chooses which **subdirectories** are descended into and yielded, matched as given (`$name =~ $include`).
  - A comment there says: "an `exclude` pattern could be added here if an honest use case appears".
  - A node's `files`/`links` are the level's listing, unchanged.
  - Callers:
    - `Validate::Workflow`: `include => qr/\A\d.*\z/s`, identical to today's `/^\d/` on a basename.
    - `Validate::Consistency` and `TaskPath::_task_walk`: `include => $TASK_DIRNAME_RE`. This is the regex `parse_dirname` already uses, hoisted to an `our` as one `qr` object (`/aa`, no `/s`): `parse_dirname` matches against `$TASK_DIRNAME_RE` itself, never a re-spelled copy. Its header comment names the regex as the task-name rule.
  - `select`, `dotfiles` and `_list_dir`'s `$select` argument are deleted. A non-`Regexp` `include` and unknown keys croak. `on_unreadable` is unchanged.
- **D2 — Delete's FR4/FR5 check.** It replaces Call 1 and sits **after check 8, before check 9**, so check 8's containment, no-symlink-below and merged/trunk refusals all run first. `$rel`, `$main_rp` and `@git` are hoisted out of check 8's block for reuse.
  - HEAD is read once through `capture_git` and reused by step A, replacing step A's backtick. A failed read refuses; it is never read as "not the task branch".
  - Every git call here (HEAD, status, `ls-files`) refuses on a non-zero or negative code through delete's existing `git_failed`, as check 8's calls do.
  - No `lstat` of the target. Check 8 already refuses one that is missing (`path_contained`) or symlinked (`$no_link_below`), and `resolve_arg` never resolves a missing directory. A non-directory target shows up as `?? <rel>`, which the parser refuses.
  - `git status --porcelain=v1 -z --ignored --untracked-files=all -- <rel>` runs as `capture_git({chdir => $main_rp, stderr => 'merge', env => {GIT_OPTIONAL_LOCKS => 0}}, @git, …)`.
  - **Allowed names** are `CWF::TaskLayout::resolve($full_path)->{files}` when `determined`, and none otherwise (FR4). Every NUL record must be `?? <rel>/<name>` with `<name>` exactly one of them. No `lstat` of the entry: a phase-named symlink is unlinked, which is harmless (b-FR4 waiver).
  - Anything else refuses before any change, listing each record through `diag_path`: another record shape, the target itself, git's merged stderr, or a non-zero exit. An undeterminable layout adds "remove the task directory by hand".
  - FR5: when HEAD ≠ the task branch, `git ls-files -z -- <rel>` (same `chdir` and `@git`) must be empty.
  - The `GIT_DIR`/`GIT_WORK_TREE`/`GIT_COMMON_DIR` refusal is unchanged (b-NFR4).
- **D3 — Step E.** Step A's `checkout --detach` (when HEAD was the task branch) has already removed the tracked files and the directories it emptied.
  - E `unlink`s each allowed file, **checking each**, then `rmdir`s the directory. ENOENT on either counts as success, which keeps E idempotent.
  - Any other failure is `die_partial` in one message shape: the path, `$!`, and "remove what remains by hand, then rerun". The stack entry is kept, and a rerun reruns D2 (FR7).
  - **Accepted:** step A's checkout removes the tracked `a-task-plan.md`. A rerun can therefore resolve a different (fallback) phase set and refuse files the first run allowed. FR7 permits that refusal, and its message is the same remove-by-hand advice.
  - No re-check, identity check or sweep (b-NFR4, R3).
  - **Refinement of b-FR6**: it names the directory and the error, not each remaining entry.
- **D4 — `capture_git` gains `stderr => 'merge'`** (stderr dup'd onto the captured stdout). The comment beside it states that the option is safe only with a strict, whole-record parser such as D2's. The croak text (Common.pm:396) is updated to list `merge`.
- **D5 — Second-listing row (FR9).** A new row, `task_tree_second_listing`, scoped to `.cwf/lib/CWF/TaskPath.pm` alone. Its pattern is `qr/\bopendir\b.*\bopendir\b/s` over the comment-stripped code. It has no exemption set, and its messages contain no matching form.
  - **Refinement of b-FR9**: this is a row beside row 8, which stays unchanged. The row table is single-pattern-plus-exempt, so a new row is smaller than widening row 8.

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/task-workflow.d/delete`: D2 and D3.
  - Delete `check_realpath_contained`, `_verify_target`, `render_problems`, the Call 1 block, `kept_message`, the old step-E body and the `remove_tree` import. Add `use CWF::TaskLayout ();`.
  - Update the exit-code header (lines 17–18) for E's new partial message, and the check-5 comment (line 210, "Call 1 below names it").
  - `abs_path` stays (used by checks 7 and 8).
- `.cwf/lib/CWF/TaskPath.pm`: D1. Also delete `delete_blockers` and its export, and update the header comment (lines 126–127) and the `DeleteSwap` mention.
- `.cwf/lib/CWF/Common.pm`: D4.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: D5.
- `.cwf/lib/CWF/Validate/Workflow.pm`, `.cwf/lib/CWF/Validate/Consistency.pm`: `select` → `include`.

### Supporting Changes
- `t/taskpath.t`: walker cases ported to `include`; `delete_blockers` cases deleted.
- `t/task-workflow-delete-containment.t`: rewritten to the AC2 git-shape cases.
- `t/lib/CWFTestShim/DeleteSwap.pm`: deleted.
- `t/validate-perl-conventions.t`: AC3 fixture cases.
- `t/common.t` (lines 584–585): the "unimplemented stderr disposition" case moves to another value, and a positive `merge` case is added.
- `.claude/skills/cwf-delete-task/SKILL.md`: the exit-2 description (line 63, "failed `remove_tree`") and the refusal list (untracked non-phase content, undeterminable layout).
- `BACKLOG.md:2293` ("Repoint task-workflow.d/delete at CWF::Common::path_contained"): closed, naming Task 291. `check_realpath_contained` is deleted, and check 8 already uses `path_contained`.
- `docs/conventions/perl.md`: walker contract and the new row.
- `.cwf/security/script-hashes.json`: changed hashes through the hash-update path (`.cwf/docs/conventions/hash-updates.md`).

- **Deletes**: delete_blockers, _verify_target, render_problems, kept_message, check_realpath_contained, _list_dir, DeleteSwap

## Implementation Steps
The running net is measured after every step with the scratch counter, from the Baseline Commit to the working tree, and recorded in f-implementation-exec.md. **b-NFR3: if it is above −80 once step 1 has landed, stop and ask the owner.** Keep `prove -r t/` green at each step.

| Step | Work | Expected Δ | Expected running |
|---|---|---|---|
| 1 | D4 + D2 + D3 delete, `delete_blockers` removed, DeleteSwap and delete tests | −100 | −100 |
| 2 | D1 walker, callers, `t/taskpath.t` | −5 | −105 |
| 3 | D5 row, fixture test | +8 | −97 |
| 4 | Docs, hashes, full `prove -r t/`, `cwf-manage validate` | 0 | −97 |

## Code Changes
### Before (delete, the Call 1 block plus about 110 lines of helpers)
```perl
my @v = _verify_target($full_path);
die_err(...) if @v == 1 && $v[0] eq 'absent';
die_err("cannot delete task $num: ..." . render_problems(@v[1 .. $#v]) ...) if @v != 1;
```
### After
```perl
my $layout  = CWF::TaskLayout::resolve($full_path);
my %phase   = map { $_ => 1 } $layout->{determined} ? @{ $layout->{files} } : ();
my ($out, $rc, $why) = capture_git({ chdir => $main_rp, stderr => 'merge',
                                     env => { GIT_OPTIONAL_LOCKS => 0 } }, @git,
    'status', '--porcelain=v1', '-z', '--ignored', '--untracked-files=all', '--', $rel);
die_err(git_failed('status', $rc, $why) . ' — nothing was changed') if $rc;
for my $r (split /\0/, $out) {
    my ($name) = $r =~ m{\A\?\? \Q$rel\E/([^/]+)\z}s;
    if (defined $name && $phase{$name}) { push @untracked, $name } else { push @bad, $r }
}
```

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

## Plan Review — implementation

Plan revision reviewed: `18f0d19267f087d564d6f9f1aae3b90e44385a69`
Run key: `18f0d19267f0-1790982527`

### Security Review

**State**: no findings

Summary: delete's git-status allowlist is fail-closed and unlinks only direct-child phase names that git reported; leaving TOCTOU and GIT_INDEX_FILE unhandled are owner-recorded out-of-scope decisions

### Best-Practice Review

**State**: no findings

Summary: reworked delete and walker plan follows the Perl regex-anchoring and checked-builtin practices; last round's unchecked-unlink finding is applied

### Improvements Review

**State**: findings

Summary: delete's planned lstat of the task directory is unreachable after check 8, which already refuses a missing or symlinked target, so drop it; the backlog entry asking to repoint check_realpath_contained becomes moot when this task deletes that function and should be closed

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/implementation/18f0d19267f0-1790982527/improvements.md`

### Robustness Review

**State**: findings

Summary: a rerun after a partial delete may refuse files the first run allowed, because the plan file holding the phase-set record is gone by then; the HEAD read and the tracked-file check have no failure handling; a failed unlink gives no next step and a vanished file is not treated as already removed

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/implementation/18f0d19267f0-1790982527/robustness.md`

### Misalignment Review

**State**: findings

Summary: adding capture_git's stderr 'merge' option breaks a t/common.t case that asserts it croaks; the delete skill still describes the removed remove_tree step and lacks the new refusals; the git-failure refusal should reuse delete's existing git_failed helper

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/implementation/18f0d19267f0-1790982527/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four steps landed. One deviation: the content check runs after check 9, not check 8 (see f).

## Lessons Learned
When a plan moves a check within an ordered pipeline, name the existing tests that pin the order.
