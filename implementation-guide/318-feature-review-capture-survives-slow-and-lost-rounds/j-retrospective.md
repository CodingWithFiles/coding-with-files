# review capture survives slow and lost rounds - Retrospective
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-08
- **Review Anchor**: 17e7bdca4f39ff5802032a0aa86a4c910ecd68b1

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned. The marker-expiry entry and the ten folded entries were done
  and retired (eleven in all); the near neighbours stayed out.
- **Outcome**: a ledgered reviewer belongs to its run however long it runs; a late
  report is held beside its run and taken in only by `--refresh`; one round's verdict
  or summary is no longer read as another's. Closure verdicts on Tasks 310–317 are
  unchanged (AC3).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 318` on 2026-12-08 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 1 | 0.2 | −0.8 |
| c Design | 1.5 | 0.4 | −1.1 |
| d Implementation plan | 1 | 0.2 | −0.8 |
| e Testing plan | 0.75 | 0.0 | −0.75 |
| f Implementation | 5 | 2.0 | −3.0 |
| g Testing | 2 | 0.2 | −1.8 |
| h Rollout | 0.25 | 0.1 | −0.15 |
| i Maintenance | 0.25 | 0.0 | −0.25 |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 12.75 | 3.4 (j open) | −9.35 |

- **Variance**: the measure reads far under the estimate. It counts only the owner's
  active time, not agent or reviewer run time; the work itself ran across many
  sessions and twelve review rounds. The estimate was in a different unit from what
  was measured, so the variance says little about effort.

### Scope Changes
- **Additions**: the held-report listing and `--refresh`, from the design's answer to
  "where does a late report go"; a backlog entry, "Weigh a finding's severity in the fix
  cost/benefit", raised by the owner mid-task.
- **Removals**: none.
- **Impact**: production size 2180 edit-lines against 1100 planned.

### Quality Metrics
- **Test Coverage**: every TC passes; new tests fail on pre-318 code (AC1, per subtest).
  Suite: 192 files, 4016 tests, PASS.
- **Defect Rate**: review rounds found defects in each f- round's fixes; none open.
- **Performance**: n/a.

### Overrides
- **Size over plan** (g- `### Size against plan`): bought by four f- review rounds
  that hardened the held-report listing, the refresh and the lock replacement.
- **b-, c-, d- agent closes** at the round limit: b- 9, c- 8, d- 5 fixes unreviewed in
  their phase; each later phase's review covered the code they shaped.
- **f- round 4 waived** by the owner (round 438fa9f0ee56-1796669872), after two
  owner re-reviews. Its two declines (a 5-line loop merge; a wrong-advice case that
  needs another failure first) were weighed severity against fix cost. Still looks
  right: g-'s two rounds found nothing on security or privacy.
- **g- round 2: one decline** (best-practice-1, whether a refresh's removal is logged);
  answered in its Author Response, with the test that checks it.

## What Went Well
- The ledger made "which round does this report belong to" a fact, not an age guess.
- AC3 gave a direct check that the gate change did not move any recorded verdict.

## What Could Be Improved
- Each f- round mostly reviewed the previous round's fixes; four rounds doubled the
  code size. The fix weighing ignored severity until the owner raised it.
- AC3's first run used today's probe helper for both commits and showed 32 false
  differences; a baseline must run its own commit's helpers.
- The f- checkpoint commit kept step 11's message because a scratch file was not
  written; the squash replaces it.

## Key Learnings
### Technical Insights
- Binding a report to its launch record removes the need for any lifetime on ledgered
  reviewers; the lifetime remains only as the join limit.

### Process Learnings
- Weigh a fix's own cost and the issue's severity before applying it; minor fixes are
  what drove rounds 3 and 4.

### Risk Mitigation Strategies
- Lifting expiry was bounded by keeping the join limit for unledgered reviewers and
  documenting every path that still loses a report.

## Recommendations
### Process Improvements
- Do the backlog entry "Weigh a finding's severity in the fix cost/benefit".

### Tool and Technique Recommendations
- When comparing behaviour across commits, load each commit's own helpers.

### Future Work
- None new; the severity entry above is already in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-08
**Sign-off**: Claude Opus 5.5, for the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–i in this directory; review reports under `changeset-reviews/` and
  `plan-reviews/`
- Checkpoint commits on `feature/318-review-capture-survives-slow-and-lost-rounds-checkpoints`
