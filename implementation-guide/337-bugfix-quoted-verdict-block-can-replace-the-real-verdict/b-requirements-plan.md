# Quoted verdict block can replace the real verdict - Requirements
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Quoted verdict block can replace the real verdict.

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
**Correct over Efficient**, at the usual weight: a report whose verdict is in doubt costs a redone review, where
today it can cost a lost finding.

This reopens a decision of Task 243, which made the reading of a saved report take the last block, because a
report may rightly quote one. CwF's other readings, at capture and from standard input, kept the strict rule: more
than one valid block is `error`. The looser rule has had no use since: of the 4,285 preserved reports with a verdict,
none from a single reviewer holds two blocks (measured 2026-12-23; the three that do were merged by hand). Its test,
TC-D4b in `t/security-review-classify.t`, changes to `error`.

Three more behaviours change with it, each on purpose:
- A block with prose after it is no longer a verdict, nor is a valid block beside an echoed placeholder. Tests TC-C4
  and TC-C12b in the same file assert the opposite today, and change to `error`
- A stored report that reads `error` can be replaced today by any later one with a verdict. From now on the first
  message with a verdict fence is kept. All 70 preserved reports without a verdict hold no fence

Owner's strikes: none

## Functional Requirements
<!-- Every requirement, non-functional ones too, carries the "Dropped" line: `requirements.md`, "Simplicity". -->
A **verdict fence** is any line that has the form of a `cwf-review` opener (backticks, then that word alone). The line
decides, wherever it stands: inside another fence, inside an unclosed block, closed or not, valid or not.

### Core Features
- **FR1**: A report has a verdict only when it holds exactly one verdict fence, that fence is closed and holds one
  valid state, and only blank lines follow it. Any other report is `error`, which closes nothing. Every place in CwF
  that reads a verdict or a finding count from a report uses this one rule. In a round, the
  first message from a reviewer that holds a verdict fence is the one kept, whatever it reads as; until there is one,
  the first message is kept. A kept `error` is cleared only by a new round or, at
  the round limit, by the owner's waiver.
  - *Dropped — purpose*: everything; a real finding can still be recorded as `no findings`. *Task*: everything.
    This is the security requirement.
- **FR2**: Reviewers are told one way to show a verdict block that is never read as one, and it works. It replaces what
  the shared rules say today about the last block winning, and fits their ban on copying a caller's input verbatim.
  - *Dropped — purpose*: little. The verdict stays safe under FR1, but the shared rules would still tell a reviewer it
    may quote a live block, and doing so would cost its round. *Task*: a few sentences, and a test of what the
    parser already does.
- **FR3**: Wherever CwF explains why a report reads `error`, what it says is true of a report that breaks FR1's rule. For
  one with more than one verdict fence, whoever runs the round is told that this is the cause and what
  clears it. Both hold for plan and for changeset reviews.
  - *Dropped — purpose*: little. Nothing closes either way, but the existing texts would say that the report holds no
    verdict and is not the reviewer's, which is false and points at the wrong fault. *Task*: corrections to existing
    texts and one warning.

### User Stories
- **As the** maintainer **I want** a seal's verdict to be the reviewer's own **so that** text in a file under review
  does not close a phase over a real finding

## Non-Functional Requirements
None. Nothing in the purpose needs one: FR1 is the security requirement, and the reading costs what it did.

## Constraints
- One parser and one rule: the strict reading that exists is extended, not joined by a second
- No closed phase reopens. 15 preserved reports have something after their only block, and would read `error` under FR1
  if read again: 14 from Tasks 253 to 266 have a line of prose, and one from Task 283.2 wrapped its block in a longer fence
- Asking a reviewer again after a report with no verdict fence still works. CwF does not ask when the answer could not
  be kept
- The reader of a report's summary, `verdict_summary`, has no caller and follows the old rule, so it is removed
- Reviewers may still show what they refuse, in the way FR2 gives
- Core Perl modules only
- **Known limit**: when a reviewer writes no verdict fence that CwF can recognise (none at all, or one with a misspelt
  marker) and ends its report with a quoted one, nothing in the report tells the quote from its own. FR2 makes this
  less likely; it does not remove it.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one concern
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Acceptance Criteria
- [x] AC1 (FR1): a test that fails on today's code shows a saved report with the reviewer's `findings` block and a quoted
      `no findings` block after it; after the fix it reads `error`
- [x] AC2 (FR1): each of these reads `error`: a quote before the reviewer's own block; two quotes; an own block with no
      state, a wrong state, two states, or no closing fence, each beside a valid quote; an own block cut off after its
      opening line, with a valid quote after it; a lone block with text after it; a lone block inside a longer fence
- [x] AC3 (FR1): for every report in AC1 and AC2, every reader named by the design gives the same answer, at capture and
      from the saved file, for plan and changeset reviews
- [x] AC4 (FR1): after a report with two verdict fences, and after one with a `findings` block and text after it, a second
      message that holds only a `no findings` block leaves the result `error`, and no correction is asked for. After a
      report with no verdict fence, a corrected second message is accepted; if the second holds two verdict fences, a
      third with only a `no findings` block leaves the result `error`
- [x] AC5 (FR2): a block shown in the way reviewers are told to show it, before or after the reviewer's own prose, leaves
      the reviewer's verdict as it was; no shipped document contradicts FR1, on which block counts, where it must stand,
      or when a stored report is replaced
- [x] AC6 (FR3): for a report with two verdict fences, the output that whoever runs the round reads names the cause and
      the next step, that step clears the `error`, and no text shown for it is false
- [x] AC7 (constraints): a report with one valid block that ends it reads as before, no closed phase reopens, and
      `cwf-manage validate` and the full suite pass; the existing test expectations that change are those c- lists,
      or f- gives the reason for any other


## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC7 pass.

## Lessons Learned
Asking how a rule could be got round, once it was written, found the capture route.
