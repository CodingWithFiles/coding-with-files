# simplify walker and delete - Testing Plan
**Task**: 291 (chore)

## Task Reference
- **Tracker ID**: internal-291
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/291-simplify-walker-and-delete
- **Template Version**: 2.1
- **Review Anchor**: b34696fb9321f339a8365d50d26357609ecf3f87

## Goal
Define test strategy and validation approach for simplify walker and delete.

## Test Strategy
### Test Levels
- **Unit**:
  - walker and listers: `t/taskpath.t`
  - `capture_git` merge: `t/common.t`
  - the new row: `t/validate-perl-conventions.t`
- **Integration**: delete end to end in temp git repos.
  - `t/task-workflow-delete-containment.t` is rewritten.
  - The merged and stack suites are unchanged.
- **System**:
  - `cwf-manage validate` on this repo, with output identical to the baseline.
  - The scratch SLOC counter, Baseline Commit to the final tree, below zero.

### Test Coverage Targets
- One case per requirement branch below. No coverage percentage: there is no core-Perl coverage tool.
- **Regression**: the existing walker-caller, merged and stack tests pass **unchanged**. Tests that only exercised deleted code are deleted, not ported (b-NFR3).

## Test Cases
### Functional Test Cases

**Walker (FR1–FR3, D1): `t/taskpath.t`**
- **TC-1**: include limits descent.
  - **Given**: a tree containing `1-a-x/`, `junk/` and `1-a-x/1.1-a-y/`.
  - **When**: walked with `include => $TASK_DIRNAME_RE`.
  - **Then**: the nodes are `1-a-x` and `1-a-x/1.1-a-y`; `junk` is neither yielded nor entered.
- **TC-2**: the default walks every non-dot name.
  - **Given**: `junk/` and `.hidden/`.
  - **When**: walked with no `include`.
  - **Then**: `junk` is yielded and `.hidden` is not.
- **TC-3**: bad options croak, naming the key. Two cases: `include => 'str'` and `select => sub {1}` (now an unknown key).
- **TC-4**: `parse_dirname` and `include => $TASK_DIRNAME_RE` agree on a name set that includes a trailing newline and a Unicode digit.
- **TC-5**: the caller ports are identical. The existing Workflow, Consistency, enumerate and status tests pass unchanged, including the unreadable and dot-entry cases.

**Delete (FR4–FR8, D2–D4): `t/task-workflow-delete-containment.t`**

Each refusal case asserts exit 1, the named path, and that the branches, HEAD, stack and every file are unchanged.

- **TC-6**: a committed task is deleted.
  - **Given**: HEAD is on the task branch, and the wf files and `plan-reviews/x/r.md` are committed.
  - **When**: delete runs.
  - **Then**: exit 0, the directory and both branches are gone, and the stack is popped.
- **TC-7**: a task with no commits is deleted: untracked phase files only, with HEAD on the task branch or on main. Covered by the existing merged TC-1, TC-2 and TC-22.
- **TC-8**: committed task plus one untracked phase file (e.g. `e-testing-plan.md` never committed): deleted.
- **TC-9**: a modified tracked file refuses (` M`).
- **TC-10**: an ignored file refuses (`!!`, via a `.gitignore` entry).
- **TC-11**: an untracked non-phase file directly in the directory (`notes.txt`) refuses, and so does one in a subdirectory (`sub/f`).
- **TC-12**: an untracked dot-name, or a non-phase-named symlink, refuses. One subtest each.
- **TC-13**: an unreadable subdirectory (mode 000) refuses, with git's warning shown through `diag_path`. Skipped when running as root.
- **TC-14**: a control-byte (ESC) filename is rendered escaped, never raw.
- **TC-15**: an undeterminable phase set refuses with the remove-by-hand message.
  - **Given**: a no-commit task whose `a-task-plan.md` is removed and whose type cannot be resolved.
- **TC-16**: when HEAD is not the task branch, a file tracked at HEAD in the task directory refuses (FR5).
- **TC-17**: partial, then rerun.
  - **Given**: an untracked empty subdirectory.
  - **When**: delete runs.
  - **Then**: exit 2 naming the directory with the remove-by-hand advice. The branches are gone and the stack entry is kept. After the subdirectory is removed, a rerun exits 0 and pops the stack.
- **TC-18**: a rerun after the plan file has gone refuses with the remove-by-hand message and does not crash. This pins the accepted limitation in D3.
- **TC-19**: check 8 still wins. The existing merged-suite TC-18, TC-19, TC-22 and TC-24 pass unchanged.

**Common (D4): `t/common.t`**
- **TC-20**: `stderr => 'merge'` captures git's stderr in the output. The "unimplemented disposition" croak case moves to another value.

**Lint (FR9, D5): `t/validate-perl-conventions.t`**
- **TC-21**: a fixture `CWF/TaskPath.pm` with two `opendir`s is flagged `task_tree_second_listing`.
- **TC-22**: fixtures with one `opendir`, or with the second only in a comment, pass.
- **TC-23**: the shipped tree passes. Covered by the existing self-scan.

### Non-Functional Test Cases
- **NFR3 (strict)**: after every d-step, the scratch counter (`<scratch>/sloc.pl`, extended to compare the Baseline Commit with the working tree) is run and recorded in f-implementation-exec.md.
  - After step 1, a figure above −80 stops the work and goes to the owner.
  - The final figure, on a clean tree, is recorded in g. **It must be below zero, otherwise the task fails.**
- **NFR4 security**: TC-12, TC-14 and TC-16.
- **NFR5 reliability**: every refusal case asserts nothing changed. The index stat refresh is excluded.
- **NFR2 usability**: TC-15, TC-17 and TC-18 assert the remedy text.

## Test Environment
### Setup Requirements
- Temp git repos only (`CWFTest::Fixtures::create_git_repo`, `isolate_git`). Never this repo's task tree.
- TC-13 needs non-root execution.

### Automation
- `prove -r t/`, run bare; `PERL5OPT` comes from the settings env.
- `cwf-manage validate` after each checkpoint commit.

## Validation Criteria
- [ ] TC-1–TC-23 pass, and `prove -r t/` is green.
- [ ] `cwf-manage validate` output is unchanged from the baseline (AC1) and OK.
- [ ] Net production SLOC is below zero on the final tree (AC4, strict).
- [ ] No existing walker-caller, merged or stack test is changed; only tests of deleted code are removed.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-23 all pass; one case added in f (tag shadowing HEAD).

## Lessons Learned
None beyond the retrospective's.
