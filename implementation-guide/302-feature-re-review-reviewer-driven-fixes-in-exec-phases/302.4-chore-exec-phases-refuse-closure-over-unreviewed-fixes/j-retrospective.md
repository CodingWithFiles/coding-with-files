# Exec phases refuse closure over unreviewed fixes - Retrospective
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-11
- **Review Anchor**: 40e27e7c1b589fa1535f0edd81383e3e9fece10b

## Executive Summary
- **Duration**: 4.1 active hours against 7.6 estimated (see Time and Effort).
- **Scope**: delivered as planned, covering all five milestones: mask closed, probe, gate clauses D-E/D-I/D-J at both entry points, owner routes with judgement flags and the third-round stop, and skills and docs. `b-` was skipped by design.
- **Outcome**: success. Both live checks held. In `f-`, an edit after the round was refused with exit 4 and cleared by a fix round. `g-` closed through finding resolution: two `applied` flags, a fix round, then closure.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.4` on 2026-10-11 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | 0.1 | 0.0 | −0.1 (Skipped) |
| c Design | n/a | – | – |
| d Implementation plan | 1 | 1.2 | +0.2 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 5 | 2.5 | −2.5 |
| g Testing | 0.5 | 0.3 | −0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 7.6 | 4.1 | −3.5 |

- **Variance**: `f-` came in at half its estimate even with nine review rounds. The design was settled by the parent's `c-` and this subtask's `d-` (also nine rounds), so `f-` was mostly transcription. The 0.0 figures for `a-`/`e-` are an artefact of the measurement: those phases were written in sessions whose activity is attributed elsewhere.

### Scope Changes
- **Additions**:
  - The parent's `c-` D-E and D-J got amendment notes (owner-approved during `f-`).
  - `g-` added end-to-end tests for TC-4.9, 4.10, 4.11 and 4.18, which had none.
  - `g-` fixed a run-key interpolation bug in `cwf-record-finding-resolution`.
- **Removals**: none. Glossary terms stay with 302.5 as planned.
- **Impact**: none on schedule. The `g-` additions closed coverage gaps that the plan's "TC-4.x by reference" had hidden.

### Quality Metrics
- **Test Coverage**: every parent TC-4.x and TC-L1–L7 is covered. TC-4.13 is covered by composition only (over-cap exit 2 plus the halt gate), not end to end.
- **Defect Rate**: one defect, found by live use in `g-`: `"$key's"` parsed as `$key::s`, dropping the run key from two refusal messages. Fixed, with a test that fails on the old code. One spec deviation, TC-4.9's refusal class, which is fail-closed.
- **Performance**: NFR1 holds by inspection: one probe call site, one `resolutions` read, and `BACKLOG.md` read only when a `backlog` flag is present.

## What Went Well
- Both live checks worked first time in their phase: `f-`'s post-round refusal, and `g-`'s flag → fix round → closure.
- The `g-` fix round reviewed only the fixes (112 lines against 245), as designed.
- The control routing table is exhaustive and fails the test on an unlisted combination, so `control` never fell through during the live `g-`.

## What Could Be Improved
- **"Covered by reference" hid gaps.** The `e-` plan cited the parent's TC-4.x cases without mapping each one to a test. Eleven had no ID tag, and four had no end-to-end test until `g-` checked.
- **The suite never looked at stderr on success.** The interpolation bug printed a compile warning on every run of the helper, and all tests passed. It was found only by running the helper live.
- `f-` took nine review rounds and `d-` nine. Most of them closed small robustness or security edge cases; whether the later rounds paid for themselves is a question for the parent's review-convergence data.

## Key Learnings
### Technical Insights
- When the latest round in gate mode is declined, `latest_end` falls back to the newest verifiable round in the same phase. Everything after that round then counts as post-round content, so a deleted round file refuses as `post-round-change`, not `round-end-unusable`. It still fails closed.
- In Perl, `"$var's"` inside a string is the old package separator. Write `${var}'s`.

### Process Learnings
- A test plan that cites cases owned elsewhere needs a case → test mapping at `e-`, not at `g-`.
- The fresh-session step after the owner's settings merge worked: the new grant was live, and Step 8c's helper ran without prompting.

### Risk Mitigation Strategies
- **Owner-accepted residual (2026-10-11):** a raised flag can still be erased unseen, by `git rm -f` before any commit, or by a populated `.git` planted above the task dir. The owner's words: "on all reasonable grounds, has to be an accepted risk". It is documented in `.cwf/docs/skills/security-review.md` and at `known_to_git`.

## Recommendations
### Process Improvements
- In `e-`, map every referenced case to a test file, or mark it "composition only" with its reason.

### Tool and Technique Recommendations
- Add a suite-wide test that every Perl helper compiles without warnings (backlog entry added).

### Future Work
- Backlog: a test that every command helper and hook compiles warning-free.
- 302.5 (glossary terms, the rest of the parent) depends on this subtask.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-11
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files `a-`, `d-`, `e-`, `f-` and `g-` in this directory. Review runs are under `changeset-reviews/` and `plan-reviews/`.
- Checkpoints branch for 302.4 (created at Step 10).
