# v2.2 migration fixes - Retrospective
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-27
- **Review Anchor**: cb58ab7108860b7f63644f72db34f411a04e0fe7

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the four BACKLOG defects in the v2.1-to-v2.2 migration, as planned:
  the waiver prompt through the controlling terminal, stopped-run remedies that
  apply, report mode leaving a committed record alone, and resealed round records
  keeping their lens detail; plus the U+061C display escape.
- **Outcome**: all fixed and tested; full suite and validate green.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 313.2` on 2026-11-27 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.5 | 0.3 | -0.2 |
| c Design | 0.5 | 0.4 | -0.1 |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.3 | 0.0 | -0.3 |
| f Implementation | 1.5 | 0.5 | -1.0 |
| g Testing | 0.5 | 0.1 | -0.4 |
| h Rollout | n/a | n/a | – |
| i Maintenance | n/a | n/a | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.1 | 1.5 | -2.6 |

- **Variance**: under on every phase. Active hours count the main session's
  turns, so review rounds run by background agents barely register; the f- size
  (259 production lines against 150 planned) is the better effort signal.

### Scope Changes
- **Additions**: from f- review rounds: an unreadable working record refused in
  both modes; the confirmation name restricted to `clamp_name`'s plain task name
  (look-alike and quote cases); a time-bounded end-of-input probe; IOExempt
  entries for the new test I/O.
- **Removals**: none.
- **Impact**: the extra production size and four f- rounds.

### Quality Metrics
- **Test Coverage**: every AC has a passing case; each new case failed against
  the original script. Untested: the stopped-run remedy when HEAD's record is
  unreadable, and a git failure while listing a stopped run's created files.
- **Defect Rate**: none found in g-.
- **Performance**: not measured (b- NFR1).

### Overrides
- b-, c-, d-: agent-closed at the round limit with fixes applied unreviewed
  (b- 4, including security-1; c- 4; d- 3, including robustness-1 marked
  security); each fix was reviewed by the next phase's round.
- b- and c-: the owner chose re-review after rounds 1 and 2 respectively.
- f-: the owner chose re-review after round 3, then waived round 4 ("minimal
  changes"); g-'s security and best-practice rounds reviewed that round's fixes.

## What Went Well
- Tests first with a revert check: every new case was seen to fail on the old
  script.
- Fixing recurring finding classes at one choke point (`tree_line`,
  `record_text` comparison) ended those classes in one round each.
- The step-back in f- round 3 replaced character-class patching with an
  allowlist, which then became the existing `clamp_name`.

## What Could Be Improved
- The confirmation-name check took three rounds to settle (decode, invisible
  characters, look-alikes): the allowlist should have been the first answer for
  a name shown as an identity.
- A full-suite run started while editing was untrustworthy twice; run the
  suite only after the last edit of a round.

## Key Learnings
### Technical Insights
- For a value the owner confirms by identity, allowlist with the shared clamp;
  a denylist of "unsafe" characters never closes.
- `display` output is for display only: escape after trimming, never before.

### Process Learnings
- Reviewer findings on reuse (`error_line`, `clamp_name`) recur when new code
  writes a helper the script already imports; grep the script's imports first.

### Risk Mitigation Strategies
- The pty probes guard the suite: probe every terminal behaviour a test relies
  on, and bound each probe in time.

## Recommendations
### Process Improvements
- Start a background suite run only after a round's edits are complete.

### Tool and Technique Recommendations
- None new.

### Future Work
- Test the two untested branches (BACKLOG entry added).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-27
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a- to g- in this directory; review rounds under `plan-reviews/`
  and `changeset-reviews/`.
