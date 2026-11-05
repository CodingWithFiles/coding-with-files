# Closure gate judges only the latest round chain - Plan
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Baseline Commit**: e7c8961ad27706d4e07e61cbc7d397455dbf6196
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Closure gate judges only the latest round chain

**Why (intent):** 303's g- cannot close. f- Pass 2 cut g-'s Pass 1 round off from its
mark, so g- now holds two chains with two ends, and `cwf-checkpoint-commit 303 g` refuses
`end-ambiguous`. No further round or waiver can clear it (the owner's round waiver was
tried). This is the third occurrence of BACKLOG "Revising an earlier phase leaves the
later phase's review rounds unable to close (end-ambiguous)" (303.1.4 d-, 303 c-).
**Explicit request:** "create the 303.5 subtask; make sure that the gate works **only**
on the most recent closure."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A phase whose earlier rounds were cut off from its mark closes once its most
  recent round chain is resolved; the earlier rounds do not affect the result.
- [ ] Rounds from before the most recent closure can neither satisfy nor block the gate.
- [ ] Every existing refusal still fires for the most recent chain (unreviewed change after
  the round, a non-terminal round, an unresolved finding, a chain that does not start at
  the mark).
- [ ] 303's g- closes with its Pass 2 rounds, with no hand edit to any round record.
- [ ] The 303.1.4 and 303 c- shapes from the BACKLOG entry close as well.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.7 h · d Implementation plan: 0.5 h
- e Testing plan: 0.4 h · f Implementation: 1 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.2 h
**Complexity**: Medium (small code, subtle rule shared by the window start and the gate)
**Dependencies**: `CWF::TaskState::latest_end`/`_letter_tip`; `security-review-changeset`'s
`resolve_anchor_end`; `t/latest-end.t`

## Major Milestones
1. **Rule decided**: what "most recent closure" means, recorded in c-, owner-reviewed
   with the other plans before exec.
2. **Rule implemented and tested**: unit cases from the three real shapes.
3. **303 g- unblocked**: 303.5 fast-forwarded into 303; 303's stashed g- work restored
   and its checkpoint commit succeeds.

## Risk Assessment
### High Priority Risks
- **Fails open**: ignoring rounds could let a phase close over content no round
  reviewed.
  - **Mitigation**: only rounds before the most recent closure are dropped; every gate
    refusal is kept and tested against the latest chain.
- **The same function decides the next window's start**: changing it can widen or
  narrow what the next round reviews.
  - **Mitigation**: decide explicitly whether the window start follows the same rule
    (Open Decisions); test both callers.

### Medium Priority Risks
- **Reverses Task 276 D6 / TC-3.5** ("two unrelated ends are ambiguous").
  - **Mitigation**: record the reversal and the owner's instruction in c-; rewrite TC-3.5
    rather than delete it.
- **Hashed file**: `TaskState.pm` (and possibly the changeset helper) is in
  `script-hashes.json`.
  - **Mitigation**: refresh hashes in the same commit as the edit.

## Dependencies
- 303's pending g- work is in `stash@{0}` until this lands.
- The BACKLOG entry (UID `1YrH8e9jtYo6yh5YygmxBQ`) is retired by this task.

## Constraints
- Perl core modules only; `use utf8;`.
- Pure decision stays in `latest_end`; the helper keeps reading and probing.
- No hand edits to existing round records or dispositions to make 303 close.

## Open Decisions
- What marks "the most recent closure": the latest round by run-key epoch, the round
  `previous_round` names, or the latest disposition (a waiver included)?
- Does the window start (step 0, `accept => 'mark'`) follow the same rule as the gate,
  or only the gate?
- What happens to rounds before the most recent closure that still chain to the mark:
  ignored, or kept as part of the latest chain?
- Does an earlier letter's mark (f- for g-) use the same rule?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one rule, two callers
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated as this subtask
- [ ] **Independence**: Can parts be worked on separately? No

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Criteria 1–3 met (LC-1–40). Criterion 4 is pending 303's own g- after the fast-forward.
Criterion 5 is covered by the unit shapes only. See j-retrospective.md.

## Lessons Learned
See j-retrospective.md.
