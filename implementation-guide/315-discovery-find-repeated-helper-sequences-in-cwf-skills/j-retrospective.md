# find repeated helper sequences in cwf skills - Retrospective
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-30
- **Review Anchor**: a4aff5c001840712b0063ecc464e03ca69de5429

## Executive Summary
- **Duration**: 2.6 active hours against 6.25 estimated (see Time and Effort).
- **Scope**: as planned. The task measured repeated helper sequences in CwF skill runs
  from local session transcripts and the memory store, and ranked controller
  candidates by turns saved.
- **Outcome**: one controller is recommended, the retrospective close
  (`checkpoints-branch-manager create > show-history > verify`, rate 1.30 over 147
  runs). Most skill turns are not helper turns, so controllers alone cut little. The
  findings are in f- § "Findings (summary)". g- confirmed the scripts on a fixture
  and reproduced the corpus counts.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 315` on 2026-11-30 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 0.5 | 0.2 | −0.3 |
| c Design | 0.75 | 0.3 | −0.45 |
| d Implementation plan | 0.5 | 0.2 | −0.3 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 2.5 | 0.9 | −1.6 |
| g Testing | 0.75 | 0.9 | +0.15 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 6.25 | 2.6 | −3.65 |

- **Variance**: under everywhere but g-. The scripts and the analysis took less
  agent time than planned. g- ran over because of the four review rounds and the
  redaction episode (below).

### Scope Changes
- **Additions**:
  - A redaction of private paths in the phase files (owner decision in g-), and a
    fixed-pattern path scan beside the deny-list scan.
  - An owner-chosen fourth g- review round.
- **Removals**: none.
- **Impact**: about half of g-'s time.

### Quality Metrics
- **Test Coverage**: 22 of 22 fixture cases, 82 of 82 assertions; the oracle was seen
  failing on broken extract code, not on broken analyse or deny-scan code.
- **Defect Rate**: g- found two script defects (TC-10 marker, TC-19 cut-off) and a
  divide by zero, all fixed before the counts were recorded.
- **Performance**: within the f- budget.

### Overrides
- g- round f5b0afcf7780-1796041956: the owner chose a re-review past the round limit,
  so the round-3 security fix would be reviewed.
- Deny-scan hits in the preserved review reports were accepted by the owner (f-, g-
  round 1, and the class as a whole when the reports were restored).

## What Went Well
- The data-driven method gave one clear answer and a clear negative: most turns are
  not helper turns.
- The sensitivity table made the gap-rule dependence visible instead of hidden.
- The round records caught the redaction: flag recording refused once the sealed
  report bodies changed, so the tampering signal worked as designed.

## What Could Be Improved
- Redacting the review reports was done before checking what seals them. It cost a
  revert and a discussion.
- The deny-list was built only from transcript `cwd` fields, so it missed private
  paths that were never session directories. A plain prefix search found 60-odd.
- New guards (the path scan) were cited before being run; the round-4 reviewer had to
  point it out.

## Key Learnings
### Technical Insights
- A preserved review report's body is bound by length and hash in its round record.
  Any later edit, however benign, is indistinguishable from tampering. Content
  normalisation has to happen before the bound is taken.
- A deny-list built from observed values cannot vouch for "no private paths"; pair it
  with a fixed prefix check.

### Process Learnings
- Before editing a generated or preserved artefact, read what verifies it.
- Every new check is run against a planted input before it is cited as cover.

### Risk Mitigation Strategies
- Stopping when the integrity check fired, rather than recomputing the bound, kept the
  record honest.

## Recommendations
### Process Improvements
- Run a fixed-prefix leak search (home, temp and scratch roots) in any task that reads
  private data, from the first commit.

### Tool and Technique Recommendations
- Build the retrospective-close controller (f- candidate 1).

### Future Work
- Normalise absolute paths when preserving a review report (backlog entry, updated in
  g-): the owner chose to do this next.
- The f- candidates and backlog entries recorded in f-.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-30
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a- to g- in this directory; review rounds under `plan-reviews/` and
  `changeset-reviews/`.
- Per-phase checkpoint commits on the checkpoints branch.
