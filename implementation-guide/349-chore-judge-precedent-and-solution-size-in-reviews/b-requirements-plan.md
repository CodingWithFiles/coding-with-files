# Judge precedent and solution size in reviews - Requirements
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Judge precedent and solution size in reviews.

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

## Evidence
Counted before these requirements were settled (the entry's fifth change). Every review round after the first, in Tasks 323–348, was classed by a reader who had not done the work, from the reviewers' one-line summaries, with the author's step-back answers removed. A round is a *design repeat* when one of its findings has the same underlying cause as a finding of an earlier round of that phase, and one change to the design would have prevented both.

| Measure | Tasks 323–348 |
|---|---|
| Later rounds with findings | 139, in 86 phases |
| Design repeats, firm | 62 (45%); a further 22 are weak matches |
| Firm repeats by phase | requirements 21, design 16, implementation plan 13, implementation 12 |
| Firm repeats the author answered "no" to | 23 of 39 in Tasks 323–335; 5 of 23 in Tasks 336–348 |
| Round 2 a design repeat, author said "yes", and round 3 found another design repeat | 23 of 27, 17 of them the same cause |

- The entry's reason for its fourth change, that the author does not see the repeat, was true and now mostly is not. What is still true is that seeing it does not remove the cause.
- Limits: one reader, one pass, and summaries cut at 330 characters. How broadly a cause is stated moves the count, so the direction is firmer than the numbers.
- The rounds counted, with class, cause and the author's answer, are in `repeat-rounds.tsv` beside this file. They are every round after a phase's first that kept a findings report, privacy reports aside.

## Trade-offs
- FR1, FR2 and FR3 trade a little `Efficient` (more text in each requirements file and in one reviewer's instructions) for `Useful` and `Simple` (parts that are not needed are questioned before they are built). A repeat costs a round of up to six reviewers; the text costs a few lines. Worth roughly 10×.
- Decision (owner, author's account), taken in the implementation phase: FR2 loses its second question, "what fact does this store, and where else is that fact stored?" It asks for an inventory, most plans store nothing, and duplicated data is one way for a solution to be more complex than its problem, which the first question covers — context for reviewers; does not settle a security or privacy finding.
- The entry's changes were written by an earlier session when Task 322 closed, and the owner approved the entry as a task. An earlier version of this file said that the owner had named each of them.
- Decision (owner, author's account), taken in the implementation phase: FR4 and FR5, the entry's fourth change, are dropped with AC5 and AC6. They had the misalignment reviewer read every reviewer's earlier reports and report a cause that outlasts its fixes. In the trial it named the known cause in 2 of 12 runs, over two wordings. What is lost: only the author's own step-back looks for repeated causes — context for reviewers; does not settle a security or privacy finding.
- Owner's strikes: not asked, all named
- Decision (owner, author's account): requirements reviews ask FR2's question too — context for reviewers; does not settle a security or privacy finding.

## Functional Requirements
### Core Features
- **FR1**: Everyone who writes or reviews a task's requirements, design or plan has the solution-size rule in front of them, in the task's own standing requirements. The rule is the entry's: "**A solution no more complex than its problem.** State the problem, constraints included; a solution more complex than that is probably wrong. Precedent does not change this. We keep doing things the way we have (code, data and record shapes, conventions, and the methods we work by, CwF's own included) only while the evidence supports it. Evidence against includes code that exists only to manage a pattern's own side effects, repeated defects of one class, and cost that grows with each new instance. Consistency is a benefit weighed under Simple, never a substitute for judging the pattern." It takes the place of the weaker sentence on precedent in "Applying the model". That bullet's other rules, on judging and removing existing code, stay in force
  - *Dropped — purpose*: authors outside this repository never meet the rule, and precedent goes on passing as a reason. *Task*: the entry's first change
- **FR2**: In every requirements, design and implementation plan review, the improvements reviewer states the problem in a sentence and the solution's moving parts, and asks: is the solution more complex than the problem, and if so, what is the extra for? "Nothing extra" is a complete answer that raises no finding. The extra is a finding only when the reviewer can name a smaller solution that keeps every stated constraint
  - *Dropped — purpose*: nothing questions the shape of a solution in round 1, where most repeats could be prevented. *Task*: the entry's second change, less its question on storage, with requirements reviews added by the owner
- **FR3**: The improvements reviewer treats a copied pattern as a design choice: it says whether the pattern's known costs apply here, and does not count shared code as reuse when the data behind it is duplicated
  - *Dropped — purpose*: "the last one did it this way" still passes the reviewer best placed to question it, as in Task 322. *Task*: the entry's third change

### User Stories
- **As a** maintainer **I want** a reviewer to ask whether a thing should exist **so that** I am not the first to ask it, three rounds in

## Non-Functional Requirements
None of its own. The standing requirements cover it.

## Constraints
- The author's own step-back answer stays: the flag helper requires it, and it now does most of the noticing
- New text replaces what it overlaps: the improvements reviewer's own questions on simplicity, and the sentence in "Weighing a finding" that a fix more complex than its problem is probably wrong, which names the rule instead
- Tasks already open keep the old standing text. The check at requirements review already explains such a difference, so nothing more is needed

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

## Acceptance Criteria
- [ ] AC1 (FR1): a task created after the change has the rule in its standing requirements, word for word, and the rule is stated in full in one place in CwF's documents
- [ ] AC2 (FR1): the rules on judging and removing existing code can still be found where the documents that link to them point
- [ ] AC3 (FR2, FR3): shown Task 322's design as it was before its first review, the improvements reviewer rejects the third list of records or asks whether it is needed. The old instructions already lead it to reject the list, so this shows that the new text loses nothing, not that it gains. The owner kept the question knowing that
- [ ] AC4 (FR2): shown a design whose parts all answer to its problem, the improvements reviewer raises no finding from the new question

AC3 and AC4 judge a model, whose answers vary. Each case is a real past design or round, chosen and committed before any instruction changes, and shown where nothing in reach says what the right answer is. Each is run three times and passes if two do. On a miss, the wording is changed and every case for that reviewer is run again, once; a second miss goes to the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1 to FR3 are delivered. FR4 and FR5 were dropped by the owner during implementation.

## Lessons Learned
Say who proposed a requirement before writing that the owner named it.
