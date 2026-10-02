# re-hierarchy the task 1s under a rollup - Requirements
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for re-hierarchy the task 1s under a rollup.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
Parent contract: Task 289 FR3, FR9 and AC9
(`implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/b-requirements-plan.md`),
and D9 (`implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/c-design-plan.md`).
These requirements refine that contract; one stated departure is in FR4.

### Core Features
- **FR1 — Placement.** The three task-1 directories become the children of one new
  top-level task, numbered 1.1, 1.2 and 1.3 in chronological order. Each keeps its
  type and slug:
  - **1.1**: `1-feature-cig-commands-implementation`
    → `1-chore-rollup/1.1-feature-cig-commands-implementation`
  - **1.2**: `1-bugfix-cig-command-permissions`
    → `1-chore-rollup/1.2-bugfix-cig-command-permissions`
  - **1.3**: `1-chore-documentation-updates-project-status`
    → `1-chore-rollup/1.3-chore-documentation-updates-project-status`
- **FR2 — Contents untouched, except the recorded number.** All 10 tracked files
  under the three directories are byte-identical after the move, with one
  exception. Line 2 of each `a-plan.md`, the recorded-type header
  `**Task**: 1 (<type>)`, becomes `**Task**: 1.1 (feature)`, `1.2 (bugfix)` or
  `1.3 (chore)` (owner decision, 2026-09-30).
  - **Why this one edit**: `CWF::TaskLayout::_recorded_type` (`TaskLayout.pm:654-664`)
    sets a header aside when its number is not the directory's number. It does so
    silently for a subtask, because `validate`'s count is top-level only. Task 289's
    broken-tree banner names this field as part of the fix and cites this rollup as
    the worked example.
  - **Fallback**: if `validate` needs any further field changed, the change is made
    in the same separate commit and listed in `f-`.
- **FR3 — History survives.** For each of the 10 moved files, `git log --follow`
  reaches the commit that first added it. The move is one commit holding only
  renames; the header edits (FR2) follow in their own commit.
- **FR4 — The rollup explains itself and is closed.** `1-chore-rollup/` is a normal
  chore task made from the template pool. Its a- says why it exists (duplicate
  top-level numbers are a broken tree under Task 289) and names the three moves.
  - Every phase file is terminal: a- Finished, the rest Skipped.
  - **Departure from parent D9**, which has a- and j- Finished: j- is Skipped,
    because the rollup has no work of its own to reflect on, and a Finished j-
    holding template text would claim a retrospective that never happened.
- **FR5 — Live records follow, and nothing else is suppressed.** Every record read
  at run time that is keyed on the old paths names the new ones afterwards. There
  are two:
  - the line-2 headers (FR2);
  - `implementation-guide/phase-baseline.json`, refreshed by the owner with
    `cwf-manage update-phase-baseline` (human-only).

  The refresh rebuilds the whole baseline from the warnings live at that moment. So
  before it is run, `validate --verbose` must show no warning outside the expected
  set, and the refresh's result must be exactly:
  - the three `no-templates` entries **re-keyed** from `1-…` to
    `1-chore-rollup/1.1-…`, `1.2-…` and `1.3-…`;
  - the two `off-set` entries (`f-rollout.md` in the bugfix, `g-maintenance.md` in
    the chore) **dropped**, because off-set files are not reported for subtasks (a
    pre-existing gap, now a BACKLOG entry);
  - no other entry added or removed.

  Historical documents mentioning the old paths are left as they are.
- **FR6 — The tree is valid.** Afterwards the task tree passes every tree rule in
  parent FR3.
- **FR7 — The in-between state is expected.** Between the move and the owner's
  refresh, `validate` prints stale-baseline lines and the unsuppressed warnings, and
  still exits `OK`, because the baseline never changes the exit status. Nobody edits
  `phase-baseline.json` by hand. The subtask stops at `g-` until the owner has run the
  refresh.

### User Stories
- **As the** owner **I want** the task 1s grouped under one numbered parent **so that**
  the tree obeys the strict numbering rule without losing their order or history.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: no code changes.

### Usability (NFR2)
- A reader of `/cwf-status` sees `1-chore-rollup` with its three children, and the
  rollup's a- says why it exists.

### Maintainability (NFR3)
- Covered by FR3 (renames alone in one commit).

### Security (NFR4)
- No `.cwf/` or `.claude/` change, so no hash-manifest change. The baseline change is
  exactly FR5's expected diff. It adds no new suppression, and SECURITY lines can
  never be baselined.

### Reliability (NFR5)
- Covered by AC6.

## Constraints
- No commit to the parent branch while this subtask is open.
- The rollup's workflow files are written through the CwF helpers and skills, not
  by hand.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: high-risk components needing isolation? No.
- [ ] **Independence**: separable parts? No.

## Acceptance Criteria
- [ ] **AC1 (FR1, FR6)**: the three directories exist at the new paths and the old
      paths are gone. A tree scan applying parent FR3's rules finds no breach. The
      rules are: no two sibling task directories share a number; every number
      extends its parent's by one level; no task-shaped symlink; no task-shaped name
      failing the strict rule. The scan's source and its output are recorded in
      `f-`.
- [ ] **AC2 (FR2, FR3)**: `git diff --stat -M` of the move commit shows 10 renames at
      100% similarity and nothing else. The header commit changes exactly three
      lines, one per `a-plan.md`.
- [ ] **AC3 (FR3)**: `git log --follow --diff-filter=A` on each of the 10 moved files
      names the commit that first added it at its old path. The 10 results are
      recorded in `g-`.
- [ ] **AC4 (FR4, NFR2)**: `workflow-manager status 1 --workflow` shows every rollup
      phase terminal. `/cwf-status` lists `1-chore-rollup` with 1.1, 1.2 and 1.3,
      all at 100%. The rollup's a- names the three moves.
- [ ] **AC5 (FR5)**:
      - before the refresh, `validate --verbose` shows no warning outside the
        expected set;
      - the refresh prints exactly 5 drops and 3 adds, matching FR5;
      - plain `validate` reports 10 baselined warnings, down from 12 (the two
        dropped off-set entries);
      - no stale entry is reported.
- [ ] **AC6 (NFR5)**: `cwf-manage validate` is `OK` after every commit of this
      subtask, and `prove -r t/` passes at its tip.

## Plan Review — requirements

Plan revision reviewed: `60316995d90341d94e4c4e2812c524deaf721b76`
Run key: `60316995d903-1790793470`

### Security Review

**State**: findings

Summary: update-phase-baseline rebuilds the whole baseline from current warnings, so the refresh can silently absorb new warnings; acceptance must pin the diff to the five re-keyed entries

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/requirements/60316995d903-1790793470/security.md`

### Best-Practice Review

**State**: no findings

### Improvements Review

**State**: findings

Summary: the baseline refresh drops two off-set entries rather than re-keying them, so the "only re-keys paths" claim overstates it; a few requirements restate each other and the rollup content list goes beyond what its acceptance check verifies

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/requirements/60316995d903-1790793470/improvements.md`

### Robustness Review

**State**: findings

Summary: the owner's baseline refresh rebuilds from every live warning, so it can suppress more than the five moved entries and the acceptance check would not notice; no fallback if validate needs field edits after all; history check covers 3 of the 10 moved files; tree check depends on an unrecorded scratch script

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/requirements/60316995d903-1790793470/robustness.md`

### Misalignment Review

**State**: findings

Summary: leaving the moved tasks' line-2 recorded-type headers at number 1 makes them unusable under the Task-286 check and contradicts the parent banner's fix recipe; rollup j- status and the tree-rule set also drift from the parent design

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.1-chore-re-hierarchy-the-task-1s-under-a-rollup/plan-reviews/requirements/60316995d903-1790793470/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
