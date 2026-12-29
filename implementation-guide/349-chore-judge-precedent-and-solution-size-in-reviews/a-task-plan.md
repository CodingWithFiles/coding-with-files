# Judge precedent and solution size in reviews - Plan
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Baseline Commit**: b98f3e817c795bbc7129184aa7921245f0dfdde9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make design and review ask whether a solution is bigger than its problem, and whether a copied pattern deserves copying.

**Why (intent):** Task 322 added a third list of review records because two already existed. Every plan review judged how to fit the list in, and none asked whether it was needed. Three rounds then fixed bugs of one kind, and the author answered "no" to the step-back each time. The owner had to raise the design. The backlog entry "Judge precedent and solution size in design and review" records the failure.
**Explicit request:** "yes, do that as task 349", which takes that entry's five proposed changes:
1. "Replace the "Applying the model" bullet, and add it to the standing block, as: "**A solution no more complex than its problem.** …"" (the entry gives the full wording)
2. "In the c- and d- plan reviews (improvements, misalignment): "State the problem in a sentence, then the solution's moving parts. Is the solution more complex than the problem? If so, what is the extra for?" and "What fact does this store, where else is that fact stored, and can the copies disagree?""
3. "In the improvements lens: a copied pattern is a design choice; say whether its known costs apply here. Reused code does not make duplicated data reuse."
4. "From round 2, the misalignment reviewer gets the previous round's findings and answers the step-back: same bug class? If so, what design makes it impossible? A yes goes to the owner as a design question, not a fix."
5. "First, measure: count past fix rounds whose findings repeated one class, to size the problem before tuning the lenses."

**Useful?** Yes, if the measurement shows the failure recurs. The cost is more text in every task's b- file and in two reviewers' instructions. The alternative is the owner noticing, as in Task 322, after three wasted rounds.
- "Replace the "Applying the model" bullet, and add it to the standing block": the block is read in every task, so each line costs every task. The rule in the owner's own instructions already works for one person, but no designer or reviewer elsewhere sees it.
- "In the c- and d- plan reviews (improvements, misalignment)": two questions for two lenses. Asking one lens only would halve the cost, and is weighed in requirements.
- "In the improvements lens: a copied pattern is a design choice": a sentence or two. The alternative is to let the first change carry it.
- "From round 2, the misalignment reviewer … answers the step-back": the costliest item. It may need code, and each yes stops for the owner. The alternative is the author's own step-back, which Task 312.3 has strengthened since the entry was written.
- "First, measure": a one-off count over records already in git. Without it the fourth item is a guess.

**Existing code touched:** `.cwf/docs/conventions/standing-requirements.md` and what compares against it, the improvements and misalignment plan reviewers in `.claude/agents/`, `.cwf/docs/skills/plan-review.md`, and possibly the step-back check in `cwf-record-finding-resolution`

## Success Criteria
- [ ] The share of past fix rounds that repeated one class of finding is counted, by a method someone else could repeat, before any reviewer's instructions change
- [ ] A new task's author and reviewers have the solution-size rule in front of them, precedent included, without following a link
- [ ] Given Task 322's design as it was first written, a plan review questions whether the third list is needed
- [ ] When a round's findings repeat the last round's class, someone other than the author says so, and the owner is asked about the design
- [ ] Every one of the entry's five changes is made, or the owner has dropped it on the evidence

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: n/a · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 0.4 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 1.6 h
**Complexity**: Medium
**Dependencies**: the preserved review reports in git

## Major Milestones
1. **Measured**: how often fix rounds repeat one class of finding, before the requirements are settled
2. **Rule in place**: the solution-size rule is in the standing block
3. **Reviewers ask**: the plan reviewers ask the new questions, and the step-back is not the author's alone
4. **Shown to work**: a review of Task 322's first design raises the question that was missed

## Risk Assessment
### High Priority Risks
- **The fix is itself bigger than its problem**: more rules and questions, each one read in every task
  - **Mitigation**: measure first; put anything the evidence does not support to the owner to drop; prefer replacing text to adding it

### Medium Priority Risks
- **Reviewers object by habit**: a question asked every time gets a finding every time
  - **Mitigation**: word it so that "no" is a complete answer; run it on a sound design as well as on Task 322's
- **More stops for the owner**: each repeat becomes a question
  - **Mitigation**: use the measured rate to say how many stops to expect
- **Classing findings is a judgement**: the count could be steered by whoever does it
  - **Mitigation**: write the definition of "same class" before counting, and list the rounds counted

## Dependencies
- Review reports kept in git since Task 251; earlier rounds left no record to count

## Constraints
- The standing block is copied into every new task and compared word for word, so tasks already open will differ from the new text
- A reviewer sees only its own lens's earlier report, to keep the lenses independent
- Reviewer definitions load when a session starts, so an edited one can only be tried in a new session

## Open Decisions
- Does the measured rate justify the fourth change, or does the author's step-back, as Task 312.3 left it, do enough?
- If the misalignment reviewer judges the step-back, what does it see: every lens's findings, or only their summaries, given the independence constraint?
- How does its yes reach the owner: through the existing raised flag, or a new route?
- How much of the entry's wording goes in the standing block, and how much stays in "Applying the model"?
- What happens to tasks already open when the block changes?
- Do the exec-phase reviewers need the same questions, given that Task 322's repeats were in f-?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

None applies: the parts share one concern and the same few files.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Criteria 1, 2, 3 and 5 are met. Criterion 4 went with the check the owner dropped on the trial's evidence.

## Lessons Learned
An approved entry approves the goal, not each part of it.
