# Privacy reviewer and privgrep pre-commit hook - Retrospective
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-07
- **Review Anchor**: ed4528aa07a31566559cc927307d997d15a7a002

## Executive Summary
- **Duration**: 9.7 active hours against 9.3 estimated.
- **Scope**: as planned: one location rule set, a commit-time check, a privacy step
  and lens in review rounds, and a rehearsed history rewrite. Added in g-: the
  `--reseal-broken` owner route and its agent deny, and several classification rules
  the rehearsal forced.
- **Outcome**: all five success criteria met on the branch or the rehearsal clone.
  The real rewrite is the owner's, after merge.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 317` on 2026-12-07 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.4 | 0.4 | 0 |
| b Requirements | 0.6 | 0.4 | -0.2 |
| c Design | 1.2 | 1.1 | -0.1 |
| d Implementation plan | 0.6 | 0.7 | +0.1 |
| e Testing plan | 0.4 | 0.0 | -0.4 |
| f Implementation | 4 | 3.6 | -0.4 |
| g Testing | 1.5 | 3.6 | +2.1 |
| h Rollout | 0.2 | 0.0 | -0.2 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9.3 | 9.7 | +0.4 |

- **Variance**: g- took 2.4× its estimate. The rehearsal on a real clone found defects
  no unit test had (unsealable records, a label with spaces in a ref name and a slug,
  a committed report made private by a rule change), and the g- review ran six
  rounds. f- came in under, so the total is close.

### Scope Changes
- **Additions**: `--reseal-broken` for records whose seal was already broken (owner
  route, denied to the agent); classify locations by match (own location clear, other
  homes ambiguous); `/tmp/claude-{uid}` placeholder; local settings layer counts for
  ledger trust; intact committed reports become notes, not stops.
- **Removals**: none. `--fix-tree` was not used: the owner chose the history rewrite to
  clean the tip tree too.
- **Impact**: g- doubled; quality up, because each was found on real history.

### Quality Metrics
- **Test Coverage**: every b- AC maps to a case; 190 files, 3,936 tests pass.
- **Defect Rate**: nine defects found in g- (listed in g- Test Failures), each fixed
  with a test.
- **Performance**: commit check 1.54 s with BACKLOG and CHANGELOG staged (NFR1 met).

### Overrides
Code review that did not fully happen, from the status walk:
- **b- AGENT-CLOSED** (round 044c1d457998): 10 fixes unreviewed in b-, including
  security-1 and security-2; c-'s rounds reviewed the plan that followed.
- **c- WAIVED** (round b7e22c4f631a): "owner-waived-at-round-limit", after two
  re-reviews. Still looks right: d- and f- reviewed the design's realisation.
- **d- AGENT-CLOSED** (round e0c8c045c747): 14 fixes unreviewed in d-, including
  misalignment-1, security-1, security-2; f-'s changeset review covered the code.
- **f- WAIVED** (round 602aafdeb71a), after three re-reviews: "the round-5 fixes are
  reviewed in the g- changeset review". They were: g- round 1 reviewed them.
- **g- round b4516a2229dd partial**: the security report was never captured (marker
  expired after about 3 hours). The owner chose re-review; later rounds covered it.
- **g- RE-REVIEW** ×3 at the round limit, owner's choice each time; round 6 clean.

## What Went Well
- Rehearsing the rewrite on a real clone; it found the defects that mattered.
- The commit check guarded this task's own commits once enabled (AC1 seen live).
- Owner decisions were asked, not assumed; each is recorded.

## What Could Be Improved
- Review rounds ran long: 19 rounds across b–g. Several g- rounds were for doc
  wording around the TrustFiles limits.
- A reviewer ran about 3 hours and lost its report; nothing stops or warns on a
  run that outlives its marker.
- The review block kept round 1's summary for the capture-absent lens (backlogged).

## Key Learnings
### Technical Insights
- A string-matching deny can only match names as written; state its limits fully,
  or a reader takes the list as exhaustive.
- A rule change makes old committed text "private"; checks must tell an intact
  committed record from a new one.
### Process Learnings
- Estimate g- for a destructive tool by the rehearsal, not the unit tests.

### Risk Mitigation Strategies
- The re-seal guard (old seal verifies, new body is the exact transform) held; the
  two records it could not reseal went to the owner, not around the guard.

## Recommendations
### Process Improvements
- For a history rewrite, plan two rehearsals in e- and budget g- for them.

### Tool and Technique Recommendations
- Keep the rehearsal script pattern (ORIGIN, fresh DEST, verify, fresh clone, prove).

### Future Work
- Backlog: "review-report-preserve writes a stale summary for a capture-absent lens".
- Still open by design (FR6): "Inspect what a preserved review report quotes before it
  is committed".
- Owner, after merge: the real rewrite, the swap to DEST, and checking forks, other
  clones and backups.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-07
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files and preserved review reports in this directory.
- Checkpoint commits on `feature/317-privacy-reviewer-and-privgrep-pre-commit-hook-checkpoints`.
- AC10: the two FR6 entries are retired under Task 317 in CHANGELOG; the third stays in BACKLOG.
