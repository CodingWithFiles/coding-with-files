# Owner verified tap gate - Requirements
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Say what the owner's tap must do, and what it must refuse, before any mechanism is chosen.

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
**Useful and Simple over Correct**, by the owner's word (2026-12-24): the answer itself runs the command shown. The agent
writes the explanation, and the owner judges the command as they judge code the agent writes: by looking at the real
thing. No check compares the explanation with the command, and none guards against a changed script.

What stays open:
- An agent set on cheating could try to start the run itself with a made-up answer. That is blocked by name, as a direct
  waiver is today. Signing stays the stronger option, unchanged.
- `security-review.md` § "Seal signing" tells the owner to check, before waiving, that `cwf-seal` and its libraries are
  unchanged. A tap skips that step, so it has less protection than the typed route done as documented.

Decision (owner, author's account): cut to "ask, then run or don't run the script that was shown to the user" — context for reviewers; does not settle a security or privacy finding.

Owner's strikes: made; only the owner brings one back (see the last draft committed before this line)

## Functional Requirements
<!-- Every requirement, non-functional ones too, carries the "Dropped" line: `requirements.md`, "Simplicity". -->
### Core Features
- **FR1** (named by the owner): The agent asks one question that shows a command, answered Yes or No. Yes runs that command,
  exactly as shown, at once. Nothing else the agent does is needed, and the agent sees the result.
  - No, typed words, a timeout, no answer and an answer the agent supplied run nothing, and so does anything not
    recognised. The agent reads typed words as the owner's message.
  - The question is asked on its own, allows one answer, shows exactly one command in the place set for it, and holds no
    invisible or reordering characters. Otherwise nothing runs.
  - When a Yes runs nothing, the agent is told why, so it never reports a waiver that was not written.
  - *Dropped — purpose*: everything. *Task*: everything.
- **FR2** (named by the owner; security): Only a CwF script on a short list runs. The list starts with the waiver of a
  range, `cwf-seal waive <num> <letter> --end=<sha>`. Anything else, or a command that is more than one plain command, runs
  nothing. The agent is denied the direct form of every command on the list, and the program that acts on the answer.
  - Left out, each still run by the owner in their terminal: the waiver's `start` form, which the owner checks first; the
    two privacy commands, which ask for a typed phrase; the reseal, which rewrites history; `cwf-manage`'s two owner
    commands and the v2.1 migration, which are not mid-task.
  - *Dropped — purpose*: a tap could run anything. *Task*: a list with one entry.
- **FR3** (named by the owner): The question can be decided on from a phone, with no scrolling back. It says why a decision
  is needed, the costs and benefits, and what will happen. For a waiver that includes what goes unreviewed. It is brief: a
  question over a set length is not put to the owner, and the agent is told why.
  - Where the agent now relays the waiver's paste line and stops, it asks this question instead. The paste line stays as
    the fallback.
  - *Dropped — purpose*: a wall of text on a phone. *Task*: one written procedure, and one length.
- **FR4** (shape agreed by the owner in Task 324): A waiver given by tap says so in the repository's history. One the owner
  typed reads as it does today.
  - *Dropped — purpose*: a later reader could not tell the two apart. *Task*: one line in the waiver's record.

### User Stories
- **As the** owner on a phone **I want** to tap Yes **so that** work goes on without finding a computer

## Non-Functional Requirements
None.

## Constraints
- An unanswered question never counts as approval (`.claude/rules/cwf-owner-questions.md`)
- What the waiver does, and the owner's own typed route, do not change
- Every text that says the waiver runs only from the owner's terminal, or tells the agent to relay the line and stop,
  changes with this task. Among them: the glossary's [owner route](../../.cwf/docs/glossary.md#owner-route),
  `security-review.md` ("Putting an owner choice", "Seal signing" and the over-cap stop), `checkpoint-commit.md`,
  `sandboxing.md`, `COMMANDS.md`, the exec skills, and the deny message the agent reads. One text holds the procedure, and
  the others link to it
- Core Perl modules only
- Programs outside CwF are out of scope for now (the owner, 2026-12-24)

**Confirmed by a live probe (2026-12-24).** The owner answered a question showing a harmless CwF command. The harness
passed on the full question and the answer straight away, the command ran with no permission prompt, its output reached
the agent, and it could write where the agent's sandbox may not.

**Still to confirm in design.** One that fails goes to the owner:
- An answer the agent supplies in its own call can be refused
- A question can be refused before the owner sees it
- Typed words can be told from a tap. If typing the exact words of a choice looks the same as tapping it, it counts as that
  choice, since the owner gave it either way
- With signing required, a tapped waiver either signs or fails promptly and points to the typed command

**In testing**: a waiver from the owner's phone.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No: the probe has run
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [x] AC1 (FR1, FR3): From a phone, the owner taps Yes and a waiver is written, with nothing pasted or typed and no scrolling back. The question gave the reason, the costs and benefits, what will happen and what goes unreviewed
- [x] AC2 (FR1): No, typed words, a timeout, no answer, an answer the agent supplied, a question asked with others and one that allows several answers each run nothing
- [x] AC3 (FR1, FR2, FR3): A command that is not on the list, one with anything added to it, a question with two commands or a hidden character, and a question over the length each run nothing, and the agent is told why. The agent is denied the direct form, and the program that acts on the answer when it is given a made-up one
- [x] AC4 (FR4): A tapped waiver says so in its commit; a typed one does not, and both pass the existing checks

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC4 pass. The owner struck two requirements, and later cut the rest to "run or don't run".

## Lessons Learned
A gate that asks the owner does not have to protect them from their own agent describing things badly.
