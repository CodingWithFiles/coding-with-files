# Adopter-visible release fixes - Retrospective
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-04
- **Review Anchor**: 153836a7d7c461e76f59028ddeb0ef25b67e0818

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: All five fixes as planned. One gate item (the version stamp) was re-recorded
  in BACKLOG, as the plan intended.
- **Outcome**: Success. Every fix has a test that failed on the baseline, except TC-1.4,
  which already held. The full suite passes and validate is OK.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 293` on 2026-10-04 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | -0.25 |
| b Requirements | 0.5 | 0.1 | -0.4 |
| c Design | 0.5 | 0.1 | -0.4 |
| d Implementation plan | 0.5 | 0.1 | -0.4 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 2 | 0.4 | -1.6 |
| g Testing | 1 | 0.1 | -0.9 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.1 (open) | -0.15 |
| Unattributed | – | 0.0 | – |
| Total | 5.5 | 0.9 | -4.6 |

- **Variance**: About 6× under the estimate. The estimate was in human hours. Active hours
  count only attended time, and the reviewers and the suite ran unattended.

### Scope Changes
- **Additions**:
  - TC-2.11/2.12 and the unreadable-root handling. The full suite showed that the note could
    crash validate (exit 13).
  - A manual re-review of the post-review fix delta, at the owner's request.
- **Removals**: none. TC-5.6 is a code-read rather than an executed test (the plan allowed this).
- **Impact**: about one extra fix-and-review cycle.

### Quality Metrics
- **Test Coverage**: every new branch has a case, except two:
  - the advisory note's stderr arm, because no current callee raises that error;
  - TC-5.6.
- **Defect Rate**:
  - The full suite found 1 defect after review: the exit-13 crash.
  - The re-review found 2: the advisory rethrow could lose the integrity report, and
    TC-2.12 could pass when validate crashed.
- **Performance**: not measured. The suite wall time was unchanged.

## What Went Well
- Plan review moved the next-step logic into code, reusing `TaskLayout::next_phase`, before
  anything was written. That avoided a second source of the phase order.
- Test-first against the baseline module showed exactly which cases were real defects.
- The full suite caught the unsearchable-root crash, which no plan reviewer foresaw.
- The re-review earned its cost: it found a real regression introduced by a review fix.
  Narrowing the `eval` to `trap_unreadable` made validate fail closed and lose its report.

## What Could Be Improved
- Review fixes went into f-'s own checkpoint, after its round, so nothing reviewed them.
  The f- record wrongly said g- would cover them.
- A review fix (best-practice: "don't swallow errors") conflicted with an invariant
  ("an advisory never changes validate's outcome"). Nobody checked the fix against the
  invariant it touched. The sibling phase-baseline block already showed the pattern that
  satisfies both.
- The manual re-review had no proper route, and the hooks misfiled its reports (BACKLOG).

## Key Learnings
### Technical Insights
- In `_validate_tree`, an advisory block must use the phase-baseline pattern:
  `rethrow_if_broken`, otherwise a stderr line. Never a bare rethrow, never a silent
  catch-all.
- A test that only asserts one wrong output is absent also passes on a crash. Assert that
  validate completes.

### Process Learnings
- After applying an exec round's fixes, review the fix delta before the checkpoint. The
  following phase's anchor never covers it.
- Before applying a review fix, check it against the comment or invariant it edits.

### Risk Mitigation Strategies
- Golden-output tests were insulated by pinning the config key to the shipped default.
  The gate's behaviour stays the same and no note is printed.

## Recommendations
### Process Improvements
- Re-run the exec round over the post-fix tree before the checkpoint, or provide a code-owned
  follow-up round (BACKLOG: "A follow-up review round has no route").

### Tool and Technique Recommendations
- Rebuilding the reviewed tree is a cheap way to get an exact fix delta: apply the round's
  changeset artefact to its anchor, then diff against the checkpoint.

### Future Work
- "Preserved-evidence gate: replace the task-number cutover with a CwF version stamp" (High).
- "A follow-up review round has no route: hooks file it under the live phase marker" (Medium).

## Code review that did not happen
None waived, deferred or halted. The f- fix delta, unreviewed at g-, was reviewed by hand
(see g- § Review coverage gap).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-04
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: a–e in this directory. Exec records: f-, g-.
- Review reports: `plan-reviews/`, `changeset-reviews/`.
- Checkpoints: `checkpoints/bugfix/293-adopter-visible-release-fixes`.
