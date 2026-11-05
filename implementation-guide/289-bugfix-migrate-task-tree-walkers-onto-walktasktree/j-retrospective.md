# migrate task-tree walkers onto walk_task_tree - Retrospective
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-02
- **Review Anchor**: 8e3d5efe656850925cd5ceec17503f76b1028d5f

## Executive Summary
- **Duration**: see Time and Effort.
- **Scope**: planned as one task with three subtasks; widened at planning to a strict
  tree rule (misnumbered or duplicate numbers stop every walk), which added the
  re-hierarchy subtask 289.1. 289.5 was added after the parent f- review.
- **Outcome**: all success criteria met. Every task-tree walker goes through
  `walk_task_tree`; the subtask-gate fail-open, the status-view ELOOP/crash and the raw
  name printing are closed. Valid-tree output is byte-identical to 289.1.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289` on 2026-10-02 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.1 | −0.2 |
| b Requirements | 0.5 | 0.4 | −0.1 |
| c Design | 0.5 | 0.3 | −0.2 |
| d Implementation plan | 0.3 | 0.2 | −0.1 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 0.2 | 0.4 | +0.2 |
| g Testing | 0.3 | 0.1 | −0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 5.5 | – |
| Total | 2.6 | 6.8 (includes an open phase) | +4.2 |

- **Variance**: the parent phases came in under their estimates (1.5 h attributed).
  The 5.5 h unattributed is time not tied to a parent phase checkpoint; the subtasks
  measure 0.8 + 1.6 + 1.4 + 1.2 + 0.8 = 5.8 h on their own. f- ran over because the
  window was over the cap and was reviewed by hand in two chunks, then re-halted after
  289.5.

### Scope Changes
- **Additions**:
  - Strict tree rule and 289.1 re-hierarchy (owner, at planning).
  - 289.5: the parent f- review's items 2–9 (owner ruling; item 1 intended).
  - Retired "validate does not flag a misnumbered subtask directory": 289.2's tree
    check stops on it, which is stronger than the violation it asked for.
- **Removals**: none. Unfixed review findings went to BACKLOG (`f61c587b`).
- **Impact**: five subtasks instead of three; no subtask returned to design.

### Quality Metrics
- **Test Coverage**: every AC part has a named passing case, fail-first in its owning
  subtask. Suite 146 files / 2961 tests.
- **Defect Rate**: none found at parent g-. The parent f- review found nine items in
  code the subtask reviews had passed.
- **Performance**: status view within 4% of 289.1 (noise band); `validate` 4.3 s vs
  5.0 s.
- **Size**: net SLOC +329 (+273 to 289.4, +56 in 289.5) against a consolidation goal.

## What Went Well
- Subtasks ff-merged cleanly; the parent branch took no commits between a cut and its
  merge.
- The AC10 byte-identical comparison against 289.1 caught nothing because there was
  nothing to catch, and was cheap to re-run at the parent tip once scripted.
- Running the re-hierarchy first meant the strict rule never killed this repository's
  own commands mid-task.

## What Could Be Improved
- **Net SLOC went up for a consolidation task.** About −78 came from removing walkers
  and about +351 from new behaviour, of which about +102 is the same
  unreadable-directory classification idiom repeated at about ten callers. The design
  pushed classification onto every caller and no review lens flagged it, because each
  diff only shows one site.
- **The parent window was over the review cap** (3222, then 3397 production lines). Five
  subtasks' code arrives at the parent as one window. The hand split worked, but cost a
  round and a re-halt.
- **Subtask reviews missed what the parent review found.** Items 2–9 sat across
  subtask boundaries (the same idiom anchored differently in different sites).
- **Permission drift on every branch checkout** (`record-phase-sets`, `delete`,
  `backlog-manager` back at 0700). Clamped each time; three tests copy `.cwf/` and
  inherit it.

## Key Learnings
### Technical Insights
- An API that reports by croaking with a string prefix makes every caller a
  classifier. A wrapper (or a typed exception) owned by the walker's module would
  have kept each site to its own policy.
- Classifying by a prefix found anywhere in an error lets a filesystem name relabel
  the error; anchor at the start.

### Process Learnings
- Measure net SLOC at the parent f-, not only per subtask: the per-subtask deltas each
  looked reasonable.
- A parent whose code lands only through subtasks will exceed the review cap; plan the
  parent review split up front rather than discovering it at the halt.

### Risk Mitigation Strategies
- "Changing resolution breaks the workflow mid-task" did not occur: test-first fixtures
  and the full suite before each checkpoint held.
- "The die kills every command until fixed": the banner names each offending directory
  and the rename; 289.1 ran first.

## Recommendations
### Process Improvements
- For a consolidation task, set a net SLOC target in a- and check it at each subtask's
  f-, so growth is seen per subtask rather than summed at the end.
- In d- of a parent with subtasks, state how the parent f- window will be reviewed if
  it exceeds the cap.

### Tool and Technique Recommendations
- Keep the AC10 comparison script pattern (scratch clone, two `.cwf/` trees, byte
  compare, fix-security clamp) for behaviour-preserving refactors.

### Future Work
- BACKLOG "One unreadable-directory handler in TaskPath, not one per caller"
  (`3ed5a306`): the main improvement from this task; its target is to bring net SLOC
  down.
- The unfixed f- review findings recorded in `f61c587b` and by 289.5.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-02
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Subtask squashes on this branch: `c4c8dea5` (289.1), `027edc58` (289.2), `5e7508ae`
  (289.3), `af11a6a1` (289.4), `1bb967c0` (289.5).
- Parent f- review reports: `changeset-reviews/implementation-exec/`.
- Parent checkpoints: preserved on the checkpoints branch.
