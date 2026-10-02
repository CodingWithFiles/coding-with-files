# re-hierarchy the task 1s under a rollup - Implementation Plan
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Template Version**: 2.1
- **Review Anchor**: 0cf09eda0f3245f19f440a77f3454076cf505a58
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Carry out `b-` FR1–FR7: move the three task 1s under a new, closed `1-chore-rollup`,
in commits `validate` passes after each one.

## Workflow
No code. Four commits on this branch, each checked with `cwf-manage validate`.

## Departure from the parent plan (commit order)
Parent `d-` (289.1 section) and D9 create the rollup first, in its own commit, before
the move. This plan creates it **last**, after the move and the header edits. Two
facts, both checked in a scratch clone of `0cf09eda`, force the change:
- **An open rollup fails `validate` on this branch.** While any rollup phase is
  active, the consistency check (`.cwf/lib/CWF/Validate/Consistency.pm`) reports its `**Branch**: chore/1-rollup` against the
  checked-out branch as a violation. So the rollup must be closed in the commit that
  adds it, or AC6 fails.
- **The rollup cannot be closed before the move.** Its a- is written by
  `/cwf-task-plan 1`, and before the move "1" names four tasks.

The move therefore goes into a bare `1-chore-rollup/` directory created with `mkdir`.
In the clone, `validate` was `OK` after each of the three commits below, and
`context-manager hierarchy 1` resolved uniquely to the bare directory.

## Task-stack handling (checked in the clone)
`task-workflow create` refuses a top-level task unless the task stack is empty
(exit 4; this branch's stack is `289`, `289.1`). And the write that ends the rollup
must find it on top of the stack (`TaskStack::end_guard`). So, for commit 3 only:
1. `task-stack clear`, then create the rollup;
2. `task-stack push 1`, so the ending write is allowed; that write pops it;
3. `task-stack sync`, which rebuilds `289`, `289.1` from the branch.

The stack helper prints "out of step with HEAD" warnings between steps 1 and 3; they
are expected. Never edit `.cwf/task-stack` by hand.

**If any step of commit 3 refuses:** remove the rollup's 7 phase files **by path**,
never the directory (it holds the tasks moved in commits 1 and 2). Then check that
`git status` shows nothing under `1-chore-rollup/` except the committed
subdirectories, run `task-stack sync` and `validate`, stop and report.

## Files to Modify
### Primary Changes
- `implementation-guide/1-feature-cig-commands-implementation/` →
  `implementation-guide/1-chore-rollup/1.1-feature-cig-commands-implementation/`
- `implementation-guide/1-bugfix-cig-command-permissions/` →
  `implementation-guide/1-chore-rollup/1.2-bugfix-cig-command-permissions/`
- `implementation-guide/1-chore-documentation-updates-project-status/` →
  `implementation-guide/1-chore-rollup/1.3-chore-documentation-updates-project-status/`
- Line 2 of each moved `a-plan.md`: `**Task**: 1 (<type>)` →
  `**Task**: 1.1 (feature)`, `1.2 (bugfix)`, `1.3 (chore)`. These are the only fields
  edited (the trial showed `validate` needs no other; FR2's fallback applies if the
  real run disagrees).
- New `implementation-guide/1-chore-rollup/{a,b,d,e,f,g,j}-*.md`, from the chore
  template set.

### Supporting Changes
- `implementation-guide/phase-baseline.json`: refreshed by the owner (commit 4).
- The tree scan: `<scratch>/task-289.1/tree-check.pl`, a copy of the planning script
  `<scratch>/task-289/tree-check.pl`, extended with the rule it lacks, a task-shaped
  name failing the strict rule. Both patterns are parent D1's, word for word:
  task-shaped (`is_task_shaped`) `\A\d+(?:\.\d+)*-\w+-.+\z`; strict
  `\A[1-9][0-9]*(?:\.[1-9][0-9]*)*-[a-z]+-.+\z`. It keeps its own `opendir` walk
  rather than `walk_task_tree`, deliberately: the walker never passes links to its
  callback, and the symlink rule needs them. Its source and output go in `f-` (AC1). `<scratch>` is `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files`.

No `.cwf/` or `.claude/` file changes, so no hash-manifest change.

## Implementation Steps
### Step 1 (f-): Move — commit 1, renames only
- [ ] `mkdir implementation-guide/1-chore-rollup`
- [ ] `git mv` the three directories to their new paths.
- [ ] `git status`: exactly 10 renames staged, nothing else.
- [ ] Commit: "Task 289.1: move the task 1s under 1-chore-rollup (renames only)".
- [ ] `validate`: `OK`. Expected extra lines: 3 `no-templates` (1.1, 1.2, 1.3) and
      5 baseline entries withheld (FR7).

### Step 2 (f-): Headers — commit 2
- [ ] Edit line 2 of the three `a-plan.md` files, with the Edit tool.
- [ ] `git diff --numstat`: three files, `1 1` each.
- [ ] Commit: "Task 289.1: renumber the moved tasks' **Task** headers".
- [ ] `validate`: `OK`, same lines as Step 1.
- [ ] **FR2 fallback trigger:** if `validate` after Step 1 or Step 2 is not `OK` with
      exactly the expected lines, the further field edits it needs go into this
      commit and are listed in `f-`. Never into commit 1 (AC2: renames only).

### Step 3 (f-): Rollup — commit 3
- [ ] `task-stack clear`
- [ ] `task-workflow create --task-type=chore --task-num=1 --description=rollup`
      (prints `Branch: chore/1-rollup`; that branch is never checked out).
- [ ] `task-stack push 1`
- [ ] `cwf-set-status` each of b, d, e, f, g, j to `Skipped` (absolute paths). a-
      stays open, so the rollup has not ended yet.
- [ ] `/cwf-task-plan 1`: a- says the rollup exists because Task 289 makes duplicate
      top-level numbers a broken tree, names the three moves, and says the other
      phases are skipped because it holds no work of its own.
- [ ] Stage the rollup's 7 files by path, then the skill's
      `cwf-checkpoint-commit 1 a '…'`. It sets a- `Finished` (ending the rollup and
      popping it) and commits the whole index. It writes no anchor into b-, which is
      terminal.
- [ ] `task-stack sync`; `task-stack list` shows `289`, `289.1`.
- [ ] `validate`: `OK`, same lines as Step 1, and nothing for `1-chore-rollup`.

### Step 4 (f-): Tree scan
- [ ] Write and run the extended scan. It reports nothing. Record source and output
      in `f-`. **Any hit: stop and report** before Step 5, since the refresh would
      bake the broken tree into the baseline.

### Step 5 (g-): Owner refresh — commit 4
- [ ] `validate --verbose` shows no warning outside FR5's expected set. Anything
      else: stop and report; do not ask for the refresh.
- [ ] **Stop.** Ask the owner to run `cwf-manage update-phase-baseline` on this
      branch (TTY-guarded, human-only). Do not continue until they have.
- [ ] Output: 5 drops and 3 adds, matching FR5. **Anything else: do not commit.**
      Restore with `git checkout -- implementation-guide/phase-baseline.json` and
      report the difference to the owner.
- [ ] Commit `phase-baseline.json`.
- [ ] Plain `validate`: `OK`, 10 baselined, nothing stale.

### Step 6 (g-): Remaining checks
- [ ] AC2–AC4 and AC6 (`prove -r t/` at the tip), as `e-` lays out.
- [ ] Re-run the tree scan at the tip (AC1 on the final tree).

### Step 7 (j-): Merge back
- [ ] ff-only merge into the parent branch; rebase if refused, never a merge commit.

## Test Coverage
No code, so no new tests. `prove -r t/` guards the tests that scan the live tree
(AC6). The checks are in `e-testing-plan.md`.

## Validation Criteria
`b-` AC1–AC6, checked in `g-`.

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

Plan revision reviewed: `fbe0e64bd7b595bb295bc739de859ff7cb56f5f0`
Run key: `fbe0e64bd7b5-1790795268`

### Security Review

**State**: no findings

Summary: renames, header edits and helper-driven rollup creation add no attack surface; the scratch tree scan walks the tree with readdir and runs no shell, and the baseline refresh stays owner-gated and checked against the expected set

### Best-Practice Review

**State**: no findings

Summary: re-hierarchy plan has no code beyond two tree-scan regexes, which follow the Perl regex guidance (\A/\z anchors, non-capturing groups, ASCII classes); Go and Postgres sources do not apply

### Improvements Review

**State**: no findings

Summary: the re-hierarchy plan already uses the fewest steps the existing stack guards, template copier and renames-only history rule allow; no simpler named alternative holds up

### Robustness Review

**State**: findings

Summary: a partial failure while creating the rollup leaves an open, uncommitted rollup that fails validate, and the obvious clean-up would delete the moved tasks; no stop rule if the owner's baseline refresh or the tree scan gives an unexpected result

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/implementation/fbe0e64bd7b5-1790795268/robustness.md`

### Misalignment Review

**State**: findings

Summary: the tree scan's loose "task-shaped" pattern is wider than the parent design's is_task_shaped rule, so the AC1 scan does not check the same rule Task 289 will ship; the scan also keeps a hand-written directory walker without saying why it does not use walk_task_tree (advisory)

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/implementation/fbe0e64bd7b5-1790795268/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
