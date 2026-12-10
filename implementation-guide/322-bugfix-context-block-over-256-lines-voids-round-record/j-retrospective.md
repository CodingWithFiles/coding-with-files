# context block over 256 lines voids round record - Retrospective
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-10
- **Review Anchor**: fc5d3230c91c85452f12c9e057897554068bb131

## Executive Summary
- **Duration**: 6.2 active hours against 2.7 estimated (see Time and Effort).
- **Scope**: The planned fix was a writer/reader agreement on the context block. Pass 1 did that (the per-path derived-upstream lines collapse to a count and a list pointer; the bound is one constant). Pass 2 replaced pass 1's "rest" route for record-less rounds with the owner's waiver of the latest round covering earlier record-less rounds, then dropped the waiver of a record-less *latest* round, then, in g-, added a producer-only exception so an over-cap window waiver starts the next window when the latest round has no record.
- **Outcome**: Success. The context block can no longer outgrow its reader. On a copy of the affected sibling's stuck state, the next f- round opens at 827 production lines, under the 1000 cap, where it halted at about 71k before. The sibling closes on two owner choices (waive the window, then waive the round), not the one AC3 named.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 322` on 2026-12-10 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.2 | 0.0 |
| b Requirements | 0.3 | 0.6 | +0.3 |
| c Design | 0.4 | 0.6 | +0.2 |
| d Implementation plan | 0.3 | 0.5 | +0.2 |
| e Testing plan | 0.2 | 0.2 | 0.0 |
| f Implementation | 0.7 | 2.2 | +1.5 |
| g Testing | 0.4 | 1.9 | +1.5 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.1 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.7 | 6.2 | +3.5 |

- **Variance**: 2.3× over. The estimate priced a one-line bound fix plus tests ("Complexity: Low"). The cost was in the record-less-round route (AC5): it was designed twice (rest, then waiver cover), partly built a third time and reverted (the latest-round `--window` route), and then needed the g- producer fix once the drop proved to be the sibling's own case. f- and g- carry almost all the overrun.

### Scope Changes
- **Additions**:
  - `waiver_cover` and `record_in_git`: a waiver of the latest round covers earlier record-less rounds; a record git still holds refuses as `record-deleted`, with show and restore commands.
  - The g- producer exception (`window_waived`): a verified over-cap window waiver stands for a letter's rounds when its latest round has no record. Needed because the drop below left the sibling looping.
  - `CWF::Privacy::run_report_files`, so covered rounds' reports are scanned whole.
- **Removals**:
  - Pass 1's rest route (about 755 production lines removed in pass 2), including the `rest-*` settings denies (owner step).
  - The waiver of a record-less latest round (~150 lines), dropped by the owner as "the best part is no part".
- **Impact**: production churn of +319/−755 in pass 2 and ~15 lines in g-; the net code is smaller than pass 1. e-'s test cases for the dropped route stay in e- as written; g- records the deviations.

### Quality Metrics
- **Test Coverage**: by named critical path, as e- set; every `waiver_cover` answer and each consumer branch is tested. New `t/waiver-cover.t`. Full suite: 195 files, 4214 tests, passing.
- **Defect Rate**: one defect introduced and caught inside the task: the drop of the latest-round waiver broke the sibling's real case, found by TC-29 (a) in g-. Review findings: g- round 1 six (applied), round 2 three (two applied, privacy declined by the owner), round 3 none.
- **Performance**: not applicable.

### Overrides
- f-: the owner waived round `96873a9b41d5-1796901710` ("Waive round") at the round limit.
- g-: the owner declined privacy finding round 2 (`b575981d4278-1796917545`): the text identifies nothing.
- b-, c-, d-: the owner chose re-review at the third-round stop (the `RE-REVIEW` records below).

### Code review that did not happen
- **b-, c-, d- AGENT-CLOSED** at their round limits: b- round `07e1e98ca90b-1796892131` (19 fixed unreviewed, 1 declined; security findings security-1–4 among the fixes), c- round `b57dcd18d3c5-1796893053` (14 fixed unreviewed; robustness-4, robustness-5, security-1, security-2), d- round `cca5f7cfb158-1796898781` (12 fixed unreviewed; best-practice-1, security-1, security-2). These are plan fixes; no later plan round re-read them. The code they shaped was reviewed in f- pass 2 round 1 and in g-.
- **Owner records**: `RE-REVIEW` on b- (`f410bc3f31dc-1796832058`), c- (`043724961f64-1796833164`) and d- (`e1d074fdce84-1796834042`). None reads `(does not bind)`.
- **f- WAIVED** round `96873a9b41d5-1796901710`, superseding a re-review, a waiver of round `472692912064-1796886342`, and a re-review. The waived round's findings were applied and committed without an f- re-review; g- reviewed only its own window. The judgement still looks right: the round-1 fixes were small and the g- rounds exercised the same code paths through tests. Two waivers in one phase is the cap doing its job on a task that changed direction twice.
- No `unverified`, `UNPARSABLE`, `flags: absent` or `raised` lines.

## What Went Well
- Laying the branch's CwF over a throwaway clone of the sibling's real state caught that the drop decision removed the sibling's own route, before any merge.
- The producer-only fix was ~15 lines and can only widen a window, never narrow one.
- Pass 2 removed far more than it added: the rest route went entirely.
- g- converged in three rounds, the last clean.

## What Could Be Improved
- I called the record-less latest round "rare" when dropping its route; it was the sibling's actual state. The owner decided on a wrong premise I supplied. A drop decision should be checked against the real failing case first.
- The rest route was built in full (pass 1) before being judged against the simpler waiver-cover design. The "best part is no part" check belongs at c-, not after f-.
- e- was left describing the dropped route; g- carries the deviation table instead of e- being corrected.
- `control` printed `ask-user` after g- was set Finished without naming why; the cause was not found.
- Owner-step communication: I over-explained a "copy" to an owner who needs no SCM primer.

## Key Learnings
### Technical Insights
- Bounds that one helper writes and another reads belong in one named constant (`CWF::IO::CONTEXT_MAX_LINES`), so they cannot drift.
- A record git still holds is an integrity matter, not an absence: refuse and offer restore.
- The tip rule and the latest-chain rule differ; an exception for a record-less latest round must drop all of the letter's runs, or `end-ambiguous` follows.

### Process Learnings
- A "Low" bugfix that touches the round-record state machine is not low; estimate by the states it touches.
- Verify a removal against the concrete motivating case before asking the owner to choose.

### Risk Mitigation Strategies
- Reproducing an adopter's state on a throwaway clone is cheap and decisive; do it in g- for any adopter-driven bugfix.

## Recommendations
### Process Improvements
- When an owner decision drops a route, name the concrete case it served and check whether the task's own motivating case is that case.
- Correct e- when an f- decision drops tested behaviour, rather than leaving the deviation only in g-.

### Tool and Technique Recommendations
- Keep the sibling-clone overlay (scratch `overlay.pl`) as a technique for adopter bugfixes.

### Future Work
- Find why `control` printed `ask-user` after g- was Finished with nothing open.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-10
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `plan-reviews/` and `changeset-reviews/`.
- Checkpoint commits on `bugfix/322-context-block-over-256-lines-voids-round-record-checkpoints`.
