# delete-task refuses a task with no commits - Testing Plan
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.2
- **Review Anchor**: 334d66dbcbc331f463fcd8e81c7b77de19770027

## Goal
Show that `.cwf/scripts/command-helpers/task-workflow.d/delete` deletes a task with no
commits and still refuses every merged or undeterminable one (`b-requirements-plan.md`
FR1–FR5, AC1–AC3; `c-design-plan.md` D1–D3; `d-implementation-plan.md` Step 5).

## Test Strategy
### Test Levels
- **System**: each case runs the real helper as a subprocess against a throwaway git
  repository, as `t/task-workflow-delete-stack.t` does. The behaviour under test is
  the helper's decision given a repository state, so there is no lower level worth
  isolating.
- **Regression**: `prove -r t/`, including `t/task-workflow-delete-stack.t` and
  `t/taskstack-hook.t` unedited.

### Test Coverage Targets
- Every FR AC and every case listed in `d-implementation-plan.md` Step 5 has one
  subtest. Each refusal case also asserts **nothing was removed** (directory, task
  branch and, where present, checkpoints branch still exist).

## Test Environment
### Setup Requirements
- New file `t/task-workflow-delete-merged.t`, using `CWFTest::Fixtures`
  (`create_git_repo`, `isolate_git`, `write_file`, `read_file`, `run_cmd`) and
  `File::Temp` with `CLEANUP => 1`; never this repository.
- Fixture (top-level task `7-chore-thing`, branch `chore/7-thing`):
  1. repo on `main` with one commit ("base"); `.gitignore` for the stack files;
  2. `git checkout -b chore/7-thing`;
  3. task directory `implementation-guide/7-chore-thing/` with an `a-task-plan.md`
     carrying `- **Baseline Commit**: <base sha>` — **left untracked** (the
     zero-commit state `task-workflow create` produces);
  4. `.cwf/task-stack` = `7-chore-thing` (Check 10).
  Variants add commits or refs to this state; each is named in its case.
- The helper is run with `cwd` at the repository unless a case says otherwise.

### Automation
- Plain `Test::More`; runs under `prove -r t/`. No CI beyond the existing suite.

## Test Cases
### Functional Test Cases

**FR1 — a task with no commits is deletable** (red against the unmodified helper, AC2)
- **TC-1**: zero commits, branch on main's tip
  - **Given**: the base fixture.
  - **When**: `delete 7`.
  - **Then**: exit 0; directory, branch `chore/7-thing` and stack entry gone.
- **TC-2**: zero commits, main has moved past the branch point
  - **Given**: base fixture, then a further commit on `main` (switch, commit, switch
    back).
  - **When**: `delete 7`.
  - **Then**: as TC-1.

**FR2 / FR4 — a merged task is refused, naming its own commit**
- **TC-3**: fast-forwarded merge, with and without `--force`
  - **Given**: base fixture; task directory committed on the branch ("Task 7:
    Complete task plan phase"); `main` fast-forwarded to it.
  - **When**: `delete 7`, then `delete 7 --force`.
  - **Then**: both exit 1, stderr names `already merged to main (commit <that sha>)`;
    nothing removed.
- **TC-4**: main has moved on past the merged task
  - **Given**: TC-3's state plus a further, unrelated commit on `main`.
  - **When**: `delete 7`.
  - **Then**: exit 1 citing the task's commit, not main's tip; nothing removed.

**FR3 — editable content cannot unlock a merged task**
- **TC-5**: forged baseline
  - **Given**: TC-3's state; `a-task-plan.md`'s Baseline Commit edited to the branch
    tip (uncommitted edit).
  - **When**: `delete 7`.
  - **Then**: exit 1, merged refusal; nothing removed.

**FR5 — cannot tell refuses**
- **TC-6**: baseline missing / malformed
  - **Given**: base fixture with a non-checkpoint commit on the branch that does not
    touch the task dir (so Check 9 runs), and the Baseline Commit line (a) removed,
    (b) set to `xyz`.
  - **Then**: exit 1, "baseline commit not recorded or malformed"; nothing removed.
- **TC-7**: baseline well-formed but unreachable
  - **Given**: as TC-6 with the baseline set to 40 hex digits naming no object.
  - **Then**: exit 1, "not reachable in this repo"; nothing removed.
- **TC-8**: no `refs/heads/main`
  - **Given**: base fixture with `main` renamed to `trunk`.
  - **Then**: exit 1, "cannot determine whether task 7 is merged to main" with an exit
    code; nothing removed.
- **TC-9**: Check 9's read fails
  - **Given**: base fixture with one non-checkpoint commit on the branch; that
    commit's loose object file removed from `.git/objects`.
  - **Then**: exit 1, "cannot list the task branch's commits since its baseline";
    nothing removed. (If removing the object makes an earlier check refuse instead,
    the case still asserts exit 1 and nothing removed, and the exec log records which
    check fired.)

**Reference and path hardening ([Pathspec and ref](c-design-plan.md#pathspec-and-ref))**
- **TC-10**: tag named `main` on an older commit
  - **Given**: TC-3's state plus `git tag main <base sha>`.
  - **Then**: exit 1, merged refusal; nothing removed.
- **TC-11**: tag named after the task branch at its baseline
  - **Given**: base fixture, one non-checkpoint commit on the branch, `git tag
    chore/7-thing <base sha>`.
  - **When**: `delete 7` without `--force`.
  - **Then**: exit 1, "non-checkpoint commit(s) that would be lost"; nothing removed.
- **TC-12**: cwd reached through a symlink
  - **Given**: TC-3's state; a symlink outside the repo pointing at it.
  - **When**: `delete 7` with cwd = the symlink.
  - **Then**: exit 1, merged refusal; nothing removed.
- **TC-13**: task directory outside the repository top
  - **Given**: base fixture, but `implementation-guide` is a symlink to a directory
    outside the repository holding the task directory.
  - **Then**: exit 1, "task directory is not inside the repository"; nothing removed.

### Non-Functional Test Cases
- **Usability (NFR2)**: every refusal above asserts its message text, so a user sees
  the reason.
- **Security (NFR4)**: TC-5, TC-10, TC-11, TC-12, TC-13.
- **Reliability (NFR5)**: TC-6–TC-9; every refusal asserts nothing removed.
- **Performance (NFR1)**: not tested; measured at design (~0.01 s).

## Validation Criteria
- [ ] TC-1 and TC-2 fail against the unmodified helper, and the failure is recorded
  (AC2).
- [ ] TC-1–TC-13 pass after the change.
- [ ] `prove -r t/` green, `t/task-workflow-delete-stack.t` unedited (AC3).
- [ ] `cwf-manage validate` OK after the hash refresh.

## Decomposition Check
No signals triggered (one test file, one helper).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-13 executed and pass; the file grew to 25 cases (`g-testing-exec.md`).

## Lessons Learned
Cases named after fail-opens found in review have no red of their own when the
failing code was never committed; the plan should say how such regressions are
evidenced.
