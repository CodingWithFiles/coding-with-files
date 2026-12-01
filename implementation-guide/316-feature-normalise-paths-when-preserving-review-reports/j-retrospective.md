# Normalise paths when preserving review reports - Retrospective
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-01
- **Review Anchor**: 52135f0d2982d13cec2440ec23d612c5f8d3fb8a

## Executive Summary
- **Duration**: 1.6 active hours against 6.1 estimated.
- **Scope**: as planned (four location kinds rewritten in the one writer, both producers
  agree, undetermined locations refuse), plus an owner-requested redaction of committed
  files and a new refusal cause, `copy-not-normalised`.
- **Outcome**: success. No f- or g- preserved report names a private location.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 316` on 2026-12-01 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.2 | −0.3 |
| c Design | 1 | 0.2 | −0.8 |
| d Implementation plan | 0.5 | 0.2 | −0.3 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 2 | 0.8 | −1.2 |
| g Testing | 1 | 0.1 | −0.9 |
| h Rollout | 0.1 | 0.0 | −0.1 |
| i Maintenance | 0.1 | 0.0 | −0.1 |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 6.1 | 1.6 (includes an open phase) | −4.5 |

- **Variance**: every phase was under. Time went into review rounds, not code: each
  reviewed phase ran three rounds except g-. Estimates still price a phase as human
  work; the measured figures suggest a quarter of that.

### Scope Changes
- **Additions**:
  - Redaction of committed phase files, evidence and shipped docs (owner request during
    plan review; `bc123f86`, `bca3f0a6`). History was not rewritten (owner's decision).
  - `copy-not-normalised`: a raw preserved copy is the author's to fix, so it got its own
    cause instead of overloading `source-diverged` (f- round 1).
  - `\G` chaining and a die on an unsettled rewrite (f- rounds 2–3).
- **Removals**: none. The "larger half" of the backlog item (whether anything should
  inspect what a report quotes) was never in scope; it is split into its own entry.
- **Impact**: 497 production edit-lines against 120 planned.

### Quality Metrics
- **Test Coverage**: 18 new subtests; every refusal path in e-'s targets has a case.
- **Defect Rate**: one real defect found in review (a run of nine glued scratch paths
  outlasted the pass cap and came back raw), fixed in f-. None after.
- **Performance**: not measured, as planned.

### Overrides
- **f- round 3 waived** by the owner at the round limit: the post-round fix
  (`preserve_lens` drops its eval; the cap dies plainly) was small, tested and
  validated, and g- reviewed it (security clean; one test-name finding applied). The
  judgement holds.
- **robustness-1 declined** in f- round 3: three lenses asked for the opposite. The cost
  is a missing `wrote:`/`not written:` report on a path only a defect reaches.
- **Size over plan**: g-'s reason line is filled (redaction, docs, review fixes).

### Code review that did not happen (Step 6a)
- **b-, c-, d-: AGENT-CLOSED** at the round limit with 6, 3 and 2 fixes unreviewed in
  their phase (c- includes security-1). The next reviewed phase's rounds covered the
  plans they fed; no f- or g- finding traced back to an unreviewed plan fix.
- **f-: WAIVED**, round `487f8c8b779a-1796080064`, as above; g- reviewed the fix.

## What Went Well
- One writer (`preserve_lens`) for both producers made AC3 a property of the design,
  not a test to keep in step.
- Resolving locations from the user database and git root, never `HOME`/`TMPDIR`, made
  the hook and the sandboxed helper agree with no special case.
- This task's own rounds were the live acceptance test (AC5).

## What Could Be Improved
- The baseline `prove` run was spoiled by editing hashed files while it ran.
- The first pass-cap design shipped a fail-open: reaching the cap returned unrewritten
  text. Three reviewers caught it; the plan should have asked what happens at the cap.
- A private address reached a committed file and was found only by reading; it is now a
  privacy-scanner term.

## Key Learnings
### Technical Insights
- A bounded fixed-point loop needs a stated outcome at the bound. Here the bound is a
  defect, so it dies; `\G` makes the bound unreachable for glued input.
- A sealed record (length and hash) cannot be redacted afterwards: redact before the
  seal is taken.

### Process Learnings
- Start the baseline run before touching any file, or on a clean checkout.
- When lenses disagree, the majority view on what a failure *is* (defect vs host
  condition) settles where it is reported.

### Risk Mitigation Strategies
- The "two writers disagree" risk was retired by construction (one writer, one source of
  locations), and TC-3 confirmed it under another `HOME`/`TMPDIR`.

## Recommendations
### Process Improvements
- Plan reviews of any loop with a cap should require the at-cap behaviour be stated.

### Tool and Technique Recommendations
- Run the privacy scanner over staged task files before each checkpoint commit.

### Future Work
- Inspect what a preserved review report quotes before it is committed (split from the
  retired backlog item).
- Existing backlog: "Normalise absolute paths in phase files deterministically" and "Add a
  redaction reviewer that defers to a user's own redaction rules".

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-01
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–i in this directory; preserved reports under `plan-reviews/` and
  `changeset-reviews/`.
- Checkpoint commits on `feature/316-normalise-paths-when-preserving-review-reports-checkpoints`.
