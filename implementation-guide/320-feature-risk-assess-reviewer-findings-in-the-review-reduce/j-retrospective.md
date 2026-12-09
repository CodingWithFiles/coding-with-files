# Risk-assess reviewer findings in the review reduce - Retrospective
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-09
- **Review Anchor**: 361187569a9ff3d9cf28d2260df6e5470cd4eb94

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned. The draft `Risk:` label and frequency bands in the backlog entry
  were dropped for one line per finding; the helper warns rather than refuses.
- **Outcome**: all five success criteria met. TC-8 re-weighed Task 318's 67 findings in a
  fresh session: no security finding declined or down-weighted, and two of 318's declines
  would now be fixes.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 320` on 2026-12-09 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | -0.5 |
| b Requirements | 1 | 0.2 | -0.8 |
| c Design | 1.5 | 0.3 | -1.2 |
| d Implementation plan | 1 | 0.1 | -0.9 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 3 | 0.3 | -2.7 |
| g Testing | 1 | 0.2 | -0.8 |
| h Rollout | 0.25 | 0.0 | -0.25 |
| i Maintenance | 0.25 | 0.0 | -0.25 |
| j Retrospective | 0.5 | 0.0 (open) | -0.5 |
| Unattributed | – | 0.0 | – |
| Total | 9.5 | 1.2 | -8.3 |

- **Variance**: about 8× under. The estimate was sized in owner-attended hours; most of
  the work ran in agent turns and reviewer waits, which active hours do not count. The
  size measure (d- planned 110 lines, f- measured 171) is the more useful signal: over
  by review-round fixes and an under-estimated rule rewrite.

### Scope Changes
- **Additions**: the verb-mismatch warning (f- round 1, robustness-1: an `applied` flag
  whose line named another verb passed silently).
- **Removals**: the backlog draft's `Risk:` label and frequency bands (too heavy for the
  problem, per the task's own rule).
- **Impact**: none on schedule.

### Quality Metrics
- **Test Coverage**: TC-1..TC-8 pass; a new D6 subtest covers the warning's 13 cases.
- **Defect Rate**: f- review found 7 minor defects, all fixed; none after round 3.
- **Performance**: n/a.

### Overrides
none

### Code review that did not happen
Four phases closed at the round limit (agent close):
- b- `d0ba05f58ca3-1796806180`: 5 fixes unreviewed in b-; c-'s rounds reviewed the plan
  that carries them.
- c- `c89932a2f4cd-1796807230`: 4 fixes unreviewed in c-; reviewed by d-'s rounds.
- d- `1c6a98686a8a-1796807726`: 1 fix unreviewed in d-; the code it planned was reviewed
  in f-.
- g- `6ba26b2f5bd6-1796810479`: 1 fix unreviewed, and no phase follows: the corrected
  skip count in g-testing-exec.md (7 environment skips from the raw TAP dump). It is a
  record correction, not code.
No declines, waivers, deferrals or raised findings.

## What Went Well
- Applying the task's own rule to its design kept it small: one section rewritten, one
  warning added.
- TC-8, the fresh-session re-weigh, found real false negatives (a lock decision resting
  on an error message's wording now reads as a security finding).
- Warn-never-refuse let this task's own rounds keep running under the old rule.

## What Could Be Improved
- I recorded "0 skipped" twice in g- from output that cannot show skips (`-j16` hides
  per-test skip lines). Three best-practice rounds were spent correcting it.
- The e- plan miscounted the TC-8 corpus (59 vs 67).

## Key Learnings
### Technical Insights
- Under `prove -j16` the parallel formatter drops `--directives` and `-v` output; only
  `PERL_TEST_HARNESS_DUMP_TAP` gives a true skip count.

### Process Learnings
- A count claimed from tool output must come from output that can show it; a probe run
  differently (serially) does not prove the parallel run.

### Risk Mitigation Strategies
- Keeping the security rule unchanged and checked first removed the main risk of a
  weighing rule: the author declining an inconvenient security finding.

## Recommendations
### Process Improvements
- When g- reports a test total, take skips from the TAP dump, not the console.

### Tool and Technique Recommendations
- None beyond the above.

### Future Work
- None new. R8's remaining parts stay in the Task 219 follow-up entry.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-09
**Sign-off**: Claude Opus 5.5, for the maintainer's review

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–j in this directory; checkpoint commits on
  `feature/320-risk-assess-reviewer-findings-in-the-review-reduce-checkpoints`
