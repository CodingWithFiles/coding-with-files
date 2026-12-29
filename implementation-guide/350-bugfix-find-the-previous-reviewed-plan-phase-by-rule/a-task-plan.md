# Find the previous reviewed plan phase by rule - Plan
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Baseline Commit**: e22f88d4f4130518009d89face69774bb1a88758
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Give a plan's reviewers the previous plan phase's review, whichever phase that is for the task's type.

**Why (intent):** In a chore or hotfix, the implementation plan's reviewers are told no earlier phase was reviewed, although the requirements were. They cannot see what the last review asked for or what was done about it. A fixed table names design as the phase before implementation, and those two types have no design phase. The backlog entry "Give a chore's plan reviewers the requirements review as the previous phase" records it.
**Explicit request:** "shouldn't we just have a generalised text? "check the output of the reviews from the previous phase review if it exists"?", then "yes, please do it; only stop if there are questions that would be best for me to answer" to this scope:
1. "Script: replace the table with your rule: use the nearest earlier plan phase this task has, if there is one."
2. "`plan-review.md`: replace its copy of the table (line 314) with the same one-line rule."
3. "Test: add a chore with a reviewed `b-` and no `c-`, and check that `d-` gets the `b-` report."

**Useful?** Yes: it restores an input that every chore and hotfix loses today. The cost is a few lines changed in one script. The alternative is to leave those reviewers without the earlier review.
- "replace the table with your rule": a new row for each task type would also work, and would go wrong again when a type's phases change.
- "replace its copy of the table": without it the document would state the old behaviour.
- "add a chore with a reviewed `b-` and no `c-`": one test; the present tests use only a type with a design phase, which is why the bug was not seen.

**Existing code touched:** `.cwf/scripts/command-helpers/plan-round-resolve`, `.cwf/docs/skills/plan-review.md`, `t/v22-rounds.t`, and the recorded hashes

## Success Criteria
- [x] In a task with no design phase, the implementation plan's reviewers are given the requirements review
- [x] In a task with a design phase, every plan's reviewers are given what they are given today
- [x] A first plan phase's reviewers are still told there is no earlier review
- [x] The document and the script state the same rule, and neither lists which phase precedes which

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.05 h · b Requirements: 0.1 h · c Design: 0.1 h · d Implementation plan: 0.1 h
- e Testing plan: 0.05 h · f Implementation: 0.1 h · g Testing: 0.05 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 0.65 h
**Complexity**: Low
**Dependencies**: none

## Major Milestones
1. **Shown to fail**: a test of a task with no design phase fails on the present code
2. **Fixed**: the test passes, and the document states the rule

## Risk Assessment
### High Priority Risks
- None: the value is advice to reviewers, and no gate reads it

### Medium Priority Risks
- **An unreviewed design phase is skipped over**: a rule that looks for any earlier review would give the requirements review as if it were the design's
  - **Mitigation**: settle in requirements which phase counts, and test it

## Dependencies
- None

## Constraints
- Tasks in the v2.1 format use a second copy of the same lookup, in the same script
- Both changed files under `.cwf/` that have recorded hashes need them refreshed in the same commit

## Open Decisions
- Does "previous phase" mean the nearest earlier one the task has, or the nearest earlier one that was reviewed?
- Does the v2.1 path get the same rule?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

None applies.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four criteria are met.

## Lessons Learned
A rule stated in one sentence beat the table the entry proposed to extend.
