# Objectives and tradeoffs assessment model - Retrospective
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-25
- **Review Anchor**: 655f29bfbb23ee7d715fc49694902c42a0976a42

## Executive Summary
- **Duration**: 7.0 active hours on 312's own phases against 28 estimated. The
  subtasks' hours are in their own j- files.
- **Scope**: all seven requested items delivered, across 312 (items 1–2 and the
  design-priority retirement) and 312.1–312.4 (items 3–7). Splitting into subtasks was
  the owner's decision at g-.
- **Outcome**:
  - CwF now judges decisions against four ranked objectives: Useful, Correct, Simple
    and Efficient.
  - Plans state what they trade, and reviewers grade each finding by objective.
  - Authors can decline a finding with a reason, and an exec's size is checked against
    the plan's estimate.
  - Replaying the Task 303.3 d- round: 13 of 14 findings applied and 1 declined, and
    step-back answers named the change of shape that 303.3 found only at round 4
    (312.3 g- TC-13).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 312` on 2026-11-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 1 | 0.2 | −0.8 |
| b Requirements | 3 | 0.5 | −2.5 |
| c Design | 4 | 0.3 | −3.7 |
| d Implementation plan | 3 | 0.1 | −2.9 |
| e Testing plan | 2 | 0.0 | −2.0 |
| f Implementation | 10 | 0.3 | −9.7 |
| g Testing | 4 | 0.4 | −3.6 |
| h Rollout | n/a | 0.0 | – |
| i Maintenance | n/a | 0.0 | – |
| j Retrospective | 1 | 0.0 (open) | – |
| Unattributed | – | 5.1 | – |
| Total | 28 | 7.0 (j- open) | −21.0 |

- **Variance**: a- estimated all seven items as one task. Items 3–7 then moved into
  312.1–312.4, so 312's own phases carried only the convention, the rename and the
  design-doc change. The per-phase figures are therefore not comparable with the
  estimate. Unattributed time is not split by the tool.

### Scope Changes
- **Additions**:
  - The subtasks 312.1–312.4, created at g- (c- DD7). The subtask gate then blocked
    312's g- until all four closed, which c- had missed. The owner chose to keep them
    as subtasks.
  - The g- Pass 2 fix: the step-back refusal message and the CHANGELOG claimed the
    `; reversal:` part was enforced, when the code does not check it.
- **Changes**: the design-priority list was retired rather than placed under the model
  (c- DD5, owner decision).
- **Removals**: none.

### Quality Metrics
- **Tests**: `prove -rQ t/` passes with 180 files and 3793 tests. That is 1 file and
  19 tests more than at 312's first g- run.
- **Defects**:
  - One wording mismatch, found by g- Pass 2's best-practice lens and fixed.
  - The first Pass 2 suite run failed 5 tests. The cause was permission drift
    inherited from the fast-forward checkout, not the code: once `fix-security` was
    run, both files passed.
- **Performance**: n/a for 312 itself; 312.4 measured the size check.

### Size against plan
`cwf-exec-size --task-num=312` gives `no comparison: d- missing`. 312's d- predates the
`## Trade-offs` slot that 312.1 added.

### Overrides
- Agent closes at the round limit (Step 6a):
  - b-: round `7b491f2a07d0-1795509801`, 7 fixes; c- reviewed them.
  - c-: round `a3680ed42568-1795525873`, 2 fixes; d- reviewed them.
- 312 declined no findings.
- Each subtask's overrides are in its own j-:
  - 312.2 b- and d- each closed with a security finding applied, and each was
    reviewed in the next phase.
  - 312.3 f- declined 1 finding.
  - 312.4 declined f- best-practice-7.

## What Went Well
- A single home for the model. The template copier splices the block into each b-,
  and TC-16 keeps the weighing rule in one place.
- Splitting into four subtasks gave each a reviewable window. The final 312 round
  covered 1,139 production lines, almost all of it already reviewed in the subtasks.
- The 303.3 replay confirmed the model on real evidence.

## What Could Be Improved
- c- DD7 planned subtasks at g- without checking the subtask gate. Decomposition
  belongs at a- or c-, where branches can fork from the right base.
- Owner `!` commands were given without the `sleep 1 &&` prefix, and one ff failed
  on `index.lock`. The rule is now recorded for owner commands too.
- The Pass 2 suite started before permission drift was cleared, which cost one
  10-minute run.

## Key Learnings
### Technical Insights
- A doc claim about enforcement is a contract. The best-practice lens caught a
  message that promised a check the code does not make.
### Process Learnings
- Run `cwf-manage validate` before starting the suite after any checkout. Fixtures
  copy working-tree modes.
- A parent that decomposes late waits on every child, so its own g- is re-run.

## Recommendations
### Future Work
- Revisit the 1.5 size factor once several tasks have outcomes (BACKLOG, from 312.4).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-25
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoint commits: `feature/312-objectives-and-tradeoffs-assessment-model-checkpoints`
- Subtask checkpoints: each `feature/312.<n>-…-checkpoints` branch
