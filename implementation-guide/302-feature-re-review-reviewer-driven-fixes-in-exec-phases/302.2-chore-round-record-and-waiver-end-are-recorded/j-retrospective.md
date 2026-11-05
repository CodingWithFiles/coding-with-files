# Round record and waiver end are recorded - Retrospective
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-11
- **Review Anchor**: f8bb5a9105ff26dcaacc80777e6b115985a4d9e4

## Executive Summary
- **Duration**: 5.7 active hours against 6.5 estimated.
- **Scope**: As the parent fixed it. Added during review: `skip-unverified` (a best-practice skip must be backed by this run's resolver output) and Getopt/pod2usage for `cwf-record-reviewers`.
- **Outcome**: Every exec and `d-` plan round leaves a verifying `round` record; a waiver records its `end`, kind and reason. The suite is green and this subtask's own rounds verify through `Run key:`.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.2` on 2026-10-11 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.2 | −0.05 |
| b Requirements | n/a | – | – |
| c Design | n/a | – | – |
| d Implementation plan | 1 | 0.2 | −0.8 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 4 | 5.1 | +1.1 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 6.5 | 5.7 | −0.8 |

- **Variance**: the planning phases were cheap because the parent fixed the design. `f-` ran over because of review volume: seven rounds and three passes, roughly 4M subagent tokens.

### Scope Changes
- **Additions**: `skip-unverified` cause (g- Pass 2 security finding); `cwf-record-reviewers` on Getopt::Long; plan-review step 0 renumbered.
- **Removals**: none. The waiver `reason` token stays with 302.3 (d- Open Decision 2).
- **Impact**: more review rounds; no change to the subtask boundary.

### Quality Metrics
- **Test Coverage**: every `e-` case (TC-2.1–2.24) and every reader reason has a test.
- **Defect Rate**: no failures in the final runs. Known flake TC-CONFIGCAP5 is already backlogged.
- **Performance**: n/a.

## Code review that did not happen
- **f-: WAIVED** — window `eb2b5a35..1fa9f3a8`, 2776 production lines over the 2000 cap, 85 files. Reason: "owner waiver: Pass 3 split-reviewed in two deltas (79e1742f..a8e69f52, a8e69f52..58d48cfc); final fix 32009aa9 left to g- Pass 3". The judgement holds: both deltas were reviewed, and g- Pass 3 reviewed `32009aa9` (security no findings; three low best-practice findings). Split-review reports are kept without a `round` file, because a `round` would claim the full window: round 7's under `eb2b5a359c9e-1791655149`, Pass 3 split B's `findings` reports under `eb2b5a359c9e-1791712531`. Split A's were overwritten in scratch.
- The window was over the cap because each pass re-reviewed from the first anchor. That is the 302.3 problem, not a sign changesets are too large.

## What Went Well
- The parent's fixed design meant a, d and e took under half an hour together.
- Reviewers found real defects: an unverified best-practice skip, mask over-reach, and edge cases in the reader.
- Split review by delta kept every change reviewed despite the cap.

## What Could Be Improved
- Full-window re-review on every pass made later rounds expensive and eventually over the cap.
- The disposition helper's "NON-NARROWING" exit 4 in red read as a failed waiver. It didn't say which review window it meant.
- The `Run key:` line is copied by the model on every round; best-practice flagged it each time.

## Key Learnings
### Technical Insights
- A file check is detection, not authentication: `skip-unverified` is fine for an advisory lens, not enough for a blocking one.
- A review window start set once at the first checkpoint cannot honour a later waiver.

### Process Learnings
- Helper messages need the same review as code: a status word must name what it affects, and a success must exit 0.

### Risk Mitigation Strategies
- Risk 4 (session-cached skill text) was handled as planned: the `Run key:` instruction was followed by hand.

## Recommendations
### Process Improvements
- 302.3: compute the window start at review time from the latest end, including a waiver's `end`; replace the disposition message with a plain, exit-0 one (already in parent d-, `b6b74e08`, `0d4cfa1f`).

### Tool and Technique Recommendations
- Consider a helper that writes the `Run key:` line (owner decision).

### Future Work
- Carried to 302.4: unkeyed round digest; `_lens_corroborated` vs `round_record_of_wf`; masked free-text lines not bound by the hash; a `<no end>` waiver must not widen narrowing.
- g- Pass 3 advisory findings (not applied): `cwf-record-reviewers` lacks `--help`; `window_prefix_text` does not check its argument keys; test `run()` switches on a mutable `$HELPER`.
- d- Open Decision 2 reached this retrospective unanswered; the owner resolved it afterwards (move to 302.3). Backlogged: owner decisions must be asked in a question dialog and block until recorded.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-11
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch for 302.2 (created at squash).
- Review rounds under `changeset-reviews/` and `plan-reviews/`.
