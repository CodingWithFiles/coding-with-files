# Find the previous reviewed plan phase by rule - Requirements
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Find the previous reviewed plan phase by rule.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

**A solution no more complex than its problem.** State the problem, constraints included; a solution more complex than that is probably wrong. Precedent does not change this. We keep doing things the way we have (code, data and record shapes, conventions, and the methods we work by, CwF's own included) only while the evidence supports it. Evidence against includes code that exists only to manage a pattern's own side effects, repeated defects of one class, and cost that grows with each new instance. Consistency is a benefit weighed under Simple, never a substitute for judging the pattern.

## Trade-offs
None of note: one rule replaces a table, so Correct, Simple and Efficient all gain.

Owner's strikes: not asked; the owner gave the rule (FR1), and approved the document change and the test (FR2, FR3) as the agent proposed them

## Functional Requirements
### Core Features
- **FR1**: A plan's reviewers are given the review of the nearest earlier phase, among the reviewed plan phases (`b-`, `c-` and `d-`), that the task has. If there is none, or it has no review, they are told so, as now.
  - *Dropped — purpose*: chore and hotfix reviewers stay without the earlier review. *Task*: everything.
- **FR2**: `plan-review.md` states the same rule in one line, in place of its table, and nothing there or in the script still calls the lookup a table.
  - *Dropped — purpose*: the document says the old behaviour is right, and the next reader restores it. *Task*: the script and document disagree.
- **FR3**: A test covers a chore with a reviewed `b-` and no `c-`, and checks that `d-` is given the `b-` report.
  - *Dropped — purpose*: nothing today; the bug can come back unseen, as it was missed before. *Task*: no proof of the fix.

"The task has" means the phase is in the task's [phase set](../../.cwf/docs/glossary.md#phase-set), whatever files are there. A design phase that was never reviewed, or whose file is missing, is still the previous phase: its absence of review is reported, and the requirements review is not passed off as the design's.

## Non-Functional Requirements
None of its own.

## Constraints
- The wording reviewers receive does not change
- v2.1 tasks read the same table through a lookup of their own, and get the same rule

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

None applies.

## Acceptance Criteria
- [ ] AC1 (FR1, FR3): in a chore, v2.2 or v2.1, each of `d-`'s reviewers is given what `b-`'s last round recorded for it, which is the report's path where it had findings; the same tests fail on the present code
- [ ] AC2 (FR1): in a task with a design phase, each of `d-`'s reviewers is given what `c-`'s last round recorded for it; when `c-` has no review, `d-` is told none exists, even if `b-` was reviewed
- [ ] AC3 (FR1): `b-`'s reviewers are told there is no earlier phase
- [ ] AC4 (FR2): `plan-review.md` states the rule; neither it nor the script lists which phase precedes which, or calls the lookup a table

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1 to FR3 are delivered.

## Lessons Learned
Say who proposed a requirement before writing that the owner named it.
