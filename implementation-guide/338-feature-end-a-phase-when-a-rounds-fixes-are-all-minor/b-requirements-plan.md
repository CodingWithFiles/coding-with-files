# End a phase when a round's fixes are all minor - Requirements
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for End a phase when a round's fixes are all minor.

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
**Efficient over Correct**, against the usual order, and only for small defects: a minor fix goes one phase longer without
a review. In Tasks 313 to 337, 57 rounds pass the rule below. 32 of them had a next round, and in 4 of those 32 it found
something important (measured 2026-12-24). The next reviewed phase is where that is now caught. After an implementation
close that is only in part: the testing phase has the tests, but three reviewers and not six. Security keeps its usual
weight.

**Not waiting for the owner** counts for more than usual in this task, by the owner's word: "we want to avoid
interrupting / waiting on the user unless necessary". Doubt about a weight costs at most another round.

Owner's strikes: none. The owner changed FR2 to "treat it as minor unless there is a conflict between reviewers
and/or an unresolveable ambiguity"

## Functional Requirements
<!-- Every requirement, non-functional ones too, carries the "Dropped" line: `requirements.md`, "Simplicity". -->
### Core Features
- **FR1** (named by the owner): Below the round limit, the author can close a plan or implementation phase on its latest
  round, with no further round and no owner act, when that round led to at least one fix and every applied finding is
  minor. This is an agent close, as at the round limit: every finding is flagged, the phase is committed, and then the
  fixes are made. Three things follow:
  - It does not hold when the round has a security finding or one raised for the owner, or in the testing phase or the
    retrospective. The phase then goes on as today. At the round limit today's decision alone answers.
  - The author is told one order for every round: flag every finding, ask the workflow what is next, then do what it
    says. It says either to commit and then fix, or to fix and then run another round. If a fix was made too early, the
    phase needs another round, as today.
  - An issue the author found has no flag, so this part is a written rule: if one is important or a security issue, the
    author runs another round.
  - *Dropped — purpose*: everything; each small fix still opens a round. *Task*: everything.
- **FR2** (as changed by the owner): An applied finding is minor unless a weight recorded for it, the reviewer's or
  the author's, is important. Findings of the same defect get the same flag, so an important weight from either
  reviewer counts. A conflict costs a round and does not involve the owner. A finding too ambiguous to settle is raised
  for the owner, as today.
  - A weight that was never written does not count against the finding. A report that cannot be read, or a reviewer's
    grade that is there but cannot be read as important or minor, does: the phase then needs another round. The author's
    weight is the first word of a free-text reason, so it is important when it is that word and otherwise does not count.
  - The author's reading of the owner's words: a privacy finding, which is never sized, is minor. No grade is read from a
    privacy report.
  - *Dropped — purpose*: the author's word alone would settle it, and the author now saves a round by calling a
    finding minor. *Task*: one more value to read from the report. It costs little: in Tasks 320 to 337 the author
    marked 2 of 235 important grades down to minor.
- **FR3**: The reviewers of the next reviewed phase are told that the phase closed with fixes no round has reviewed.
  - *Dropped — purpose*: some. They are given the fixes either way, but would not know that nobody has checked them.
    *Task*: little; the notice given after a close at the round limit already says this.

### User Stories
- **As the** maintainer **I want** a phase to end when only small things were fixed **so that** a task does not pay for
  another full round to confirm them

## Non-Functional Requirements
None. The purpose needs no more than FR1 to FR3; the security exemption is in FR1.

## Constraints
- One decision, asked by everything that says whether a phase may close or did close, as at the round limit
- What ends a phase today still does: a clean round, a round with nothing applied, the round limit, the owner's waiver
- The author may still run another round when the rule would let the phase close
- Phases that are already closed stay closed
- Tasks in the older workflow format (v2.1) keep their own rule
- Core Perl modules only

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one rule
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Acceptance Criteria
- [x] AC1 (FR1): in each of the requirements, design, implementation plan and implementation phases, a first round whose
      applied findings are all minor, with every finding flagged, lets the phase close; the workflow then says to commit
      the phase and make the fixes after. This holds too when an important finding, not a security one, was declined or
      put in the backlog
- [x] AC2 (FR1): the same round does not close the phase when one applied finding is important, when any finding is a
      security one (by lens, by the reviewer's mark or by the author's), when one is raised, when one has no flag, when a
      reviewer gave no verdict or its count of findings cannot be read, when a fix is already made, or in the testing
      phase or the retrospective; each then gives today's answer. At the round limit the answer is today's
- [x] AC3 (FR2): the phase does not close when an applied finding's grade is important and the author says minor, or the
      other way round, when the report cannot be read, or when the reviewer's grade is there but is neither important nor
      minor; the next step is then another round, not the owner. It closes when one weight is minor and the other was never
      written, when neither was, and when a privacy report has a stray grade. The weighing rule tells the author to give
      findings of the same defect the same flag
- [x] AC4 (FR3): the input given to the next reviewed phase's reviewers holds the fixes, names the phase that closed with
      unreviewed fixes, and sends them to that round's applied findings, so that a fix that was never made is seen
- [x] AC5 (constraints): for one round of each kind (may close, needs another round, still to flag, goes to the owner)
      the closing commit, the next-step command, the status walk and `cwf-manage validate` agree. The one exception is a
      fix made too early: only the closing commit sees it, and its refusal names another round
- [x] AC6 (constraints): every closed phase in this repository reads as before, and the full suite and
      `cwf-manage validate` pass
- [x] AC7 (FR1, FR2): the skills for these four phases give the one order in FR1. The weighing rule says that the author
      runs another round when an issue the author found is important or a security issue, and the glossary says that an
      important weight from either side keeps the phase open. For v2.2 tasks, no shipped document says that an agent
      close happens only at the round limit, that every applied finding needs another round in these phases, or that the
      next round always reviews an issue the author found


## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC7 pass. AC1 and AC5 failed at a real commit until f-'s third round.

## Lessons Learned
The owner's answer made the rule simpler: only a recorded weight counts.
