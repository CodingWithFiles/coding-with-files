# Stop cancelled tasks blocking task inference - Retrospective
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-20

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: narrowed in b- from cancelled tasks and never-started stubs to cancelled tasks only
- **Outcome**: a cancelled task no longer hides the task in hand from the status line and the
  planning-write guard. Every other stray task still makes inference inconclusive.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 330` on 2026-12-20 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.2 | 0.2 | 0 |
| c Design | 0.2 | 0.1 | -0.1 |
| d Implementation plan | 0.2 | 0.1 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.3 | 0.2 | -0.1 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.1 (still open when measured) | 0 |
| Unattributed | – | 0.0 | – |
| Total | 1.4 | 0.8 | -0.6 |

- **Variance**: every phase came in at or under its estimate. b- took three review rounds
  because its first draft covered more than the owner wanted.

### Scope Changes
- **Additions**: one test case in g-, for a cancelled task whose phase set cannot be determined.
- **Removals**: never-started stubs. The owner wants those to keep giving inconclusive, as a sign
  that something needs attention.
- **Impact**: a smaller change, and no real disagreement hidden.

### Quality Metrics
- **Test Coverage**: every branch of the new predicate and both loops that call it; nine one-line
  breakages were each caught.
- **Defect Rate**: none found in the production change by review or testing. Review found five
  minor points in the tests, four applied.
- **Performance**: inference time +0.6%, against a limit of 10%.

### Overrides
none. One minor review finding was declined in d- (its suggestion was used in f- instead) and one
in f- (a shared test helper that would have saved a few lines). No review was waived, and no phase
was closed at the round limit.

## What Went Well
- Writing the tests first reproduced the bug and showed which cases already behaved correctly.
- Leaving the completion measurements alone kept the gate, the guard and status output unchanged,
  which the comparison over every task here confirmed.
- Breaking the code on purpose was a quick check that each test earns its place.

## What Could Be Improved
- The first b- draft was too broad, and cost a round and an owner question.
- The e- plan set a target of every branch without checking its cases against it.

## Key Learnings
### Technical Insights
- A missing phase file counts as not started, so a part-done task with one missing cannot be
  settled by changing statuses alone. The doc now says so.
- An empty task directory scores as a fresh task in progress, so it makes inference inconclusive.
  That is unchanged, and fits the owner's view that a stray task should show.
- `infer_task_context` catches errors itself, so a test that uses an alarm must call the signals
  directly.

### Process Learnings
- When narrowing a signal, ask the owner which cases must keep firing.

### Risk Mitigation Strategies
- Any doubt about a phase file keeps the task counted, so the guard's refusal is never weakened by
  a file that cannot be read.

## Recommendations
### Process Improvements
- In a testing plan that targets every branch, name the case that covers each one.

### Future Work
- Nothing new. Two matters seen here already have backlog entries: `alignment-resolve` truncating
  the `central-template-pool` entry, and `task-context-inference --verbose` warning when the
  result is inconclusive.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-20
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Per-phase commits: branch `bugfix/330-stop-cancelled-tasks-blocking-task-inference-checkpoints`
- Review rounds: `plan-reviews/` and `changeset-reviews/` in this directory
