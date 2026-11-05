# Review window starts at the last disposition - Retrospective
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-11
- **Review Anchor**: 96ed93ea40cd0232dd4c9d6f2ce35d2a5e165ec5

## Executive Summary
- **Duration**: 2.1 active hours against a 9 h estimate.
- **Scope**: as planned (`a-` milestones 1–6). The step-0 credit rule grew stricter than `d-`
  described, through four review-driven fix rounds.
- **Outcome**: all six `a-` success criteria met. An exec review now starts from the last
  terminal round or waiver end. Live: f- rounds 2–5 reviewed 645, 334, 306 and 295 lines against
  round 1's 2,479, and g- reviewed 252.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.3` on 2026-10-11 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | 0.5 | 0.2 | −0.3 |
| c Design | 1 | 0.1 | −0.9 |
| d Implementation plan | 1 | 0.1 | −0.9 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 5 | 1.5 | −3.5 |
| g Testing | 0.5 | 0.1 | −0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9 | 2.1 (j open) | −6.9 |

- **Variance**: under on every phase. The plan phases ran almost wholly off 302.2's records and
  the parent's `d-`, so little was new. f- carried five review rounds and still came in at 30%
  of the estimate.

### Scope Changes
- **Additions**:
  - The credit rule requires the round file, and every kept report, to be staged with bytes on
    disk matching the staged blob. Reviews showed an unstaged or edited round could forge credit.
  - Step 0 considers every preserved round of a phase, not only the one the phase file names.
    Otherwise a phase with a second round never narrows.
- **Removals**: none. Six advisories were not applied; f- records each reason.
- **Impact**: about 300 lines of code more than `d-` implied. The stricter rule only declines,
  so a defect in it widens a window and cannot hide content.

### Quality Metrics
- **Test Coverage**: every parent TC-3.x and `e-` TC-L1–L7 case has a test. Five task test files
  hold 202 tests; `prove -rQ t/` PASS.
- **Defect Rate**: reviews found three real defects in f-, all fixed with tests: the forgeable
  unstaged round, a fix that let a named round clear its own "not staged" decline, and the
  rule that refused every all-clean round. None reached g-.
- **Performance**: `latest_end` reads no later letter's record (TC-3.11);
  `resolve_anchor_from_baseline` is memoised.

### Code review
No phase carries a waiver, deferral or halt. f- had five rounds (security clean in rounds 4 and
5). g- had one: security clean, one best-practice comment finding, fixed.

## What Went Well
- The feature tested itself: each f- round after the first was narrowed by step 0. That is the
  `a-` live criterion, met four times before g-.
- Narrow rounds made the reviews sharper; rounds 2–3 found defects that round 1's 2,479 lines
  hid.
- Designing step 0 to only ever add a decline (`//=`) made every later fix safe by construction.

## What Could Be Improved
- Two of the three defects came from my own fixes; each fix opened the next hole. The staging
  check needed its full shape (index + bytes on disk + named round) from the start.
- The "which reports are kept" rule is duplicated across `review-report-preserve`,
  `plan-round-resolve`, `CWF::TaskState` and the producer. Round 4's defect came from that
  drift.
- Process slips: one inline `perl -pi` edit (checked, correct), and the Edit tool trimming a
  trailing space, which broke `@EXPORT_OK` once.

## Key Learnings
### Technical Insights
- A credit check must bind every input that grants credit, not just its digest: an unkeyed digest
  over a file outside git can be recomputed by anyone.
- `git ls-files -s` alone is not proof of staged content; `assume-unchanged` hides edits.
  `hash-object --no-filters` on the disk bytes closes it.

### Process Learnings
- Estimates for subtasks that build on a sibling's records should be cut sharply; this one was
  over by 4×.
- When a review fix changes a credit rule, re-read the rule's other callers before committing.

### Risk Mitigation Strategies
- `a-` Risk 1 (narrowing over unseen content) held: every failure mode declines with a named
  reason, and the tests pair each decline with a positive case (TC-3.8).

## Recommendations
### Process Improvements
- Put the full-shape requirement (bind every input) into `d-` for any future credit or trust rule.

### Tool and Technique Recommendations
- None new.

### Future Work
- One shared "report kept" predicate across the four sites above. Not taken here; the step-0 code
  names the remaining exception (preserve keeping `no findings` reports).
- 302.4 carries the pattern risks: the unkeyed round digest (now bounded by staging), free-text
  lines not bound by the hash, and a `<no end>` waiver must not widen narrowing.
- 302.5 owns the stale glossary "mark" and "anchor" statements (parent FR12).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-11
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `changeset-reviews/`.
- Checkpoints branch for 302.3 holds the per-phase commits.
