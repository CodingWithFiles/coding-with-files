# Keep launch ledger readable on reviewer resume - Requirements
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Keep launch ledger readable on reviewer resume.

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
Owner's strikes: not asked, all named

Correct comes first: the ledger decides which run a report belongs to. It is traded against nothing. Simple outranks Efficient as usual: the change should make the reader's rule easier to state than it is now, not add cases to it. No task-specific weighting factors.

## Functional Requirements
A reviewer's **launch line** is the first line in the file for its id, in file order, not by run time. Any later line for the same id is a **resume line**.

### Core Features
- **FR1** (owner-named): Stopping a reviewer and resuming it leaves the launch ledger readable. Every reviewer in it stays attributed to the run its launch line names: the resumed one, whether it is resumed in the same round or a later one, and all the others.
  - *Dropped — purpose*: one resume turns off the late-report check for both review families until the next round opens, and that round then loses the launch records of reviewers still running. *Task*: everything but the wording of a message.
- **FR2** (owner-named): A round whose ledger exists but cannot be read says so and gives the reader's own reason: `malformed`, `oversize`, or `unreadable` (a link, another non-regular file, invalid text, or a failed read). Its documented remedy is right for every one of them. `ledger-absent` is reported only when there is no ledger file. A readable ledger with no entry for this run stays distinguishable from both, and keeps its present remedy.
  - *Dropped — purpose*: FR1 removes the common cause, but a ledger that is damaged, too large or a planted link still sends the reader to register a hook that is already registered. *Task*: the second half of the request.

### User Stories
- **As a** maintainer whose reviewer has stalled **I want** to resume it **so that** I keep its work without weakening the round's other checks.
- **As a** maintainer reading a round's summary **I want** the ledger's real state **so that** I repair the thing that is broken.

## Non-Functional Requirements
None of its own: speed, usability and maintainability are covered by the standing requirements. Security and reliability are the constraints below, which hold today and must go on holding.

## Constraints
- A line added to the ledger never moves an already recorded reviewer to another run, earlier or later.
- Clearing out old lines never changes which run a reviewer resolves to. Its launch line is kept while any line for its id is within retention. (Dropping the later lines instead would leave the reviewer with no record, and a reviewer with no record may join the newest round. Judging each line alone, as today, would leave the resume line to stand as the launch, so the report could be filed under a run it was not launched in.) The cost: once the launch run is past retention its archived marker is gone, so a report from such a reviewer is refused as `late-unplaceable`, not held.
- A line that does not follow the ledger's format still makes the file unreadable. An unreadable ledger never refuses a real report that arrives within the join limit, which is unchanged.
- Recording a launch never blocks or fails a reviewer.
- A ledger written before this change stays readable.
- The verdicts printed for a round do not depend on the ledger's state.

**Accepted limit**: a reviewer whose launch was never recorded, or whose launch line is already gone when it is resumed, is attributed to the run it was resumed in. Nothing in the file can show otherwise.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signal applies: no subtasks.

## Acceptance Criteria
- [x] AC1 (FR1): Given a reviewer launched and resumed in the same run, every reviewer in the ledger resolves to its launch run, and the round's attribution reads `ok`.
- [x] AC2 (FR1): Given a reviewer launched in one run and resumed in a later one, it resolves to the first run, so its report is treated as late, and the other reviewers are unaffected.
- [x] AC3 (FR1): Given a recorded reviewer and a later line for the same id naming any other run, earlier or later, it still resolves to the run on its launch line.
- [x] AC4 (FR1): Given the ledger of AC1 or of AC2, opening the next round keeps every launch line still within retention. Given a launch line past retention and a resume line within it, the reviewer still resolves to its launch run. Given every line for an id past retention, none is kept.
- [x] AC5 (FR1): Given a badly formed line, the ledger is refused as `malformed`, a real report within the join limit is still captured, and the verdict lines are the same as with a healthy ledger.
- [x] AC6 (FR2): Given a ledger that reads as `malformed`, `oversize` or `unreadable`, the attribution line does not read `ledger-absent` and names that reason. Given no ledger file, it reads `ledger-absent`. Given a readable one with no entry for this run, it reads as it does today.
- [x] AC7 (FR2): The reference table gives every attribution value and, for an unreadable ledger, one remedy that is right for every reason and starts with looking at the file. It names a round made up only of resumed reviewers as a cause of the "no entry for this run" value. Every other document matches the table or points to it.
- [x] AC8 (FR1): Every place that states the repeated-id rule, or that an id is not reused across runs, describes the new behaviour: the glossary's launch-ledger entry, the run-attribution section and the code comments. They tell a resume (the same reviewer, the same id) from an id given to a different reviewer, which is still assumed not to happen.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Three rounds. The last raised one choice for the owner, whether to keep the rule that clearing never changes a reviewer's run. The owner kept it, by waiver. AC1 to AC8 are met.

## Lessons Learned
Two rules on one file, reading and clearing, have to be stated together: the reading rule alone would have been undone by the clearing.
