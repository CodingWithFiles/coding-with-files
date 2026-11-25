# Finding resolution weighed by objectives - Retrospective
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-24
- **Review Anchor**: 3d652c8d72d693315f79c92132d690622c679361

## Executive Summary
- **Scope**: as planned:
  - a `declined` resolution in any round, with a reason naming an objective;
  - per-finding settlement for rounds holding a decline;
  - the step-back line from round 2;
  - one weighing home in `plan-review.md`;
  - `dropped` kept as a read-only alias.
- **Outcome**:
  - Every success criterion is met, and the AC9 replay passes.
  - The change was used on itself: f- round 2 needed a step-back line, and f- round 3
    agent-closed with one minor finding declined.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 312.3` on 2026-11-24 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | – | 0.0 | – |
| b Requirements | – | 0.2 | – |
| c Design | – | 0.2 | – |
| d Implementation plan | – | 0.2 | – |
| e Testing plan | – | 0.0 | – |
| f Implementation | – | 0.6 | – |
| g Testing | – | 0.1 | – |
| h Rollout | – | 0.0 | – |
| i Maintenance | – | 0.0 | – |
| j Retrospective | – | 0.0 | – |
| Unattributed | – | 0.0 | – |
| Total | 12.5 | 1.5 | −11.0 |

- **Variance**:
  - a- gave only a total, so the phases have no estimate of their own.
  - Active hours count only interactive time between tool calls. Most of the
    wall-clock time went to the 38 reviewer runs and three ~10-minute suite runs in
    the background, which the measure does not attribute.
  - The 12.5 h estimate assumed hands-on work at a human pace.

### Scope Changes
- **Additions**: two came from reviews.
  - f- round 1: `_flag_owner_cause`, one owner check shared by both gates.
  - f- round 2: the recorder refuses a flag on a lens with no findings.
  - Both make the two gates read the same flags.
- **Removals**:
  - The AC9 scratch copy: the replay read the committed records directly.

### Quality Metrics
- Suite: 179 files, 3780 tests, green.
- Every new refusal has a failing fixture that asserts its message.
- Defects caught in review before commit:
  - an arg-order bug in the step-back call (caught locally);
  - a gate-only filter that let the two gates disagree (f- round 2);
  - a glossary sentence overstating security protection (f- round 1).

## What Went Well
- **Dogfooding.** The new gate and step back ran on this task's own f- and g- rounds
  before g- closed. The step back fired correctly in f- round 2. The decline closed
  f- round 3 without the owner, on a finding that, under the old rules, would have
  needed a fix and an integrity-relevant post-round change.
- **The replay.** It showed the chain the step back targets: 303.3's own round-4
  reviewer named it ("a new gap each round") four rounds after it began.
- **Shared code.** Extracting `round_labels` and `_flag_owner_cause` left one label map
  and one owner check.

## What Could Be Improved
- **Suite runs overlapping edits.** A full suite run that overlapped round-2 edits
  failed two install tests, because the working tree's manifest and files briefly
  disagreed. Start full runs only once edits are done.
- **Fixing a symptom, not its source.** f- round 1 fixed a stray-flag case at one
  gate. Round 2 moved the fix into the recorder, where the flag is written. The
  source-first fix was available in round 1, as the reviewer's first option.

## Key Learnings
### Technical Insights
- Refuse bad input where it is written, not where it is read. The round-1 filter fixed
  one reader and left the other diverging.
- A positional helper with a placeholder `undef` is a smell. It was declined here only
  because fixing it at the limit would have changed an integrity-relevant file after
  the round.

### Process Learnings
- **The step back works as designed.** Both of round 2's findings came from round 1's
  fixes. Answering the step-back question led to the shape change: move the check to
  the recorder.
- **The decline earns its keep at the round limit.** There, a fix to a hashed file
  costs an owner stop.

## Recommendations
### Process Improvements
- Pick a reviewer's source-first fix option over a reader-side guard by default.

### Future Work
- 312.2, 312.1 and 312.4, then 312's g- re-review.
- The open backlog entry for security `backlog` settling below the limit.
- Optional: a trailing `%opt` for `_flag_owner_cause` (declined in f- round 3).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-24
**Sign-off**: Claude Opus 5.5, for the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase checkpoints: preserved on the task's checkpoints branch at squash.
- Review records:
  - `plan-reviews/` (b-, c-, d-: 3 rounds each);
  - `changeset-reviews/` (f-: 3 rounds; g-: 2 rounds).
