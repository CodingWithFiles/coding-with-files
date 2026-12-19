# Anchor seal chain at previous closure - Retrospective
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-19

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned. The seal chain's start is derived from history (the previous task's squash, recognised by its checkpoints branch; a subtask's parent seal), not the Baseline Commit line. One closure check serves `cwf-seal`, the closure gate, the squash and `checkpoints-branch-manager verify`.
- **Outcome**: success. Moving the Baseline line no longer changes any range a seal check judges; `verify 325` and `verify 324` verify on real history.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 326` on 2026-12-19 (advisory; see `.cwf/docs/glossary.md#active-hours`). g- reads unmeasured: it has no checkpoint commit of its own (see g- Lessons Learned).

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.2 | −0.3 |
| c Design | 0.8 | 0.4 | −0.4 |
| d Implementation plan | 0.5 | 0.3 | −0.2 |
| e Testing plan | 0.3 | 0.1 | −0.2 |
| f Implementation | 2.5 | 1.4 | −1.1 |
| g Testing | 1.0 | – | – |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.5 | 0.2 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 6.4 | 2.5 (open, g- unmeasured) | – |

- **Variance**: under on every measured phase. The spike run before the task answered the main design question, so the plans had less to settle.

### Scope Changes
- **Additions**: Option A (`previous_round` reads past a waiver), folded in by the owner at the plans.
- **Removals**: none.
- **Impact**: code size; see Overrides.

### Quality Metrics
- **Test Coverage**: TC-1 to TC-20 pass, plus the round-3 and g- fix tests; full suite 192 files, 3893 tests pass.
- **Defect Rate**: review found a fail-open in `locate` (f- round 3) and a hang/symlink miss in its helper (g- round 1); both fixed and the fix round was clean.
- **Performance**: `verify 325` 0.30 s, `control` 0.80 s.

### Overrides
- NFR3: 441 net code lines against a 150 cap. Accepted by the owner at f-: the size went into moving every caller onto one implementation, which the owner asked for.
- g- size against plan: not measured (`anchor missing`); the NFR3 count stands in.

## Code review that did not happen
- **Waivers** (owner's): b `95b5bba5`, `c1672462`; c `7dbf296b`; d `3407c12c`, `cb4010b1`. All were plan phases at the round limit; the judgement still holds, the exec reviews found no plan-level defect. Five waivers over three plan phases suggests the plan round limit is reached routinely on tasks of this kind.
- **AGENT-CLOSED f-** (round `20dd9fbc4abe-1797597228`; fixed unreviewed 5, declined 0; security robustness-1, security-1): the fixes were committed as g- work and reviewed in g- rounds `fdcf6c295a63-1797638112` and `5a0fe8912303-1797638442`, the second clean on all lenses.

## What Went Well
- The spike on `main` proved recognition by checkpoints branch before planning.
- Reviews caught a real fail-open (exit 128 read as "no repository").

## What Could Be Improved
- The agent close at f- could not commit its own fixes; the round-3 fix had to move to g-.
- g-'s checkpoint commit failed with nothing to commit, leaving g- without a closing commit.

## Key Learnings
### Technical Insights
- Git's exit 128 is generic; a fail-open on it needs an independent check (a `.git` entry above the resolved path).

### Process Learnings
- Plan-phase round limits were hit in b, c and d; size caps set before the caller count was known were exceeded.

### Risk Mitigation Strategies
- Existing seal tests kept passing unchanged throughout, as planned.

## Recommendations
### Process Improvements
- Fix the agent-close gate (backlog: "Agent close refuses on the fixes it is meant to carry").

### Tool and Technique Recommendations
- Run a spike on real history before planning a change to integrity checks.

### Future Work
- Agent close refuses on the fixes it is meant to carry (already in BACKLOG).
- `cwf-exec-size` and the empty g- checkpoint commit: added to BACKLOG at this retrospective.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-19
**Sign-off**: Claude Opus 5.5 with the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `bugfix/326-anchor-seal-chain-at-previous-closure-checkpoints`
- Review reports under `changeset-reviews/` and `plan-reviews/` in this task directory
