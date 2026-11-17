# Review vendored CwF trees by manifest match - Retrospective
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-17
- **Review Anchor**: 091ee5da1d156d392b29aaad097e9384c9e179e5

## Executive Summary
- **Duration**: 1.9 active hours against 7.1 estimated (see Time and Effort).
- **Scope**: as planned, plus two security additions in f- (`release-in-history`, `--no-lazy-fetch`). The reference changed from a manifest match (the title) to a match against the kept release commit (b-/c-).
- **Outcome**: a real upgrade from v1.1.257 to this branch reviews 606 production lines instead of 50,831, under the default cap with no path exclusion. This repo's own reviews are byte-identical to before.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 309` on 2026-11-17 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.4 | −0.1 |
| c Design | 1.0 | 0.3 | −0.7 |
| d Implementation plan | 0.7 | 0.2 | −0.5 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 2.5 | 0.7 | −1.8 |
| g Testing | 1.0 | 0.3 | −0.7 |
| h Rollout | 0.2 | 0.0 | −0.2 |
| i Maintenance | 0.1 | 0.0 | −0.1 |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 7.1 | 1.9 (j open) | −5.2 |

- **Variance**: every phase came in under. Active hours count only the gaps between consecutive transcript entries below the idle threshold, so long background runs (the 10-minute suite, reviewer rounds) count little. The estimate was in wall-clock terms; the two measures do not compare well, and the gap is consistent with earlier tasks.

### Scope Changes
- **Additions**:
  - `release-in-history`: f- security round 1 showed an ordinary local commit, named in `.cwf/version`, would be trusted as the release. Refused now; the remaining residual is a locally made orphan commit, stated and measured (TC-9).
  - `--no-lazy-fetch` on the gate reads: the planned environment variable is not honoured by git 2.43.
- **Removals**: the "forced pre-gate git failure" variant of FR3 AC1, which cannot be forced from outside the helper; the held-failure path is covered at module level.
- **Impact**: two more f- rounds; no change to the design's shape.

### Quality Metrics
- **Test Coverage**: every `classify` state and cause token reached; every AC mapped to a passing TC.
- **Defect Rate**: no defect found in g-. The f- review found a trust defect (above) before testing.
- **Performance**: 12 git calls on a 215-path laydown (NFR1 bound 12).

## Code review records (Step 6a)
- **b- AGENT-CLOSED** (round `24850e381df4-1794827429`): 8 fixes unreviewed in b-, including security-1 and security-2. c- and d- were each reviewed in three rounds over the plans those fixes fed, and f-'s security review read the code that realises them; no reviewer re-opened them.
- **b- RE-REVIEW** (round `84418c408529-1794815711`): the maintainer's choice at the third-round stop, to re-review rather than waive.
- **c- AGENT-CLOSED** (round `3c7a6d15c111-1794828599`): 3 fixes unreviewed, including security-1; covered by d-'s rounds and f-'s security review.
- **d- AGENT-CLOSED** (round `535d01e688a4-1794829518`): 4 fixes unreviewed; f- implemented and reviewed them.
- **f- AGENT-CLOSED** (round `11bf7b943e53-1794859181`): 0 unreviewed fixes, 1 drop (improvements-1: three statements of how an orphan commit is made, kept because each serves a different reader; reason in the report's Author Response).
- No waiver, deferral or halt in any phase. g- closed on its first round with no findings.

## What Went Well
- The security review at f- caught the ancestry hole the plans had missed, before any test was written against the wrong trust model.
- Fail-closed by construction: every failed check returns the review given today, so the change cannot make a review smaller by failing.
- The real-upgrade measurement gave a concrete before/after the synthetic fixtures could not.

## What Could Be Improved
- The first partial-clone test could not observe a fetch, so it would have passed with the guard ineffective. Found by review, not by the test.
- The plan relied on a git feature without checking the host's git version.
- The one-off TC-14 first used too new a release (7 changed files) and an anchor the helper rightly rejected; two reruns.

## Key Learnings
### Technical Insights
- A release commit is trustworthy only if the repo could not have made it; "not an ancestor of HEAD" is the cheap test, and an orphan commit is the gap it leaves.
- `--no-lazy-fetch` on git 2.43 is rejected, which gives a silent full review: safe, but on newer git the same test takes another path.

### Process Learnings
- Active hours and wall-clock estimates do not compare; estimate in active hours or stop computing variance against them.
- A negative test must first be shown to fail with the guard removed (done for TC-11(c) in f-).

### Risk Mitigation Strategies
- Stating the residual and pinning it with a test (TC-9) keeps it visible: closing it later fails that test and forces the docs to change.

## Recommendations
### Process Improvements
- In d-, list the external tool versions a step depends on and check them on the host.
- In e-, for each negative test, record how it was shown to fail.

### Tool and Technique Recommendations
- Keep the counting `git` wrapper pattern for NFR call-count checks.

### Future Work
- The maintainer's revisit point on parser independence (i-).
- None added to BACKLOG: the residual is accepted, and the open items are change-triggered (i-).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-17
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–j in this directory; review rounds under `changeset-reviews/` and the plan-review records.
- Checkpoint commits on `feature/309-review-vendored-cwf-trees-by-manifest-match-checkpoints`.
