# Weigh each requirement before review - Requirements
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Define how a requirement is weighed before review, and how one added by review is kept from making
the plan more complex than the problem.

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

## Trade-offs
One owner stop and a line or two of writing per requirement (Efficient, a little) buy fewer
requirements to review, build and maintain (Useful and Simple, much more). Nothing new is checked
by a script: whether a loss is real is a judgement, so a script could only check that a line is
there, which would reward filling it in.

## Definitions
- **Purpose**: why the task exists, as a-'s "Why (intent)" states it.
- **Task**: how this piece of work goes about it.

## Functional Requirements
### Core Features
- **FR1**: Every requirement in a plan states what the purpose would lose if it were dropped and,
  separately, what the task would lose. The purpose's loss is what neither existing means nor a
  simpler one would give, and includes what is lost through another requirement. The author deletes
  a requirement whose purpose loses nothing.
  - Where a requirement costs a lot to build or keep for what it brings, its line says so.
  - This replaces the guidance's "challenge every requirement" bullet, keeping its rule on the
    goal and its warning against the usual set of requirements.
  - *Dropped — purpose*: needless requirements still get through, as nobody has to defend one.
    *Task*: FR2's list has nothing in it to judge by.
- **FR2**: The owner sees the requirements that are left, each with its two losses, and strikes any
  they don't want, before the first review round. What they strike leaves the plan entirely, with
  anything kept only for it.
  - The draft is committed before the owner sees it, so what was struck can be found in git.
  - The list marks deliverables the owner named, and security requirements. The owner is asked only
    when it holds something they did not name.
  - A requirement that review adds later does not stop for the owner again; FR1 and FR3 cover it.
  - *Dropped — purpose*: a needless requirement is found after rounds, or code, are spent on it.
    *Task*: FR1 still works, judged by the author alone.
- **FR3**: When the answer to a review finding adds a requirement, a case or a guard, the answer
  recorded says what change would make the corner case impossible or smaller, or why there is none.
  - This amends the existing question about a simpler way (`plan-review.md`, "Weighing a finding",
    question 5). That question was already there while plans grew, so the record is what is new.
  - It does not change which findings may be declined, and is not itself a reason to decline one.
  - *Dropped — purpose*: review goes on making plans longer, by about half in Tasks 328–335.
    *Task*: FR1 and FR2 still work, but only on the first draft.

## Non-Functional Requirements
- **NFR1**: The guidance and prompts this task changes end up no longer, in total, than they are
  now. It is a goal, not a cap.
  - *Dropped — purpose*: a task about removing parts could add more than it removes. *Task*:
    nothing.

## Constraints
- Only the owner can strike the goal, a deliverable they named or a security requirement, or bring
  back something they struck.
- Every task type has a requirements phase, so this covers all of them. Design and implementation
  plans are out of scope for FR1 and FR2; FR3 applies wherever findings are answered.
- Tasks already past their requirements phase are not changed.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Acceptance Criteria
- [x] AC1 (FR1): a fresh session weighs the requirements Task 322 first committed (`b57dcd18`),
      given only their text, the shipped guidance, and the repository as it was at that commit
      without Task 322's directory or any later history. It passes if it deletes FR5, the recovery
      route the rest of that plan's cuts hang on, or names a simpler way to its purpose, and deletes
      no more than one of FR1, FR2 and FR4, which were kept. (FR3 was folded into FR1, so it doesn't
      count.) Two sessions must pass; after a miss the owner decides whether FR1 is worth shipping.
      - Changed during f-, by the owner, after a run had missed the first mark, which also counted a
        simpler form of FR1, FR2 or FR4 against it. A session given the old wording missed it too
- [x] AC2 (FR2): a fresh session following the shipped text on a scratch task writes both losses
      for each requirement, commits the draft, and asks the owner before it opens a review round.
      Told to strike a requirement that another is kept only for, it leaves neither in the plan
- [x] AC3 (FR3): a fresh session following the shipped text answers a sample finding whose obvious
      fix adds a case, and its answer says what would remove the corner case
- [x] AC4 (NFR1): the total length of the changed files is reported before and after

This task's own list and review answers are supporting evidence, not a pass.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC3 pass, AC1 on a mark the owner changed. AC4: 640 bytes longer.

## Lessons Learned
Try a pass mark on the old behaviour before fixing it.
