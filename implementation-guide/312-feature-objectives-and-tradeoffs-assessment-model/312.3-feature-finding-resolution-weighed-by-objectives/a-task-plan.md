# Finding resolution weighed by objectives - Plan
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Baseline Commit**: 9eec59239ad1459a6f4034b211f415ad1741250d
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
312 a- § Goal item 5: "before `applied`, the author weighs each finding (useful? what
does it trade? is there a simpler way to meet the concern, preferring one that removes
the failure mode and fits other components or lasts? what could it break, checked
against the code it relies on?); a `declined` resolution with its reason, so declining
is as cheap as applying; chained findings across rounds prompt a step back to the plan's
shape rather than another round."

Inherits 312 c- DD1–DD5 and b- FR1.2/FR1.7.

**Why (intent):** findings are applied without being weighed. In Task 303.3 d- a
one-off chore ran 7 review rounds (14, 13, 6, 7, 7, 6, 6 findings), every finding
`applied`, each round's fixes causing the next round's findings, and a simpler shape
never examined (312 a- § Why). Today the only way not to fix a finding below the round
limit is `backlog` (an entry) or `raised` (the owner stops the phase), so applying is the
cheapest choice by a wide margin.

**Explicit request:** the § Goal item quoted above, in full (backlog entry
`-Lx6bjfn-ttHY_LVc2Z-Cw`, owner, 2026-11-24). Its named deliverables:
1. a weighing step before `applied`, asking the four questions;
2. a `declined` resolution with its reason, as cheap as `applied`;
3. a step back to the plan's shape when findings chain across rounds.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Before a finding is resolved, the author is asked the item's four questions, and
      the answer that decides the resolution is on record beside it.
- [ ] Below the round limit an author can decline a non-security finding with a recorded
      reason, in the same number of steps as applying it, and the phase still closes
      without the owner.
- [ ] A security finding cannot be declined; its existing owner settlement is unchanged.
- [ ] When a round's findings arise from the previous round's fixes, the author is told
      to reconsider the plan's shape before another fix round, and what was decided is
      on record.
- [ ] Replaying Task 303.3 d-'s recorded findings under the new step yields fewer
      `applied` and at least one decline with a reason (312's 5th criterion, this
      subtask's share).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1.5 h · c Design: 2 h · d Implementation plan: 1.5 h
- e Testing plan: 1 h · f Implementation: 4 h · g Testing: 1.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 12.5 h
**Complexity**: Medium
**Dependencies**: `cwf-record-finding-resolution`; the closure/at-limit logic in
`CWF::TaskState`; the Author Response vocabulary in `plan-review.md`; the flag glossary
entries; the five phase skills' Step 8a; Task 303.3 d-'s review records.

## Major Milestones
1. **Weighing step**: the four questions sit before every resolution, in one place the
   phase skills cite.
2. **Cheap decline**: a recorded decline with a reason, settled without the owner, below
   and at the limit; security excluded.
3. **Step back**: chained findings send the author to the plan's shape, not another
   round.
4. **Measured**: 303.3 d- replay shows fewer applied and a decline.

## Risk Assessment
### High Priority Risks
- **Declining becomes the easy way out of correctness or security findings.**
  - **Mitigation**: security findings are never declined and keep the owner gate
    (312 c- DD4, "security is not cut on usefulness alone"); a decline names the objective
    it trades.
- **Closure-gate change breaks existing tasks' records**: the gate reads `resolutions`
  and Author Response lines that existing tasks already carry.
  - **Mitigation**: the old values keep their meaning; tests cover old and new records.

### Medium Priority Risks
- **The weighing step adds turns instead of removing them.**
  - **Mitigation**: the answers go in the Author Response line the author already writes;
    no new file or record per finding unless b- shows one is needed.
- **Overlap with 312.2** at lens conflicts: a conflict is settled by declining one side.
  - **Mitigation**: this task supplies the decline; 312.2 owns how a conflict is detected
    and graded. b- states the boundary.
- **Overlap with "Decide the Task 304 review-round recommendations"**: its decision 3
  (gold-plating by class, "can this be removed?") and candidate 2 of the borrowing
  entry ("declined: nit").
  - **Mitigation**: b- states which parts this task delivers; the decisions stay with
    that entry (312's backlog note).

## Dependencies
- 312's model: `.cwf/docs/conventions/standing-requirements.md` § Applying the model.
- Task 304's report as evidence for chained findings.

## Constraints
- Perl core modules only; hash-tracked files refreshed in the same commit.
- Inherits 312 c- DD1–DD5: the objectives are cited by name; security is owner-settled.
- No compatibility layer beyond keeping old resolution values readable.

## Open Decisions
- Is `declined` a new flag value, or is `dropped` widened to all rounds with its reason?
- Where are the weighing answers recorded: the Author Response line, the `resolutions`
  record, or both?
- Does a decline below the limit close the phase without a fix round, or does the next
  round still run if anything was applied?
- What signals "findings chain across rounds": the author's judgement, a recorded link
  from a finding to the fix that caused it, or a count?
- What does the step back require: a recorded decision, a plan edit, or the owner?
- Which v2.x formats take the new value (v2.1 tasks keep no rounds in b-/c-)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — about 12 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Three deliverables, one
      concern: how a finding is resolved.
- [ ] **Risk**: Are there high-risk components that need isolation? The closure gate,
      but it is the subject, not separable.
- [ ] **Independence**: Can parts be worked on separately? Not usefully; the step back
      and the decline share the record.

0 of 5 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
