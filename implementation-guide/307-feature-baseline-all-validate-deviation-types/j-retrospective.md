# Baseline all validate deviation types - Retrospective
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-14
- **Review Anchor**: bdd6fa00f66c39c2f77bd936cb08a8a9d1599837

## Executive Summary
- **Duration**: 2.4 active hours against 9.5 estimated
- **Scope**: as planned. Every validate deviation type can be baselined, including
  approvals, CONFIG and SECTION_REFS. A plain run prints one BASELINE summary line, and
  `--verbose-baseline` lists the covered items.
- **Outcome**: validate on this repository prints `BASELINE - 33 item(s) baselined`
  and `OK`; 3652 tests pass.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 307` on 2026-11-14 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.4 | -0.1 |
| b Requirements | 1 | 0.2 | -0.8 |
| c Design | 1.5 | 0.3 | -1.2 |
| d Implementation plan | 1 | 0.2 | -0.8 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 3 | 1.1 | -1.9 |
| g Testing | 1 | 0.1 | -0.9 |
| h Rollout | 0.25 | 0.0 | -0.25 |
| i Maintenance | 0.25 | 0.0 | -0.25 |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9.5 | 2.4 | -7.1 |

- **Variance**: every phase came in under its estimate. Active hours count the agent's
  turns, not the review sub-agents or the owner's terminal steps, and the estimate
  allowed for both. f- took the most time: four review rounds.

### Scope Changes
- **Additions**: `COMMANDS.md`'s `validate` row was updated (not in the plan). f- added
  a symlink-aware citation escape walk: three review rounds found escape routes.
- **Removals**: removing the unused count accessors went to BACKLOG ("Remove the
  validators' unused count accessors").
- **Impact**: no effect on the timeline.

### Quality Metrics
- **Test Coverage**: every AC has a named test (TC-1 to TC-13).
- **Defect Rate**: f- had one full-suite failure (a fixture fault), fixed in-phase.
  The reviews found citation escape gaps in rounds 1–3.
- **Performance**: no git call was added (NFR1).

## Code Review Record (Step 6a)
- **b- AGENT-CLOSED** (round `9b3e4393d166-1794656066`; 9 fixed unreviewed, 0
  dropped; security-1). Its fixes were next reviewed by c-'s plan review, and the
  security point was carried into the design.
- **c- AGENT-CLOSED** (round `c1d1d33e353e-1794657032`; 3 fixed unreviewed). d-
  reviewed the design as carried into the plan.
- **d- AGENT-CLOSED** (round `9b56009c5036-1794657893`; 3 fixed unreviewed;
  security-1). f-'s five-lens review covered the implemented fix.
- **f- RE-REVIEW** by the owner of round `7e9081d12ef6-1794663690`. Integrity-relevant
  files changed after round 3, so the owner opened round 4.
- **f- AGENT-CLOSED** (round `c5a0d81fee94-1794664985`; 1 fixed unreviewed: a second
  test fixture). g-'s two-lens review covered it and found nothing.
- No WAIVED, DEFERRED, HALTED or unverified record. No round shows `raised` above zero.

## What Went Well
- Driving every kind through one `%KINDS` table and one `record_for` adapter kept the
  validate and update paths in step (NFR3).
- The security lens found real escapes in three successive rounds; none shipped.
- The owner's terminal step (AC11) ran inside the task, on the branch.

## What Could Be Improved
- The citation escape check was patched in three rounds, each closing one route
  (`../`, a link to a directory, `..` after a link). Distrusting any `..` after a link
  from the start would have saved two rounds.
- `update-phase-baseline` cannot run through `!` (no terminal), which cost a turn.

## Key Learnings
### Technical Insights
- Applying `..` lexically is wrong once a path has crossed a symlink: the kernel
  applies it to the link's target. Treat it as untrusted.

### Process Learnings
- When a security finding names one escape route, list every route of that class
  before fixing, not just the one named.

### Risk Mitigation Strategies
- The review floor on the two store files kept an agent-written store change visible
  to every reviewer.

## Recommendations
### Process Improvements
- For path-containment code, test the whole class (lexical, link, link then `..`,
  dangling) in the first round.

### Tool and Technique Recommendations
- Give the owner an `update-phase-baseline` line to run in a real terminal, not as a
  `!` command.

### Future Work
- "Remove the validators' unused count accessors" (BACKLOG, from f- round 1).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-14
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–i in this directory; review reports under `plan-reviews/` and
  `changeset-reviews/`.
- Checkpoint commits on `feature/307-baseline-all-validate-deviation-types-checkpoints`.
- Owner store commit `a171ad99`.
