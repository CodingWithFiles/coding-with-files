# Make privacy acceptance quick and lasting - Requirements
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Make privacy acceptance quick and lasting.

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
<!-- See `requirements.md`, "Trade-off statement". -->
`Correct` outranks `Simple` by the usual 3–30× in FR2 and FR7: one confirmation for several findings must
not become a way to accept something the owner did not see, so the list is built from the scanner's
findings, which costs a scan of the places named. Elsewhere `Simple` wins: two choices replace a free-form
scope. No task-specific weighting.

Owner's strikes: none

## Functional Requirements
Terms used below:
- An **ask** is a point where CwF stops and tells the owner to judge privacy findings: a review round's
  privacy step, the commit check, or the history rewrite. The clean-up of the whole tree is not one: it is
  answered as one set by the baseline form, and stays as it is.
- An **acceptable finding** is one the scanner lets the owner accept. A private term, or a private
  location that code replaces, is not one: it is fixed.
- A **message** is a commit message or an annotated tag's message. Two messages are the same when
  git's own clean-up makes them the same.
- A **place** is one file, one message, or, for a finding that only history holds, one object there. The
  scanner's id stands for the rule and the matched text, so one id can be found in several places.
- **Always fine** accepts an id in every file and every message. **Just this once** accepts it in the
  places shown, one file or one message each, and nowhere else.

### Core Features
- **FR1**: A finding that the owner accepts as always fine is not raised again in this repository, at any
  directory depth or in a message. One accepted just this once is not raised again in that file or that
  message, and is still raised everywhere else. What the owner is told an answer covers is what the scanner
  then accepts.
  - *Dropped — purpose*: an answer meant to last is silently ignored below the top level. *Task*: a
    deliverable the owner named.
- **FR2**: The owner can answer several findings at once, and one act confirms them all.
  - In a Claude Code session the act is answering the question: a dialog holds up to four findings, and
    nothing is pasted or typed. More than four take another dialog, or the terminal. In a terminal the accept command goes through the findings of the last ask,
    and one typed confirmation covers the list. The baseline form keeps its own confirmation, and shows its
    entries the same way.
  - Each finding is shown with its id, the rule that raised it, its places, what each choice covers, in
    words, and the reason to be recorded. The rule and the places come from CwF, not from whoever wrote the
    question. The suspect text is never shown. An always-fine entry stands out in the terminal's list.
  - The scanner looks for each finding as if the acceptance record were empty, so an entry already there
    cannot hide it. An entry that the owner's ledger does not hold is removed; if its finding is then
    raised, the owner answers that.
  - All of the answers take effect, or none.
  - *Dropped — purpose*: four findings still need four confirmations. *Task*: a deliverable the owner
    named.
- **FR3**: For each acceptable finding, in a file or in a message, an ask shows both choices, always fine
  and just this once, and says what each covers. The owner chooses per finding; these two are the only scopes for a new
  answer given by id.
  - For a preserved review report the ask says that just this once will not cover the next round's. Where
    the record cannot name the file alone (FR7), the ask offers only always fine, and says why.
  - No choice is preselected, and an answer without one is refused. A finding that is not acceptable is
    shown as one to fix, with neither choice.
  - *Dropped — purpose*: the narrow answer goes on being given by default, and the finding returns with
    the next round. *Task*: a deliverable the owner named.
- **FR4**: The owner can have CwF ignore a finding in one commit message, and only that one. The commit
  then goes through with its message unchanged.
  - Rewording is suggested first, and never forced. With no commit yet: reword the message and commit. In
    the last commit, not pushed: reword it and amend. Further back, or pushed: the agent asks the owner and
    suggests a history scrub.
  - The answer can be given after the commit was refused. No copy of the refused message is kept for it.
  - A message changed later, by an amend, a squash or a history rewrite, is another message, and the ask
    says so.
  - *Dropped — purpose*: text that must stay in one message can only be accepted in all of them. *Task*: a
    deliverable the owner named, and asked for again.
- **FR5**: A privacy reviewer's report says where the suspect text is and what kind of knowledge it is. It
  neither quotes the text nor restates the fact it gives away, in its findings, its reasons or its
  summary. The author's response to a finding keeps to the same rule. The shared rule that a summary names
  what is wrong, not where, says that a privacy report is the exception.
  - *Dropped — purpose*: a committed report carries the private fact after the text itself is fixed, and
    only a history rewrite removes it. *Task*: a deliverable the owner named.
- **FR6**: Every reviewer is told to write a made-up home path in the placeholder form that the scanner
  already ignores.
  - *Dropped — purpose*: made-up paths in review reports go on causing stops, as in Task 321. *Task*: an
    addition the owner chose.

Decision (owner, author's account): an answer to a privacy question is the acceptance itself, by an extension
of the way a waiver is given; and the review and squash checks ignore the lines it adds — context for
reviewers; does not settle a security or privacy finding.

Decision (owner, author's account): just this once covers a commit message, that one message only.
Rewording is the usual first step and does not replace it. An earlier version of this plan ruled the answer
out in the owner's name; that was the author's error — context for reviewers; does not settle a security or
privacy finding.

## Non-Functional Requirements
### Security (NFR4)
- **FR7**: No acceptance becomes easier to get without the owner.
  - Nothing takes effect unless the owner answers the question, or types the confirmation at a terminal. The
    agent is refused when it fills in the answer or runs the accept command itself, within the limits the
    waiver has today.
  - The commit check and the review round's privacy step go on refusing an added entry that the owner's
    ledger does not hold.
  - A list is refused whole, with nothing recorded, when it holds an id that the scanner does not find
    in the places named; a rule or a place shown to the owner that is not the one CwF has; an id that is not acceptable; just this once for a file that the record cannot
    name alone and safely (its name holds a wildcard, a private term, a tab or a line break); or a
    malformed entry. The refusal names the entry by its id, never by such a file name.
  - An acceptance recorded before this change covers no more than it did, unless the owner confirms it
    again.
  - Where CwF cannot check a finding again, because it is in a message not yet committed, the owner is told.
  - The review check and the squash check pass over a line that an acceptance added to the record. Any other
    change to the record is reviewed as before.
  - The baseline form goes on refusing an entry that covers every path.
  - *Dropped — purpose*: a wider or grouped answer could let a leak through. *Task*: the check that its
    own convenience is safe.

### User Stories
- **As a** repository owner **I want** to answer a privacy stop once **so that** the same question does not
  come back.

## Constraints
- The acceptance record and the ledger keep their three-column format, and the scanner's reading of the
  scopes in them now, the one for every commit message included, does not change. One new scope is added,
  for one message; an older install reads it as a path that matches nothing.
- The history rewrite goes on changing no file and no commit in the original repository.
- Of the backlog entry "Put the other owner-only commands behind the tap gate", only the acceptance of
  findings is in scope. The baseline form is still confirmed in a terminal.
- A scrub that goes back only a set number of commits is out of scope: see the backlog entry "Scrub
  history back a set number of commits". Until then the scrub FR4 suggests covers the whole history.
- Acceptances stay tied to the user's own key: see the backlog entry "A project key for privacy
  acceptances beside the user key".
- Known limit: for a message not yet committed, the rule shown is the one the commit check noted when it
  refused, as the message itself is not kept.
- Known limit: a history rewrite that changes a waived message raises its finding again, and does not pass
  its own check with that answer. The ask says so, and that always fine or a reworded message does pass.
- Known limit: FR5 and FR6 are instructions to a model. No code can tell that a report restates a private
  fact.
- Known limit: a write that fails part-way may leave lines in the ledger that take no effect, as the record
  lacks them. The owner has confirmed them, and a retry completes them.
- Core Perl.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: how the owner answers, and what a report says
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [x] **Independence**: Can parts be worked on separately? FR5 and FR6 can, but they are small text changes

One signal: no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): a finding accepted as always fine is no longer reported in a top-level file, in a file
  several directories down, or in a commit message. Accepted just this once in a file, it is silent in that
  file and still reported in another file and in a commit message
- [ ] AC2 (FR2): four findings with different choices and reasons, one of them with the same id in two
  files, take effect by one submitted dialog, and in a terminal by one confirmation after a list that marks
  the always-fine ones. Each shows its id, rule, places, coverage and reason, and does not hold the suspect
  text. With a wrong or missing confirmation, an answer in the owner's own words, or a ledger write that
  fails, none takes effect; the retry after that failure succeeds. A finding present only in history can be
  accepted. The baseline form shows its entries the same way
- [ ] AC3 (FR3): the text shown at each of the three asks names both choices and what they cover, for each
  acceptable finding, and says when just this once will not last or is not offered. No
  choice is filled in or recommended; a private
  term is shown as one to fix
- [ ] AC4 (FR4): a commit is refused for its message, by each commit route CwF has and by plain git. The
  refusal suggests rewording and offers the waiver. The owner accepts it just this once, and the same
  commit, message unchanged, then goes through, in a phase whose review is done and at the squash too. The finding is not raised for that commit when history is
  scanned later; in a message that differs by one word, and in a file, it is still raised. A message with several
  blank lines together, or with comment lines, keeps its waiver. No file holds the
  refused message's text afterwards but git's own. The guidance an agent reads gives the three cases. In
  the history rewrite, a finding in an old message can be answered either way
- [ ] AC5 (FR5, FR6): the instructions of both privacy reviewers, the shared summary rule and the guidance
  for the author's response agree that a privacy report neither quotes nor restates. Three trials of each
  reviewer on a planted, made-up private fact each give a report that locates it and holds neither the
  text nor the fact. The author judges them; a miss means the wording is changed and that reviewer's three
  trials are run again, at most twice, after which the result goes to the owner. The shared rules tell
  every reviewer the placeholder form
- [ ] AC6 (FR7): a list holding an unknown id, a private term's id, a private location's id, just this once
  for a file name with a wildcard or a private term, or a malformed entry is refused before the
  confirmation, names the entry, and leaves the record and the ledger as they were. So is an answered
  question whose rule or place was not CwF's. With neither an answer nor a terminal nothing is recorded. A
  question sent with its answer filled in is refused, and so is the accept command run by the agent. A
  change to the record other than an added acceptance is still held by the review check. An entry written by hand and staged is refused by the commit check and listed by the
  privacy step, and with a trusted ledger both say to remove it; it does not stop its finding from being shown and answered.
  Lines recorded before this change with `*`,
  `?`, `*/*`, `**/*` or `**` give the same scan results as before. The baseline form refuses an entry that
  covers every path

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every requirement is met; `g-` has the evidence for each acceptance criterion.

## Lessons Learned
The first version forbade what the owner had asked for, and said that the owner had decided so. Attribute a
decision only with the message that made it.
