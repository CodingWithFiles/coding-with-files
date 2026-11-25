# Finding resolution weighed by objectives - Requirements
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
312 a- § Goal item 5 (a- § Goal): weigh each finding before resolving it; a `declined`
resolution with its reason, as cheap as `applied`; chained findings across rounds prompt
a step back to the plan's shape. Inherits 312 c- DD1–DD5: objectives are cited by name;
security is not cut on usefulness alone and stays owner-settled.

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

## Functional Requirements
Today (measured from `cwf-record-finding-resolution` and
`CWF::TaskState::finding_resolution_refusal`): below the round limit a round closes only
when every flag is `backlog` with its entry; `applied` needs a fix round, `raised` needs
the owner, and `dropped` is refused. Not fixing a finding therefore costs a backlog entry
or an owner stop, so applying is the cheapest choice.

At the limit `dropped` already has the checks a decline needs: the recorder refuses it
with no Author Response line, the wrong verb or no reason, and on a security finding;
designations are raise-only across a rewrite; and `limit_decision` re-checks
`is_security_finding` at closure. What is new: allowing the no-fix value in every round,
letting the below-limit gate settle it, the rename, the objective check, and the step
back.

### Core Features
- **FR1 — Every finding is weighed before it is resolved, from one home.** One home
  states the questions: is it useful; what does it trade (by objective name); is there a
  simpler way to meet the concern, preferring one that removes the failure mode and fits
  other components or lasts; what could the fix break, checked against the code it
  relies on; and, from a phase's second round on, do this round's findings arise from the
  previous round's fixes (FR4). Each finding's Author Response line, which the author
  already writes (`plan-review.md` § The header, and the Author Response block), names
  the objective its resolution serves or trades: enforced for `declined` (FR2), a
  convention for the other values. The five resolving skills (b-, c-, d-,
  f-, g-) cite the home at their resolution step, and the existing weighing passages
  point to it rather than restating it: `plan-review.md` § 2. REDUCE steps 3–4, the
  glossary `flag` entry and its other no-fix lines (`settled finding`, `important
  finding`, `security finding`, the round-limit conditions), and each of the five skills'
  at-limit paragraph.
  - *AC*: the questions' text has one copy outside task directories; each passage above
    cites it and restates no weighing rule.
- **FR2 — An author can decline a finding with its reason, as cheaply as applying it.**
  The decline is the owner's named `declined` resolution: one Author Response line
  `- <lens>-<n>: declined — <reason>` and one flag, the same steps as `applied`, in every
  round, below and at the limit. It is the only value that requires an enforced reason,
  and the reason must name at least one standing-requirement objective (`Useful`,
  `Correct`, `Simple`, `Efficient`). `dropped`'s reason checks carry over unchanged:
  the reason is read only from the author's Author Response line, under the same bound;
  the recorder-level `--resolution=dropped` fixtures are renamed, not duplicated. It covers a finding weighing shows is not worth its cost, is wrong about the
  code, or loses to a conflicting finding of another lens (the reason names it).
  Declining an important finding is held to the model (a `Correct` concern is not
  declined for `Simple` or `Efficient`), by convention, as for `dropped` today.
  - *AC*: a decline is recorded with one line and one flag, below and at the limit; a
    decline with no Author Response line, a different verb, no reason, or a reason
    naming no objective is refused, one fixture each.
- **FR3 — Which flags close a round without the owner or a fix round.** Below the limit,
  a round closes when every finding is `declined`, or `backlog` with its entry, and no
  finding is `applied` (fix round) or `raised` (owner). At the limit, the agent closes as
  today, with `declined` in place of `dropped`.
  - *AC*: below the limit, rounds flagged {declined}, {declined, backlog} and {backlog}
    close with no owner record; {declined, applied} asks for a fix round; {declined,
    raised} goes to the owner; at the limit {declined, applied} agent-closes.
- **FR4 — Chained findings prompt a step back before another round.** From a phase's
  second round on, an `applied`, `declined` or `backlog` flag is refused until the author
  has recorded whether this round's findings arise from the previous round's fixes and,
  where they do, what was decided about the plan's shape (what could be removed or
  restructured so the class of finding cannot recur). The answer has one named home in
  the round's Author Response (c- names it) and is read only from the author's part,
  under the bound `dropped`'s reason uses. `raised` is never refused for it: the owner
  route stays open. "Previous round" is the phase's preceding recorded round, an owner
  Re-review included.
  - *AC*: a second-round flag without the answer is refused; with it, recorded; with the
    answer only inside a reviewer's body, refused; a second-round `raised` without it is
    recorded; a first-round flag needs none. One fixture each.
- **FR5 — Security settlement is unchanged, and the decline inherits it.** A finding
  `CWF::TaskState::is_security_finding` holds true for (security lens, a reviewer's
  `security:` key in any lens, or the author's `--security` designation) is never
  declined. `dropped`'s checks carry over: refused when recorded, and re-checked at
  closure by `limit_decision`'s existing rule. The below-limit gate applies the same
  `is_security_finding` test, not a second rule, so a designation added after a decline
  routes the phase to the owner in either gate.
  - *AC*: declining each of the three kinds is refused; a decline followed by
    `--security` routes the owner below the limit and at it; raise-only designations survive a
    rewrite; a `raised` flag is still answered only by the owner's record; the g-
    at-limit rule for a security `applied` is unchanged.
- **FR6 — One way to say "not fixed, with a reason".** `dropped` is replaced by
  `declined`; no two values mean the same thing in the flag list or in the Author
  Response verbs (v2.1's `applied | declined` verb has the same meaning and stays). A
  record written with `dropped` before the change reads as `declined`, with the same
  verdict and route. A new `--resolution=dropped` is refused, naming `declined`; a
  rewrite of a record keeps each existing flag's value.
  - *AC*: the glossary `flag` entry and `plan-review.md`'s Author Response vocabulary list
    each value once; the `design-alignment.md` § 3 rename grep, and the status walk and
    `control` output, find no `dropped` resolution value outside the legacy reader. The
    gate-level `dropped` cases already in the suite stay byte-unchanged as the legacy
    pair: a designated security finding dropped goes to the owner, and one added row, a
    minor `dropped` at the limit, agent-closes. `--resolution=dropped` is refused; adding
    a flag to a legacy record leaves its `dropped` line unchanged.
- **FR7 — The owner can see what was declined.** `phase_review_audit`'s per-round
  resolutions roll-up counts `declined` beside `applied`, `raised` and `backlog`, and the
  AGENT-CLOSED line's drop count becomes a decline count; each reason is in the kept
  report.
  - *AC*: the status walk shows a decline count for a below-limit round and for an
    at-limit round; a legacy at-limit round with one `dropped` shows one decline in the
    walk and on the AGENT-CLOSED line.
- **FR8 — Backlog dispositions.** "Decide the Task 304 review-round recommendations"
  and "Synthesise the best of sol-loop, Full Send and Full Stop into CwF" each record
  what this task delivers of theirs (the cheap decline; the step back) and what stays
  with them.
  - *AC*: both entries carry a "Task 312.3:" note.

### User Stories
- **As a** task author **I want** to decline a finding with a reason in one step **so
  that** I fix only what is worth fixing.
- **As the** owner **I want** each declined finding's reason on record **so that** I can
  audit what was not fixed without having been stopped for it.

## Non-Functional Requirements
### Performance (NFR1)
- n/a — no run-time work beyond one more value to check.

### Usability (NFR2)
- A refusal names the missing piece and the line to write, as the `dropped` refusals do
  today.
- The weighing step adds no tool call per finding beyond the flag and the Author
  Response line; the step back adds one line per round.
- *AC*: each new refusal's fixture asserts that the message names the missing line; each
  of the five skills' resolution step asks only for the flag and the Author Response
  line, plus the one step-back line from the second round.

### Maintainability (NFR3)
- n/a — the standing requirements bind; nothing beyond them.

### Security (NFR4)
- FR5. Reasons and step-back answers stay in the report's Author Response block and
  enter no parsed record; reviewer report text never reaches a command line (existing
  rule for `--finding`).

### Reliability (NFR5)
- `prove -rQ t/` passes; nothing disabled. Each new refusal has a failing fixture.
- `cwf-manage validate` is clean; hash-tracked files refreshed in the same commit.
- Records written before the change are read with their old meaning (FR6).

## Constraints
- Perl core modules only.
- No change to how lenses detect or grade findings, or to lens conflict detection:
  312.2 owns those. This task supplies the decline a conflict is settled with.
- Owner routes (`cwf-record-code-review-disposition`) unchanged.
- Formats: applies wherever finding resolutions are recorded today (v2.1 d-/g-, v2.2
  b-/c-/d-/f-/g-); no new format version.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? One: resolution.
- [ ] **Risk**: Are there high-risk components that need isolation? The closure gate is
      the subject; FR4 bounds it.
- [ ] **Independence**: Can parts be worked on separately? No.

## Acceptance Criteria
- [ ] AC1–AC8: FR1–FR8's ACs.
- [ ] AC9: Replay of Task 303.3 d- (baseline: 8 recorded rounds, 73 findings, all
      `applied`), recorded in g-. Round 1's 14 findings are re-resolved under FR1, one
      line each with its resolution and the objective its reason names; which are
      security findings is taken from the kept records the way `is_security_finding`
      decides (security lens, `security:` key, author designation) and listed. For each
      of rounds 2–8, FR4's answer is recorded. Passes when fewer than 14 of round 1 are
      `applied`, at least one is `declined`, every reason names an objective, no security
      finding is declined, and at least one step-back answer names a change of shape (or
      says why none applies) (312 a- 5th criterion, this subtask's share).
- [ ] AC10: NFR2's AC.
- [ ] AC11: NFR5 — suite and validate green.

## Open Decisions (for c-)
- Where the weighing home lives: `plan-review.md` § The header, and the Author Response
  block, the glossary `flag` entry, or the standing-requirements convention.
- Where the step-back answer lives (which report of the round) and how it is spelled so
  the recorder can find it.

## Review: requirements

Run key: `144354e36bef-1795538082`

### Improvements Review

**State**: findings

Summary: the two requirements disagree on whether the old no-fix fixtures are renamed or kept, and the existing gate cases already serve as the legacy pair; the replay measures all findings as independent when a two-round replay would also test the step back

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/requirements/144354e36bef-1795538082/improvements.md`

### Misalignment Review

**State**: findings

Summary: the five resolving skills each keep their own at-limit rule text and usage line naming the old no-fix value, which neither the one-home requirement nor the rename's acceptance check covers, so a second, narrower copy of the rule would survive

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/requirements/144354e36bef-1795538082/misalignment.md`

### Robustness Review

**State**: findings

Summary: the replay of a past eight-round review checks for declined security findings by eye rather than through the security test, never exercises the step back between rounds, and old no-fix flags have no test showing they count as declines in the status walk

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/requirements/144354e36bef-1795538082/robustness.md`

### Security Review

**State**: no findings

Summary: the step-back answer is now read only from the author's part with a reviewer-body refusal fixture; decline, rename and below-limit closure all reuse the existing security-finding test and leave the owner route open

### Best-Practice Review

**State**: findings

Summary: the requirement that weighing adds no extra tool calls still has no acceptance test, and the replay criterion that every decline reason cites a weighing question cannot be judged the same way by two readers because the questions carry no labels

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/plan-reviews/requirements/144354e36bef-1795538082/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
