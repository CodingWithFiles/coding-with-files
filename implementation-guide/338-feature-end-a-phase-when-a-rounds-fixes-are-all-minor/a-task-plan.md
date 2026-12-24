# End a phase when a round's fixes are all minor - Plan
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Baseline Commit**: 4c8f241554b4968e17fa4ef678e14dce7722ce77
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
When every fix a review round led to is minor, the phase ends there, with no further round in that phase.

**Why (intent):** a fix opens another round of up to six reviewers, however small the fix. After a round whose applied
findings were all minor, the next round rarely finds anything important, so most of those rounds cost tokens and time
and change nothing that matters. The next reviewed phase can check the fixes, as it already does at the round limit.
**Explicit request:** "Should a review round end the phase when every finding applied is minor? Security findings and
the testing phase would be exempt. I'd adopt it.`; yes, please create a task to do this"
**Useful?** Yes, if it adds little. The alternative is to go on paying for a round after every small fix.
- "a review round end the phase when every finding applied is minor": costs one more condition in the decision that
  already ends a phase at the round limit, and the text that describes it.
- "Security findings and the testing phase would be exempt": costs nothing extra to run. No reviewed phase follows
  testing, so a fix made there would never be reviewed.

**Existing code touched:** the limit decision in `.cwf/lib/CWF/TaskState.pm` and what reads it (`Seal.pm`,
`workflow-manager control`, the status walk, `cwf-manage validate`, `security-review-changeset`), perhaps
`cwf-record-finding-resolution`, the glossary, `plan-review.md`, the skills that describe the fix round, and their tests.

**Measured on 2026-12-23**, by the heaviest finding applied in a round. "Important next" counts the following rounds
that found something important:

| | Tasks 313–327 | Tasks 328–335 |
|---|---|---|
| Important next, after a round with an important fix | 109 of 139 | 21 of 38 |
| Important next, after a round with minor fixes only | 5 of 33 | 1 of 10 |

The one case in the later set was a scan failure that did not stop the check (Task 331, implementation plan).

## Success Criteria
- [x] A phase whose latest round led only to minor fixes can close with no further round and no owner act
- [x] A round that led to an important fix, or to any fix of a security finding, still needs another round or the owner,
      as today
- [x] The testing phase and the retrospective behave as today
- [x] The next reviewed phase's reviewers are given the fixes, and are told that no round has reviewed them
- [x] A finding counts as minor unless a recorded weight says it is important (the owner's answer in b-, which
      replaced "whose weight cannot be told counts as important")
- [x] Phases that are already closed stay closed, and `cwf-manage validate` passes on them

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks; based on Task 333's measured 2.2 h, which changed the same gate, and Task 336's 1.0 h):
- a Planning: 0.2 h · b Requirements: 0.2 h · c Design: 0.3 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.5 h · g Testing: 0.1 h · h Rollout: 0.0 h
- i Maintenance: 0.1 h · j Retrospective: 0.1 h · **Total**: 1.8 h

**Complexity**: Medium
**Dependencies**: none outside the repository

## Major Milestones
1. **Weight settled**: where the weight of a finding is read from, and what happens when it is missing
2. **Rule in place**: the gate, `control`, the status walk and `validate` give one answer for the same round
3. **Shown to hold**: tests cover each exemption, and every past round is read under the old and the new rule

## Risk Assessment
### High Priority Risks
- **An important fix is called minor to avoid a round**: the author judges the weight, and now gains by a low one.
  - **Mitigation**: decide in requirements whose weight counts when the reviewer's and the author's differ.
- **A minor fix breaks something and nothing notices**: the next reviewed phase is the only check left.
  - **Mitigation**: its reviewers must be given the fix and told it is unreviewed; test that they are.

### Medium Priority Risks
- **Two readers of a round disagree**: the gate lets a phase close and `validate` then reports it.
  - **Mitigation**: one decision that every reader asks, as at the round limit.
- **Old rounds are read differently**: many hold no weight, or were closed under the old rule.
  - **Mitigation**: read every past round under both rules and compare.

## Dependencies
- None external

## Constraints
- Core Perl modules only
- The files involved are hash-tracked, so each edit refreshes its hash in the same commit
- Tasks in the older workflow format (v2.1) keep their own rule
- Out of scope, each its own decision: a written reason for applying a minor finding, and "Agent backlog flag settles
  a security finding below the round limit"

## Open Decisions
- Where is the weight read from: the reviewer's grade, the author's judgement, or both? Which counts if they differ?
- Is the weight read from the report's text, or stored with the finding's flag?
- Does a privacy finding, which has no weight, keep today's rule?
- Are the fixes made before or after the phase's closing commit? At the round limit it is after.
- May the author still choose another round when every fix is minor?
- Does a phase that closes this way show in the status walk as it does at the round limit, or under its own name?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, a few hours
- [ ] **People**: no
- [ ] **Complexity**: no, one rule and its readers
- [ ] **Risk**: no, the change is one decision with an existing pattern
- [ ] **Independence**: no

No signals, so no subtasks.


## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All six criteria are met.

## Lessons Learned
Measuring the rounds first showed that the rule was worth having.
