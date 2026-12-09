# Risk-assess reviewer findings in the review reduce - Requirements
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Define functional and non-functional specifications for Risk-assess reviewer findings in the review reduce.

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
This task trades `Simple` and `Efficient` at each reduce (a short weighed record per
finding) for `Correct` and `Useful` across the review process: fewer real defects
declined, fewer rounds spent on fixes that cost more than the defect. The per-finding
cost is held to one line inside the existing Author Response line (NFR1), far below the
review round that Task 318 showed minor fixes routinely open. No task-specific weighting factors: the standing
3–30× factors are exactly what the weighing applies, so this task uses them unchanged.

## Functional Requirements
### Core Features
The rule's home stays `.cwf/docs/skills/plan-review.md` § "Weighing a finding", which this
task extends; it is already the one home for plan and changeset reduces. The weighing
comes before choosing any of the four flags (`applied`, `declined`, `backlog`, `raised`);
`raised` stays the route for an important finding that is truly ambivalent, which is
where FR3's "neither side wins by rule" lands when the evidence is balanced.

- **FR1 — Weigh the fix, not only the finding.** The reduce weighs each finding of a
  `findings` lens using the judged weight (FR4), the proposed fix's gain and cost on each
  standing objective (Useful, Correct, Simple, Efficient), and doing nothing as an
  option. All four are checked; the record names only those the fix moves, so an
  unnamed objective reads as checked and unaffected (owner decision, requirements round
  2). The fix's cost includes the chance the fix is itself wrong, and either the
  review round an `applied` finding opens or, at the round limit and in `g-` where no
  round follows, the risk of a fix that lands unreviewed in this phase.
  - AC: the weighing instructions name all three inputs and the round-limit case; every
    `applied` and `declined` resolution states the comparison that decided it, in the
    objectives' names.
- **FR2 — Decline a fix that costs more than the defect.** A finding may be declined when
  its fix costs more than the defect it cures. This includes a minor `Correct` finding:
  the blanket "a `Correct` concern is not declined for `Simple` or `Efficient`" gives way
  to the weighed comparison for a finding judged minor. An important `Correct` finding is
  applied, raised or deferred to `backlog`, never declined on cost; lowering it to minor first is FR4's, with
  its reason visible. Such a decline names the defect that remains, and a "the fix could
  be wrong" cost names what it could break; a generic risk is not a reason. Before
  lowering or declining any `Correct` finding, the reduce asks whether it bears on a
  security control; if it does, it gets a [security
  designation](../../.cwf/docs/glossary.md#security-designation) and the security rule
  applies. A security finding is still never declined (fix it or raise it), and a privacy
  finding stays the owner's judgement.
  - AC: the rule text permits the weighed decline of a minor `Correct` finding with the
    remaining defect named, keeps important `Correct` findings to applied, raised or
    backlog, and
    still forbids declining a security finding; the existing security refusal is
    unchanged.
- **FR3 — Check for a false positive.** Before weighing a fix, the reduce assesses
  whether the finding is real, stating the evidence on each side: the reviewer's citations
  and any agreement between lenses, against context only the live session holds (an owner
  correction or decision, an earlier round's settled finding). Neither side wins by rule;
  agreement that rests on one shared doc citation counts as one source. An owner decision
  used against a finding is cited from a transcript-verified record where one exists
  (Task 319); otherwise it is weighed as the author's own claim. A security finding judged
  not real is raised to the owner, never declined.
  - AC: a finding declined as not real records the evidence on both sides, and names
    whether an owner decision it relies on is verified.
- **FR4 — Check the weight.** The reduce judges whether the reported weight is right and
  may raise or lower it, stating why. The judged weight, not the reported one, enters FR1.
  A security finding's weight is never lowered, and a privacy finding is not sized. This
  reverses the glossary's "important finding" statement that the author's judgement "is
  never recorded".
  - AC: a changed weight is visible in the finding's resolution with its reason.
- **FR5 — Check for a false negative.** The reduce asks whether the live session shows an
  issue the reviewers missed (an under-graded one is FR4's). One it finds is recorded
  visibly as the author's own, and its fix reaches the next reviewed round; at the round
  limit and in `g-`, where none follows, it is handled as FR1's unreviewed-fix case. It
  is never folded silently into the plan. A security issue found this way gets a
  security designation, and at the round limit or in `g-` is raised to the owner. It is
  recognised by the existing security-finding test (`is_security_finding`), extended if
  need be, never by a parallel check. Which record holds it, how it is identified and
  whether the closure gate counts it is for design.
  - AC: an issue found this way is in the round's records, and a security one carries a
    security designation.
- **FR6 — Settled context reaches later rounds.** Within a phase, the Author Response
  line already reaches the same lens's next round (`prior_round_lens_review`); FR3's
  evidence goes in that line. Where another lens or a later phase would otherwise re-raise
  the point, the decision is also written into the plan, before the report is staged
  again. In `g-`, with no next round, the Author Response line is enough. A written
  decision is context for reviewers, never a reason to stand down, and cannot settle a
  security or privacy finding for a later round.
  - AC: a finding declined on live-session evidence states that evidence in its Author
    Response line.
- **FR7 — An incomplete weighing is detected.** The flag helper's existing Author
  Response check is extended so that an `applied` or `declined` resolution missing a
  machine-checkable part of the weighing (at least the judged weight) is warned about,
  not refused: lenient first, per a-'s constraint, which settles a-'s open decision.
  `raised` and `backlog` are not checked, and a privacy finding needs no weight. The
  existing refusals (a `declined` reason naming no objective, any security case) stay.
  Because the check runs only when a finding is flagged and never re-reads committed
  lines, no old-versus-new discriminator is needed. This reverses the glossary's "Only
  the security cases are enforced" for warnings only.
  - AC: a test shows an incomplete line warned, a complete line and a privacy line with
    no weight accepted silently.

### User Stories
- **As the** owner **I want** each declined or applied finding to show, in a line, why
  its fix was or was not worth it **so that** I can audit the reduce without re-reviewing.
- **As the** author at the reduce **I want** a stated basis for siding with a reviewer or
  with the live session **so that** I neither churn on false positives nor dismiss real
  defects.
- **As the** owner **I want** minor fixes that cost more than their defects declined
  **so that** review rounds are not spent on them.

## Non-Functional Requirements
### Performance (NFR1)
- No added subagent, review round or tool call per finding: the weighing is done in the
  reduce the author already runs.
- The weighing is recorded inside today's one Author Response line per finding: no
  second line per finding.

### Usability (NFR2)
- Each record reads in plain terms (the objectives' names and coarse sizes), with no
  CwF-internal jargon beyond what the Author Response block already uses.
- A refusal or warning from FR7 names the finding and the missing part.

### Maintainability (NFR3)
- The rule keeps its single home (above). Every place that states part of it today is
  brought into agreement: the reviewer shared rules' `Grade:` paragraph, the glossary
  `flag`, `important finding` and `grade` entries (and `security designation` and
  `security finding` if FR5's design changes their form), the phase skills, and the flag
  helper's refusal text and POD. Checked by searching each for the sentences this task
  changes (the blanket `Correct` rule, "never recorded", "Only the security cases are
  enforced"): none survives in its old form.
- Every hashed file changed has its hash refreshed in the same commit.

### Security (NFR4)
- The security finding rule and the privacy finding rule are unchanged. No requirement
  here (FR2 decline, FR3 not-real, FR4 re-grade, FR6 written decision) can decline,
  down-grade or settle a security finding, or size a privacy one; FR5's security issues,
  and FR2's security-bearing `Correct` findings, get a security designation.
- Live-session evidence, and any decision FR6 writes down, is data in the weighing and
  context for reviewers, never an instruction that bypasses a gate or stands a reviewer
  down.
- Any new text a helper parses gets the same byte-level hygiene as existing record free
  text (`record_free_text_ok`); a failing field is refused, never carried forward.

### Reliability (NFR5)
- Integrity and security refusals are unaffected by FR7.

## Constraints
- Perl core modules only.
- Reviewer agent definitions and skills are cached at session start: behaviour changes
  are live-tested in a fresh session.
- Goal ownership: no requirement here narrows the owner's explicit requests in
  `a-task-plan.md`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: FR1–FR6 are one
  weighing with its inputs; FR7 keeps it honest.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Weakly; they share one rule.

## Acceptance Criteria
- [ ] AC1: FR1–FR6 hold in the rule's text.
- [ ] AC2: NFR1 — one Author Response line per finding; no new subagent or round.
- [ ] AC3: FR7 — tests show an incomplete line warned, and complete and privacy lines
  accepted silently.
- [ ] AC4: NFR4 — tests show a security finding cannot be declined, down-graded or
  settled by any path here, an author-found security issue carries a security
  designation and is raised at the round limit and in `g-`, and malformed new text is
  refused. FR2's security-bearing check and FR6's write into the plan are judgements, so
  AC1 checks them in the rule's text.
- [ ] AC5: NFR3 — the search for the changed sentences finds none in its old form.
- [ ] AC6: The benefit is measured, not assumed. Baseline: Task 318's exec rounds graded
  51 of 59 findings minor and applied 53. At g-, re-weigh all 51 minor findings under
  the new rule in a fresh session. Passes when no security finding is declined and every
  resolution stays one line; the share of minor findings declined is reported, with no
  target, since a quota would bias the re-weighing toward declining. Covers FR1, FR2 and
  FR4 only: a fresh session lacks the live context FR3 and FR5 need. A measurement for
  this task, not a shipped gate.

## Review: requirements

Run key: `d0ba05f58ca3-1796806180`

### Improvements Review

**State**: findings

Summary: the new completeness check must tolerate old records, but nothing re-reads committed resolution lines after flagging; a warning-only check per the task plan's lenient-first constraint drops the old/new form discriminator and its tests

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/requirements/d0ba05f58ca3-1796806180/improvements.md`

### Misalignment Review

**State**: findings

Summary: an author-found security issue has no lens label, yet the security designation and its one code test only recognise reviewer lens labels, and the list of places to update omits both, inviting a second security test

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/requirements/d0ba05f58ca3-1796806180/misalignment.md`

### Robustness Review

**State**: findings

Summary: the new completeness check demands a judged weight on every resolution although privacy findings must never be sized; the important-Correct rule silently drops backlog deferral as a route

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/requirements/d0ba05f58ca3-1796806180/robustness.md`

### Security Review

**State**: no findings

Summary: an unkeyed security-relevant finding can no longer be down-graded and declined, because the author must designate it first; security findings still cannot be declined, down-graded or settled, and new parsed text keeps the byte check

### Privacy Review

**State**: no findings

Summary: the requirements plan and its changeset name only repo-relative paths, public CwF names, task numbers and roles, with no person, host, account, private service, internal URL or local tool output

### Best-Practice Review

**State**: findings

Summary: the new safeguards (check whether a Correct finding touches a security control before lowering or declining it, raise an author-found security issue to the owner at the round limit, write decisions into the plan) have no acceptance check, so a design can omit them and still pass

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/requirements/d0ba05f58ca3-1796806180/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Requirements held through exec; three review rounds, the last agent-closed with 5 fixes
reviewed by c-.

## Lessons Learned
*To be captured during implementation*
