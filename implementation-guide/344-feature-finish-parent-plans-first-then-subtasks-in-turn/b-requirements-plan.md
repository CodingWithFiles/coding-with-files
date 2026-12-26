# Finish parent plans first, then subtasks in turn - Requirements
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Finish parent plans first, then subtasks in turn.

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
`Correct` outranks `Simple` by the usual 3–30× in one place: a parent's exec entry gains a second
condition, and every new plan must say which subtasks it plans, or none, in a form code can read.
Elsewhere `Simple` wins: one rule in one place, and an out-of-order subtask costs a sentence, not an
approval. No task-specific weighting.

Owner's strikes: none

## Functional Requirements
Terms used below:
- A parent's **planning** is its phases `a-` to `e-`, those of them its task type has. It is
  **finished** when each of them is closed. Where that cannot be determined, it counts as not
  finished.
- A **planned subtask** is one that the parent's **record** names: the part of its plan that lists its
  planned subtasks, or says there are none.
- A subtask has **ended** when the present subtask gate no longer holds its parent for it: Finished,
  Skipped or Cancelled throughout.
- A subtask is **settled** when it is in this checkout and has ended. One that is only on its own
  branch is not settled, whatever its status there. This is the one test used below.
- An **out-of-order subtask** is one created while its parent's planning is not finished, or while another
  subtask of the same parent, in this checkout or on a local branch, is not settled, or while the branch
  of another is checked out. Where the branches cannot be read, it counts as out of order. A subtask created during the parent's exec phases is not
  out of order for that reason.

### Core Features
- **FR1**: CwF's shipped guidance states one order for a decomposed task, in one place: finish the
  parent's planning; then create, carry out, end and merge each subtask before creating the next; then
  start the parent's exec phases. It gives the reasons (a subtask's scope comes from its parent's plans;
  CwF does not support concurrent tasks) and says that only a strong benefit justifies an out-of-order
  subtask, with an example of one.
  - *Dropped — purpose*: the order would stay in the owner's head. *Task*: its goal, which the owner
    named.
- **FR2**: No other shipped text contradicts FR1: none gives parallel work as a reason to decompose, or puts
  creating a subtask before the parent's planning phases. Each file or skill that suggests creating a
  subtask while the parent is being planned links to FR1's rule once; a single mention is edited only
  where it contradicts the order.
  - *Dropped — purpose*: an agent that reads the skill in front of it, and not the guide, would still
    create subtasks straight after `a-`, as in Task 323. *Task*: a deliverable the owner named.
- **FR3**: A parent is held out of its exec and later phases while any planned subtask is not settled. This
  adds to the present rule, that no created subtask may be unfinished, and applies everywhere that rule
  applies, the phase commit and the squash included.
  - The refusal names each such subtask and says whether it is unfinished or not in this checkout. For
    the second it says to merge its branch if it has one, and otherwise to create or drop it (FR6).
  - A new plan starts with its record unfilled. A record that is unfilled, or is recognisable but
    damaged, refuses with the cause.
  - A plan with no record at all, as every plan made before this change, behaves as today.
  - What is printed from the record is first checked to be safe to show to an agent; what fails the
    check is withheld, not repaired.
  - *Dropped — purpose*: a parent's exec could start on part of its subtasks, as in Task 302, with only
    the owner to notice. *Task*: a deliverable the owner named.
- **FR4**: The next step CwF names is the right one. When a subtask ends while its parent is still being
  planned, it names the parent's open planning phase. When the parent's planning is finished, and each
  time one of its subtasks ends after that, it names the first subtask that the gate holds the parent for, with the same
  advice as FR3's refusal: one that exists, planned or not, before a planned one still to be created. It
  names the parent's exec only when the gate would let the parent in. After a subtask it comes after the existing
  squash and merge suggestion, does not replace it, and takes that subtask as merged. When the record is
  unfilled or damaged, no next phase is named and the cause is given. A plan with no record gets the
  same next step as today.
  - *Dropped — purpose*: little that is unsafe, as FR3 still refuses; but CwF itself would name the
    parent's exec after `e-`, and "Task complete" after a subtask's `j-`, both against its own rule.
    *Task*: the first half is part of a deliverable the owner named (`control`); the second is not.
- **FR5**: Creating an out-of-order subtask warns, says which phase is open or which subtask is not settled
  (and to merge it, where it is only on its own branch), names FR1's rule, and needs a reason, which
  stays in the task's committed record. Without a reason nothing is created, and the message says how to
  give one. With one, whatever its merit, the subtask is created. The reason is one line of plain text,
  checked as CwF checks other reasons it records; one that fails creates nothing and says why. Where the
  task stack refuses the creation, it does so first, and no reason is asked for.
  - *Dropped — purpose*: "in the absence of a very strong benefit" and "done serially" would rest on prose
    alone, and nobody could later see why an exception was made. *Task*: a deliverable the owner named.
- **FR6**: The planned subtasks can change after the parent's planning is finished: one dropped, added or
  replaced. Only dropping one that was never created needs a route of its own; FR3's refusal names it,
  and only where the subtask has no branch. One that was created is cancelled, as today. One added is
  put in the record, and holds the parent from then on; one left out of it holds the parent only while it
  is in this checkout. A change of the record alone leaves the planning finished. Every change of the
  record is visible in the task's committed history.
  - *Dropped — purpose*: a subtask that proves unnecessary would hold its parent until someone created it
    only to cancel it. *Task*: nothing else depends on it.

Decision (owner, author's account): a subtask created beside an unfinished sibling warns and needs a
reason, as an early one does; it is not refused, and not left to guidance — context for reviewers;
does not settle a security or privacy finding.

### User Stories
- **As a** maintainer who hands a large task to an agent **I want** it to finish the parent's plans and then
  work through the subtasks in turn **so that** I need not watch for the wrong order.

## Non-Functional Requirements
None of its own.

## Constraints
- A task that is finished or under way when this change lands keeps working with no edit to its files,
  even where its `d-` describes subtasks in prose or in a table of its own.
- The task stack refuses a new subtask only while another task is on top of it. Checking out the
  parent's branch puts the parent on top again, so the stack does not enforce one subtask at a time;
  FR5 covers that. The stack's own rule does not change.
- FR3 must not deadlock: a subtask may still be created during the parent's exec phases, as the
  present gate allows.
- FR1 and FR3 hold at every level: a subtask that is itself a parent follows the same order.
- Known limit: a new plan whose record is removed whole reads as a plan made before this change, and
  passes. The committed diff shows the removal.
- Core Perl; no new workflow file format version.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Guidance, the gate and creation, all small
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

One signal: no decomposition.

## Acceptance Criteria
- [x] AC1 (FR1, FR2): FR1's section states the order, both reasons and an example. A listed search for every
  mention of creating subtasks or of parallel task work, in the shipped docs, skills, templates and
  messages printed by code, and in `COMMANDS.md`, `README.md`, `DESIGN.md` and `CLAUDE.md`, shows
  each file stating, linking to, or not touching the order, with no mention against it
- [x] AC2 (FR3): with two planned subtasks, the parent is held when neither exists, when only the first
  exists and has ended, and when the second exists but is unfinished; it is let through when both are
  settled. Each refusal names the right subtasks, their state and what to do. One case is repeated for a
  parent that is itself a subtask, and one at the phase commit and at the squash
- [x] AC3 (FR3): an unfilled record, each damaged form that the design lists (a damaged heading or marker
  among them), and an entry holding a control character are refused with the cause and without echoing
  the raw text; a plan with no record passes as before; one that says "none" passes
- [x] AC4 (FR3, constraints): every task directory already in this repository gets the same answer from the
  gate as before the change. With a parent in `f-`, creating an unplanned subtask succeeds with no
  question, and the parent, held while it is unfinished in this checkout, goes on once it is settled
- [x] AC5 (FR4): the named next step is right in each case: after the parent's last planning phase, and after
  the first of two subtasks ends, the next planned subtask; after the last one ends, the parent's exec;
  after an early subtask ends, the parent's open planning phase, even with the record unfilled;
  with a planned subtask only on its own branch, that subtask, with the advice to merge it; with every
  planned subtask settled, or the next one not created, and an unplanned one unfinished, that unplanned
  one; where the branches cannot be read, the owner is asked; with a damaged record,
  no phase and the cause; with no record, the same as today
- [x] AC6 (FR5): from the parent's branch, an out-of-order subtask creates nothing without a reason and says
  how to give one; with a reason it is created with a warning, and the reason is in the committed record.
  This holds for an open planning phase, for an unfinished sibling in this checkout, and for a sibling
  only on its own branch, ended or not. A reason with a line break creates nothing. A parent whose
  planning cannot be determined counts as unfinished, and branches that cannot be read count as an
  unsettled sibling, with the cause given. A subtask in order gets neither the warning nor the
  question. From an ended sibling's branch a reason is needed; from an unfinished one's the task stack
  refuses, and no reason is asked for
- [x] AC7 (FR6): after the planning is finished, a dropped subtask that was never created no longer holds the
  parent, by the route the refusal names, also when it was the only one; for one with an unmerged branch the refusal says to merge it and
  does not offer the drop; one added to the record holds the parent; a replaced one changes which subtask
  holds it. After such a change the next planned subtask is still named and is created without a
  warning, and each change of the record shows in the committed history

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC7 are met. The cases are listed in g-.

## Lessons Learned
Stating what each requirement would lose if dropped left nothing for the owner to strike.
