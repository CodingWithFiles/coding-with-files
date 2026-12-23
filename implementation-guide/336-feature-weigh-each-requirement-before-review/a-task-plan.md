# Weigh each requirement before review - Plan
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Baseline Commit**: abd0437cd5f2f3812000b75d5fc4a719977532b6
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Decide whether each requirement should exist before review rounds are spent perfecting it, and
make review simplify requirements rather than only add to them.

**Why (intent):** A requirement that isn't needed adds complexity to every later phase, and it is
cheapest to delete before anything is built on it. Requirements review makes plans more correct
but seldom smaller. In Tasks 328–335, from first draft to close:
- functional requirements went from 46 to 53, and requirement text from 569 to 886 lines; no
  plan got shorter
- about 30 of 204 review findings cut or merged anything (a rough count, made by reading them)

Large cuts came late. Task 322 went from 12 requirements to 5 after a recovery route had been
built in full, and its second pass changed +319/−755 production lines.

**Explicit request:** The owner said yes to a task for the first three items, which were proposed
in the conversation, and added the last two:
1. "Each drafted requirement gets one line saying what is lost if it's deleted. If the answer is
   weak, it goes."
2. "You see that short list **before** the first review round and strike what you don't want"
   ("you" is the owner)
3. "track requirements struck before review and requirements removed after the plan closes"
4. "we also need to make sure we separate out "purpose" from "task"; how would dropping a
   requirement affect, respectively, both purpose "the why" and task "the how"."
5. "when a reviewer suggest adding a requirement that we **always** consider how we can do it in a
   way that reduces and/or removes corner cases; "if a solution is more complex than the problem
   then you're probably doing it wrong"."

**Useful?** Costs a little more writing in each requirements plan, one owner stop per task that
has one, and more text in prompts that are read every time. The alternative is to go on relying on
the improvements reviewer, who is already asked whether fewer requirements would do; the figures
above are the result of that.
- "one line saying what is lost if it's deleted": a line or two per requirement. Without it, nobody
  has to defend a requirement until a reviewer happens to challenge it.
- "You see that short list before the first review round": one owner stop. The alternative, the
  owner reading the whole plan, costs more and comes after the rounds are spent.
- "track requirements struck … and … removed after the plan closes": worth having only if it is
  nearly free. The alternative is to work both counts out from git history when they are wanted,
  as was done for the figures above. The owner struck this item on 2026-12-23, before `b-`'s
  first review round, in favour of the alternative.
- "separate out "purpose" from "task"": costs nothing beyond the first item, as it says what that
  line must answer. A requirement can matter to how the task is done and do nothing for why.
- "always consider how we can do it in a way that reduces and/or removes corner cases": some
  thought per added requirement. The alternative is today's habit of answering each corner case
  with another clause and another test.

**Existing code touched:** the requirements phase's skill, guidance and template; the plan-review
guidance and the rules reviewers share; possibly the requirements reviewers' own definitions. The
standing-requirements block is not expected to change.

## Success Criteria
- [x] In a new requirements plan, a reader can see for every requirement what dropping it would
      cost the purpose and, separately, what it would cost the task
- [x] The owner can strike requirements from a list short enough to read in a minute or two,
      before any review round is spent on them, and a struck requirement leaves nothing behind in
      the plan
- [x] When a finding asks for a new requirement or case, the record shows that a way to remove the
      corner case was weighed first, and what it was
- [x] This task's own requirements plan goes through the same weighing, and the result is reported

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.4 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 0.5 h · g Testing: 0.3 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.2 h · **Total**: 2.5 h
**Complexity**: Medium
**Dependencies**: None outside this repository

## Major Milestones
1. **Requirements weighed**: this task's own requirements go to the owner as a short list first
2. **Guidance changed**: authors, reviewers and whoever resolves findings all get the new questions
3. **Shown to work**: a trial on a past plan with a known late cut (Task 322's) shows whether the
   weighing would have flagged what was later removed

## Risk Assessment
### High Priority Risks
- **The cure adds what it is meant to remove**: more prompt text, another stop and another record
  are themselves complexity.
  - **Mitigation**: replace or shorten existing text where possible, state the net size, and apply
    the same weighing to this task's own requirements.
- **The lines become ritual**: every requirement gets a plausible sentence and nothing is struck.
  - **Mitigation**: a weak answer has to mean deletion by the author, before the owner sees the
    list. The Task 322 trial tests whether weak ones can be told from strong ones.

### Medium Priority Risks
- **A needed requirement is struck**, a security one above all.
  - **Mitigation**: the purpose line states the loss. The standing rule that security is not cut on
    usefulness alone still binds, and security requirements are marked in the list.
- **"Remove the corner case" becomes a reason to decline a real defect.**
  - **Mitigation**: the question is how to fix it, not whether to; a defect still has to be fixed.

## Dependencies
- None external

## Constraints
- The goal and the owner's named deliverables are not up for striking, only the requirements that
  serve them.
- Changes to integrity-tracked files get their hash refreshed in the same commit.
- British spelling, and no names or private details in committed files.
- Out of scope: ending a phase after a review round with only minor findings. That is a separate
  proposal the owner has not decided.

## Open Decisions
- Where does the weighing live: in the plan file for good, or only in the list the owner sees?
- Does it cover acceptance criteria and non-functional requirements, or functional ones only?
- How does the owner strike items: a question dialog, a reply in chat, or an edit to the file?
- What happens when a requirement is added after the list has been seen: is the owner asked again?
- Do task types with no requirements phase get any of this?
- Where does the corner-case question go so that it is always asked: with the reviewer who proposes
  the addition, with whoever resolves the finding, or both?
- Does it apply to the design and implementation plans too, or only to requirements?
- Is any of it checked by a script, or is it guidance only?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no; weighing at drafting and weighing at review are two uses of one question
- [ ] **Risk**: no
- [ ] **Independence**: the two could ship apart, but they change the same few files

One weak signal, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four criteria are met. This task's own requirements went from six to four, by the owner's strikes.

## Lessons Learned
Weigh the task's own requirements by the rule it is adding: that found two to strike before any review.
