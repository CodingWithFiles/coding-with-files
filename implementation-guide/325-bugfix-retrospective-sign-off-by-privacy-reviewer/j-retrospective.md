# Retrospective sign-off by privacy reviewer - Retrospective
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-16

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned, plus FR8 (agent close at the round limit) folded in.
- **Outcome**: j- is signed off by one privacy reviewer; closure and the squash refuse
  until a j seal or the owner's waiver covers j-'s work. f- and g- closed by agent close.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 325` on 2026-12-16 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | -0.3 |
| b Requirements | 0.5 | 0.3 | -0.2 |
| c Design | 0.75 | 0.2 | -0.55 |
| d Implementation plan | 0.5 | 0.3 | -0.2 |
| e Testing plan | 0.4 | 0.0 | -0.4 |
| f Implementation | 2 | 0.7 | -1.3 |
| g Testing | 0.75 | 0.3 | -0.45 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 5.7 | 1.8 (j open) | -3.9 |

- **Variance**: under in every phase; the estimate assumed slower review rounds.

### Scope Changes
- **Additions**: FR8, the closure gate accepting an agent close at the round limit.
  Rounds added an exact-name bookkeeping predicate, a strict mode rule, `work_specs`,
  a newest-round guard and an index check.
- **Removals**: none.
- **Impact**: 189 net production lines against NFR3's 150.

### Quality Metrics
- **Test Coverage**: TC-1 to TC-8 pass; full suite 191 files, 3874 tests.
- **Defect Rate**: one regression made in f- round 2 (a loosened mode rule) and caught
  in round 3.
- **Performance**: n/a.

### Overrides
- NFR3 size cap exceeded (189 vs 150): left for the owner to judge here.

### Code review that did not happen
- Waivers (owner's): b- `879ab78a..d9d65c53`, c- `48a52afc..004c9967`, d-
  `011b96dc..f1160d46` and `0f41ce5e..e3a37382`, g- `7fb348e7..39f56d78` (the second
  skill patch). b-, c- and d- predate FR8 and stand; g-'s was the owner's choice to
  apply two minor findings after the round limit.
- Agent closes: f- at round 3; its 7 applied fixes were reviewed in g- round 1. g- at
  round 3; its 2 applied fixes were the waived skill patch, so not reviewed.

## What Went Well
- FR8 worked live: f- and g- closed without waivers where b-, c- and d- needed them.
- Reviewers caught a real regression (round 2's mode loosening) a round later.

## What Could Be Improved
- The skill change was planned for j-, which cannot carry non-bookkeeping work; it
  cost g- its third round and a waiver.
- NFR3 was set before three rounds of hardening on a security gate.

## Key Learnings
### Technical Insights
- A literal pathspec matches files under a same-named directory; a name test needs an
  exact match.

### Process Learnings
- Owner patches to `.claude/skills` belong before the last reviewed exec round.

### Risk Mitigation Strategies
- Testing a fix against the original intent catches a loosening one round later.

## Recommendations
### Process Improvements
- Plan any skill patch inside f-, not j-.

### Tool and Technique Recommendations
- None.

### Future Work
- None new.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-16
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files and review rounds under this task directory; checkpoints branch after the squash.
