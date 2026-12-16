# Git-native sealed review change management - Retrospective
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-16

## Executive Summary
- **Duration**: 5.0 active hours against 15.5 estimated (see Time and Effort).
- **Scope**: as planned. Each range from commit to commit has a review seal or a waiver seal. Closure reads only the seals. The record-time rules that seals replace are deleted. One planned item was dropped at f- on the owner's call: the plan-phase waiver.
- **Outcome**: success. Code outside phase files and tests: +1,390/−5,926 (45 files). Whole branch: +8,295/−15,274. Task 323's archive, solving the same problem, grew +23,420/−6,149 and never closed.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 324` on 2026-12-16 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 1.5 | 0.3 | −1.2 |
| c Design | 2 | 0.5 | −1.5 |
| d Implementation plan | 1 | 0.4 | −0.6 |
| e Testing plan | 1 | 0.0 | −1.0 |
| f Implementation | 6 | 3.5 | −2.5 |
| g Testing | 2 | 0.3 | −1.7 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 1.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 15.5 | 5.0 | −10.5 |

- **Variance**: every phase came in under its estimate. The estimate allowed for 323's churn, but most of 324 was deleting code, and the model was settled before b- began. The a-/e- zeros mean those phases were short enough that the measure rounds them to nothing.

### Scope Changes
- **Additions**: none to the model. At g-, the owner agreed a general verification shim for owner answers (tap-to-waive), recorded as a High-priority backlog entry rather than added to this task.
- **Removals**: the plan-phase waiver (d- item 4), on the owner's decision at f-.
- **Impact**: none on the closure model. The removed waiver means plan phases rely on review rounds alone.

### Quality Metrics
- **Test Coverage**: 190 test files, 3,863 tests, all passing. Of e-'s cases, TC-15 is only partly covered and TC-17 has no test (recorded in g-).
- **Defect Rate**: the rounds found 48 issues, all fixed and recorded as `applied`: b- 15, c- 12, d- 10, f- 11. g- found 3, all in tests written at g- and all fixed. Slice D's search for dead code looked only at subs, so g- removed eleven unused constants it had missed.
- **Performance**: n/a.

### Overrides
- **Size `over`** (expected 4,500 edit-lines, measured 7,208): f- needed three fix rounds on slice A, and slice D's deletions came on top. The measurement also starts from a stale anchor, so the figure includes earlier work. Correctness was put ahead of the size target.
- **Two owner waivers at f-**. Both are reported under Step 6a, below.

### Code review that did not happen (Step 6a)
- **58b7c4f9**: the owner waived d574675f..904fa45b, 15 files, +116/−70. These were the fixes after f-'s round-3 seal, at the round limit. g-'s three rounds read the same files and found nothing in them, so the waiver still looks right.
- **a1cc0d82**: the owner waived 58b7c4f9..895ff4fd, 31 files, +16/−8,803. This was slice D, almost all deletion, and over the review cap. The waiver still looks right: g-'s grep for removed names found only what slice D's search had missed, and nothing that was broken.
- No phase was closed by the agent at the round limit (`AGENT-CLOSED`). No round has unverified or absent flags.
- f-'s last round recorded 11 `applied` flags. The fixes for those were committed before the waiver 58b7c4f9, so they fall in the range it covers.
- Two waivers in a task of this size is not a sign of routine waiving. One came from the round limit and one from a deletion over the cap.

## What Went Well
- The owner stated the model in one sentence before b- began: every range has a review or a waiver, and an empty range needs neither. Each plan review then checked the plan against that sentence, and complexity stayed down.
- f- removed far more than it added (+1,390/−5,926 outside phase files and tests).
- f- ran slice A (seals and closure) before slice D (the deletions), so the deletions were made against closure code that already worked.
- Task 324's own f- closed through real owner waivers, which tested FR5/FR8 live.

## What Could Be Improved
- Slice D searched only for unused subs, so unused constants survived until g-. A deletion pass should also search constants, exported names and hash entries.
- g- found that five e- cases had no test (TC-18, 25, 27, 33, 36). e- should map each case to a test file when it is written.
- `--measure` still starts from an anchor that v2.2 no longer writes, which made the size figure misleading.

## Key Learnings
### Technical Insights
- Git commits are the record. A seal that names its start and end commits replaces a parallel record format and every rule that kept it consistent.
- Untracked work under review now blocks closure. This changes e- TC-27, which g- records.

### Process Learnings
- **The 323 archive.** 323's task plan was re-scoped twice:
  - first to sealed records with chosen assurance levels (2727248d);
  - then to plan the parent fully before its subtasks (df62d88e).

  It split into 323.1 (records) and 323.2 (assurance levels). Every phase of 323.2 needed all three rounds, and each round's findings led to more mechanism: signing levels, weakening waivers, `OwnerDialog` question grammar, key-format tables.
- **Why 323 could not record a verified waiver.** The waiver depended on the assurance-level machinery and on the question dialog, which were still under review in the same task. So the waiver could not be recorded until that machinery was finished.
- **When 323's plan should have changed.** At the 12-11 re-scope, when subtasks first appeared for what is one record. The signal was three rounds of findings in every 323.2 phase, each fixed by adding mechanism. A finding that keeps adding mechanism means the plan needs a step back, not another fix.
- **What 324 did instead.** It started from the owner's one-sentence model, used git's own signing as the assurance, and had no subtasks.

### Risk Mitigation Strategies
- **Complexity creep (Risk 1)**: held by checking each plan against the one-sentence model.
- **In-flight tasks (Risk 2)**: v2.1 readers are kept, so tasks in sibling installs, all on v2.1, still close.
- **Placeholder files (Risk 5)**: closure compares commits, so sandbox placeholders never read as work.

## Recommendations
### Process Improvements
- A deletion slice should search for every kind of name: subs, constants, exports, hash entries, docs.
- e- should name the test file for each case.

### Tool and Technique Recommendations
- When a phase reaches a third round in which every finding adds mechanism, step back and re-check the plan against the stated model before fixing.

### Future Work
- Verifiable owner answers to fixed questions (tap-to-waive): already in the backlog, High priority.
- `--measure` should start from the tip seal instead of the retired anchor.
- The `cwf-testing-exec` skill's anchor gotcha is stale (owner patch).
- Tests for TC-15 and TC-17.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-16
**Sign-off**: Claude Opus 5.5, for the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Per-phase commits: `bugfix/324-git-native-sealed-review-change-management-checkpoints`.
- Review rounds: `changeset-reviews/` and `plan-reviews/` under this task directory.
- The 323 archive: `refs/archive/323-*`.
