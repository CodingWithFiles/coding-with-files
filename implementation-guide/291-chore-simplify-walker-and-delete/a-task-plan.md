# simplify walker and delete - Plan
**Task**: 291 (chore)

## Task Reference
- **Tracker ID**: internal-291
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/291-simplify-walker-and-delete
- **Baseline Commit**: d5d375612ba360572bc68dec8f9c8e8cd51b753e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
simplify walker and delete

**Why (intent):** Task 289 was meant to leave CwF with one task-tree walker, and Task 290 with one error handler. Between them they added +329 net production SLOC, and 289 left a second walker behind: the dotfile `_list_dir` pass in `delete_blockers`. About 110 lines of delete's hand-rolled safety code repeat checks that git and the OS already make. Nothing weighed the cost of a refactor against what it bought, so code that grew still went through. This task removes the excess.

**Explicit request:** "open it as one task a new task, and make sure a net reduction is a strict requirement". It has three deliverables. Each is as agreed, and amended by the owner's decisions of 2026-10-02 (below).
1. **Only one walker**, with options for quirks. `walk_task_tree` takes a basename **include regex** covering basename selection. Depth, parent number and the like stay separate concerns. It replaces the `select` coderef and `_list_dir`'s `dotfiles` option.
   - The owner dropped the **exclude regex**: no caller has an honest use for it. A comment at `include` says it could be added if one appears.
2. **Delete's safety checks**, replaced by much less code. The checks being replaced are `delete_blockers`, `_verify_target` (run twice), `render_problems`, `kept_message`, the step-E branches and the DeleteSwap shim. In their place:
   - a `git status` pre-check that refuses on any output **except untracked wf phase files**
   - git checkout removing the tracked files
   - `rmdir`
   - a refusal when the directory holds files that would survive
3. **A lint** that flags any second walker, i.e. a directory listing outside the one walker.

**STRICT REQUIREMENT, for this task only:** this task's net production SLOC, from the Baseline Commit to the task's final commit, must be **negative**. Zero or positive fails the task. It is measured with a scratch script and recorded in g-testing-exec.md. It is an acceptance criterion, **not** a new CwF feature.

**Owner decisions (2026-10-02):**
- The earlier "deliverable 4", a net-SLOC helper and closure gate, is **removed**: "i meant for the SLOC check to be a requirement **for this task only**, not an ongoing thing."
- Untracked files do not refuse the delete when they are wf phase files.
- `exclude` is dropped, with a comment left at `include`.

## Success Criteria
- [ ] **Net production SLOC < 0**, measured from the Baseline Commit to the final commit over production code. Production code is `.cwf/lib` and `.cwf/scripts`, excluding tests, comments, POD and blank lines. Target is −80 or lower (see Original Estimate). **Hard pass/fail.**
- [ ] The task tree has exactly one directory-listing walker, and the lint fails on a second one.
- [ ] Delete removes a task whose directory holds only its tracked files and/or its untracked wf phase files. It refuses, changing nothing, when the directory holds anything else git reports: modified, ignored or other untracked entries, dot-names, symlinks, or an unreadable directory.
- [ ] `prove -r t/` and `cwf-manage validate` pass.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: n/a · d Implementation plan: 0.5 h
- e Testing plan: 0.4 h · f Implementation: 1.5 h · g Testing: 0.7 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.2 h
**Complexity**: Medium
**Dependencies**: git (`status --porcelain -z --ignored`), core Perl

**Expected net production SLOC** (stated up front, per [[feedback-juice-worth-squeeze]]):

| Item | Estimate |
|---|---|
| Delete safety code removed | about −120 |
| Delete replacement (pre-check, unlink and rmdir) | about +25 |
| Walker: `include` replacing `select` and `dotfiles`, `_list_dir` inlined | about −5 |
| Lint | about +8 |
| **Net** | **about −90** |

If the running net goes above −80, implementation stops and asks the owner.

## Major Milestones
1. **Delete simplified**: the old safety code is gone, the git-based check replaces it, and the tests are rewritten to match.
2. **One walker**: `include` in, `select`/`dotfiles` out, callers migrated.
3. **Lint**: a second listing in the walker module fails validate. The measured net is below zero.

## Risk Assessment
### High Priority Risks
- **The git pre-check misses something `delete_blockers` caught**, such as an unreadable directory or a symlink.
  - **Mitigation**: already verified by experiment. Git lists symlinks and dotfiles as `??`. An unreadable directory gives a stderr warning and exit 0, so any stderr refuses. The test suite keeps one case for each of these classes.

### Medium Priority Risks
- **Walker callers depend on `select` seeing the full path**, not just the basename.
  - **Mitigation**: those callers filter the returned nodes instead. Audit every caller in requirements.
- **Existing delete tests assert the old messages and the swap behaviour.**
  - **Mitigation**: TOCTOU swap is out of scope for single-developer CwF ([[project-cwf-single-developer-scope]]). Swap tests and the shim are deleted, not ported.

## Dependencies
- Tasks 289 and 290 are merged at the baseline (`d5d37561`).

## Constraints
- Core Perl only, `use utf8;`. Never bypass hooks. Changes to hashed scripts go through the normal hash update.
- Every review finding is weighed against its SLOC cost. A guard is added only when no existing tool (git, the OS, a helper) already answers it.

## Open Decisions
- What counts as "a wf phase file" for the delete allowance? Resolve it in requirements and design, from the task's own recorded phase set rather than a guess.
- What exactly does the lint detect (resolved in requirements as: row 8 unchanged, plus a single listing site in `CWF::TaskPath`)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Two signals are triggered. The owner explicitly asked for **one task**, so it is not decomposed. The SLOC requirement is also judged over the whole task, and the lint's added lines are paid for by the delete removal.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All success criteria met. Net production SLOC −96 (target −80, strict < 0). 1.1 active hours against 4.2 estimated.

## Lessons Learned
Stating the expected SLOC and a stop threshold up front kept the refactor measured at every step.
