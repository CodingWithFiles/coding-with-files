# Plan-phase prompts for objectives and trade-offs - Retrospective
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-25
- **Review Anchor**: 52a1059dee27e56f2b16ae603e0fc76e3cb527e3

## Executive Summary
The four plan phases now ask the author to judge the plan against the standing
requirements before review:
- **a-**: is the task, and each requested deliverable, worth having; which existing
  code does it touch.
- **b-**: one trade-off statement.
- **c-**: stays, changes or goes for each touched item.
- **d-**: what the change spends and buys, plus an expected size in production
  edit-lines, which 312.4 will check.

The wording lives once, in the four hash-recorded phase docs; the templates carry only
slots and pointer comments. Three new subtests guard the slots and the single source.
All checks pass. The change came to 62 production edit-lines against an expected 60.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 312.1` on 2026-11-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.3 | 0.3 | 0.0 |
| c Design | 0.3 | 0.2 | -0.1 |
| d Implementation plan | 0.3 | 0.1 | -0.2 |
| e Testing plan | 0.2 | 0.0 | -0.2 |
| f Implementation | 0.4 | 0.2 | -0.2 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | 0.05 | 0.0 | -0.05 |
| i Maintenance | 0.05 | 0.0 | -0.05 |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.1 | 0.9 (open) | -1.2 |

- **Variance**: under the estimate everywhere. Most of the wall time went on review
  rounds, which ran in parallel subagents and so add little active time. That makes the
  measure advisory here, as the glossary warns.

### Scope Changes
None. The goal and every named deliverable were kept. This task's own d- carries a
hand-made `## Trade-offs` section as a first use, because the task predates the slot.

### Quality Metrics
- Plan review rounds: b- 3, c- 3, d- 2, with 30, 8 and 2 findings, all applied. b- and
  c- ended in an agent close at the round limit, so their last fixes were reviewed by
  the next phase.
- f- changeset review: 3 rounds (4, 2, 0 findings). g- clean.
- Size: 62 measured against 60 expected (+3%).

## What Went Well
- Tests first: the red step failed exactly as d- predicted, once its robustness fix had
  added the two link checks.
- Each round's findings got smaller and more cosmetic, and nothing was reversed.
- The c- design held: no f- finding questioned where a prompt lives.

## What Could Be Improved
- **Fixes that create new findings.** f- round 1's backtick edit dropped two spaces, and
  its d- comment added a copy of the size unit. Each needed round 2. Re-reading the
  edited lines before reopening review would have saved a round.
- **Bare-filename `§` citations.** My first draft cited docs by bare filename with `§`.
  Validate's SECTION_REFS caught that, and misalignment then pointed out that new
  citations should be links. Writing link-form citations from the start would have
  avoided both.
- **Running the suite while editing.** A full suite started during the f- edits failed
  `t/cwf-manage-update-migrate.t` once, because the test copies the live `.cwf/`.

## Key Learnings
### Technical Insights
- `section_of` returns `''`, not undef, for a missing heading. A slot-presence check must
  match content, not test `defined`.
- Pool templates are not hash-recorded. The rule-bearing wording belongs in the hashed
  phase docs, and templates should hold pointers only. This also removes a pattern risk
  the security lens noted.
- Production edit-lines count docs and templates. Only `t/**` and
  `implementation-guide/**` are excluded from the cap.

### Process Learnings
- Preserve before editing held at every round this task.
- Run `prove -rQ t/` only after the working tree is settled; the copy-the-tree tests
  read whatever is on disk at that moment.

### Risk Mitigation Strategies
- The positive control in TC-Q stops the banned-string scan from passing vacuously.

## Recommendations
### Process Improvements
- When applying a fix round's edits, grep the edited lines for punctuation and for
  restated definitions before re-running Step 8.

### Tool and Technique Recommendations
- New cross-doc references: use markdown links from the start, per
  `docs/conventions/cross-doc-references.md`.

### Future Work
- 312.4 reads d-'s `**Expected size**` (one integer, or `unknown: <reason>`) and
  compares it with the measured f- total.

## Status
**Status**: Finished
**Next Action**: Fast-forward into 312, then 312.4
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs-checkpoints`
