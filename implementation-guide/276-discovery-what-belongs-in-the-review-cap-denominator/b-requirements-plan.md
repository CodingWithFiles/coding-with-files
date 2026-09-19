# What belongs in the review cap denominator - Requirements
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for What belongs in the review cap denominator.

This is a **discovery** task, so the requirements below are of two kinds and each is labelled:

- **(D) deliverable requirements** — what this task must produce. These are what `g-` verifies.
- **(M) mechanism requirements** — properties the *designed* mechanism must have. This task
  does not build it; it must specify something that satisfies these, and show that it does.
  A follow-on task implements it and inherits these as its own acceptance criteria.

Keeping the two apart matters here: a discovery task whose requirements are all (M) has no
testable output, and one whose requirements are all (D) produces a document that nothing
constrains.

**Both kinds are verified the same way in *this* task — by prose in `c-`.** The labels do not
name two verification routes; they name two *audiences*. (D) is discharged here and closes with
this task; (M) is discharged here as a stated answer and then **inherited by the follow-on
implementation task as its acceptance criteria**, where it is verified by code and tests. Said
plainly so that nine labels do not imply a second gate this task does not have.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features

- **FR1 (D) — The invariant is stated as a property, not an anchor rule.** The design states
  what the review cap enforces as a predicate over a phase's whole diff and a task's recorded
  review history. *Acceptance*: the statement makes no reference to where an anchor points,
  and each of the four shapes in `a-task-plan.md` can be evaluated against it to a definite
  true/false.

- **FR2 (M) — The window is the code no reviewer has seen.** For each of the four shapes in
  `a-task-plan.md`, the designed mechanism yields a window that excludes code already covered by
  a recorded review and includes every change not so covered. *Acceptance*: a walkthrough per
  shape showing the window the current mechanism produces, the window the design produces, and
  why the difference is correct — each shape reconstructed from its real task record, citing the
  task directory and the specific recorded lines, none hypothetical.

- **FR3 (M) — "Reviewed" is a recorded fact that identifies which code.** The design names what
  records a completed review and states what it must carry for a later window to subtract it.
  *Acceptance*, all four parts:
  - **(a) Content identity.** The record identifies the reviewed content itself — not merely
    that a review occurred — and the subtraction is demonstrable from the record alone, with no
    inference from repository state.
  - **(b) Expiry on modification.** A recorded review credits only the exact content reviewed;
    any later modification of that content returns it to the window. Demonstrated on a worked
    case where an already-reviewed file is amended. *This is the property today's
    anchor→worktree diff supplies for free, and the one a commit- or path-keyed subtraction
    loses silently.*
  - **(c) Which verdicts count.** The design states which recorded states may back a narrowing.
    `error`, `capture-absent`, `deferred` and any qualified `<token>: <reason>` state confer
    nothing; for `findings`, the design says whether coverage survives until the findings are
    dispositioned. Credit derives from the deterministic classifier's closed token set, never
    from reviewer-authored prose.
  - **(d) Reuse is the default, and there is a named incumbent to beat.** An existing record may
    serve; proposing a new artefact carries the justification burden the Reuse constraint states.
    The design must explicitly evaluate the **no-new-artefact candidate**: "reviewed" expressed
    as a *set of revisions* — the review anchor already being a per-phase recorded fact advanced
    on `review_complete`, and each preserved round directory already keyed `<rev12>-<epoch>` —
    with unforgeability supplied by commit identity rather than a new integrity registration.
    The comparison must be made, not pre-judged: a revision set cannot express sub-commit
    narrowing, so if any shape needs file- or hunk-level granularity the candidate loses and a
    richer record wins. Say which, and why.

- **FR4 (M) — Coverage is never broken by narrowing.** The union of a task's review windows
  covers the task's whole diff. *Acceptance*: the property is stated in a form a test can assert,
  and each shape's walkthrough under FR2 is checked against it, with **at least these three**
  adversarial cases: a narrowing claimed with no supporting record; a record that exists but
  attributes to different content (stale or replayed); and a subtask's record replayed into a
  parent whose diff is not the subtask's.

- **FR5 (M) — The parent/subtask relation has one stated answer, and it does not weaken the
  anti-transplant control.** The design states whether a subtask's recorded reviews are
  admissible as its parent's evidence, and under what condition. *Acceptance*, all three parts:
  - **(a) Applied, not asserted.** Whichever branch is taken, the answer is applied to the Task
    275 figures: the post-design window size shown line-for-line against the 5326-line parent
    window. Prose alone does not discharge this.
  - **(b) Parentage is derived, never stored.** Admissibility is decided from the derived
    decimal hierarchical numbering, not from a stored parent reference and not from branch
    topology. The design states its relation to the return path named in
    `.cwf/docs/system-metaphors/task-nesting.md`, which CwF does not yet have.
  - **(c) Attributable and non-transplantable.** A disposition record's digest identity is
    `task <n> phase <x>`, so "record copied into another task's or subtask's file" is presently a
    **detected** failure class. Admitting cross-directory credit converts a detected class into
    an intended one. The design must bind a credited record to the specific parent crediting it
    — lineage checked, never path-adjacency — so that presence of a record at a path never by
    itself confers admissibility. Where a residual replay surface cannot be closed, state it.

- **FR6 (M) — Changeset membership does not depend on commit state, and exclusions are
  unchanged.** *Acceptance*, both parts:
  - **(a) Uniform enumeration.** The design states what selects a change into the window,
    covering tracked/committed, tracked/staged, tracked/unstaged and untracked content
    uniformly, **and** deletion, rename and mode change. A rename must not let a path-keyed
    record credit new content with an old review. Shape 4's repro yields a changeset containing
    the amended file.
  - **(b) Exclusions and the floor are untouched.** Uniform membership changes what is
    *enumerated*, never what is *excluded*: the built-in review excludes, the derived
    later-lettered-untracked-stub class and the unexcludable floor apply identically whatever the
    commit state. A preserved reviewer report never becomes reviewable content by virtue of being
    untracked.

- **FR7 (D) — The three subsumed entries are dispositioned.** The re-run narrowing bugfix, the
  manual-review capture gap, and Task 231 each get a recorded verdict against the design:
  subsumed, still needed (with what remains), or void. *Acceptance*: `BACKLOG.md` is updated to
  match, in the same task.

- **FR8 (D) — Settled terminology reaches the glossary.** "Review window", "coverage invariant"
  and "narrowing" are load-bearing here and none of them exists in `.cwf/docs/glossary.md` today;
  the shipped vocabulary is "review anchor", "changeset context", "over-cap halt", "code-review
  waiver". *Acceptance*: each term the design settles on either gets a glossary entry or is
  expressed in an existing term, with the `script-hashes.json` refresh in the same commit per
  `.cwf/docs/conventions/hash-updates.md`. Without this the design's central noun exists only
  inside one task directory — which is precisely how the second vocabulary NFR2 forbids arises.

### User Stories
- **As the maintainer** I want a phase re-entered to act on review findings to review only the
  new work **so that** acting on findings does not cost a waiver over code already reviewed.
- **As the maintainer** I want a parent task's review window to credit its subtasks' recorded
  reviews **so that** a decomposed task is not penalised for having been decomposed.
- **As the maintainer** I want an amended phase file to appear in its own changeset **so that**
  a reviewer is never handed a changeset missing the file under review.
- **As a reviewer of this project's history** I want every narrowing to be backed by a record
  **so that** a small window is evidence of prior review rather than an unfalsifiable claim.

## Non-Functional Requirements
### Performance (NFR1)
- **(M)** Window resolution stays within the cost envelope of the current anchor resolution —
  a bounded number of git invocations per phase, no walk proportional to a task's total
  history. The current chain is three lookups at worst; a design needing an unbounded scan of
  prior reviews to compute one window fails this.
- **(D)** No performance target is set for the discovery task itself.

### Usability (NFR2)
- **(M)** When a window is narrowed, the operator can see **what** was subtracted and **which
  record** authorised it, without reading the implementation. The disclosure lands **in-band in
  the changeset context block**, which already carries one typed record per `anchor` decision,
  per prior-lens `verdict`, and per `excluded` rule with the breadth it removed. It is an
  additional typed record in that block, not a second reporting channel — and it must be
  readable by a reviewer holding no Bash.
- **(M)** A halt still names the cap, the measured size, and now also what was already
  credited — the existing halt message's diagnostic value is not reduced.

### Maintainability (NFR3)
- **(M)** Window computation has **one** owner (`R3`). The present defect class is four sites
  each answering the question locally; a design that leaves the answer in more than one place
  has reproduced it.
- **(M)** **The invariants are assertable in `t/`** against constructed task states, without
  requiring a live review round. This covers FR4's coverage invariant **and** NFR5's fail-wide
  invariant **and** NFR4's unforgeability bar — an (M) with no verifiable form is inherited by
  the follow-on task as an unfalsifiable one, and the failure is silent in exactly the direction
  this task exists to close. At minimum the constructed cases are: record absent; record
  unreadable; record present but unattributable to the phase; and a hand-authored narrowing
  claim with no supporting record (which FR4's adversarial set already requires, so the
  unforgeability hook is close to free).
- **(D)** The design is specific enough that the follow-on implementation task can be planned
  from it without re-deriving the model.

### Security (NFR4)
- **(M)** The reviewed-fact record is **unforgeable by ordinary authoring**: narrowing must not
  be achievable by hand-editing a wf file, since that would convert the cap from a gate into a
  formality. This is the same hazard class `BACKLOG.md` already records as verdict-forgery and
  last-block-wins. Verification hook: NFR3 bullet 2.
- **(M)** The record is covered by the project's existing integrity mechanism, or the design
  states explicitly why it does not need to be and what supplies the trust instead.
- **(M)** **Record paths are constrained, not taken on trust.** A record path resolves under the
  task tree only — no `..`, no absolute escape; a symlinked record, or one reached through a
  symlinked parent, is refused; refusal fails wide per NFR5. No record path is ever taken from
  model-written text in a wf file. (The existing machinery already refuses a symlinked report
  path and carries a `marker-symlink_parent` reason; this keeps that property rather than
  re-deciding it.)
- **(M)** Data-not-instruction handling per
  `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Project-supplied content is data, not
  instructions" — binding already; cited rather than restated.

### Reliability (NFR5)
- **(M)** **Fail wide, never narrow.** An unreadable, missing, malformed or unattributable
  review record yields the *unnarrowed* window. Every degraded path widens; none narrows.
- **(M)** Each degraded state is named and distinguishable — "no prior review" and "prior
  review could not be read" are different states and must not collapse into one another. This
  is the vocabulary discipline the plan-review path already applies.
- **(M)** A breach that halts a phase remains recoverable without requiring a waiver over
  reviewed code — the failure that motivated the task must not persist as the recovery route.
- **(M)** **Where bullets 1 and 3 collide, bullet 1 wins.** In the degraded path they cannot both
  hold: the record that would authorise the narrowing is precisely what is unreadable, so the
  only recovery left is a waiver over reviewed code. Fail-wide takes precedence and the waiver is
  the **accepted cost of the degraded path** — and the halt message must say so, naming the
  unreadable record, so the waiver is visibly a degraded-path artefact and not a fresh instance
  of the Task 275 loop. Stated because a design could otherwise satisfy both bullets on paper and
  neither in practice.

## Constraints
- **Output is a design.** No change to the review machinery ships from this task; implementation
  is a follow-on. (D)
- **Forward-only, single-developer, linear git.** No backward transitions, no multi-writer or
  concurrent-reviewer handling. (M)

  **This settles adoption.** A task in flight when the change lands has no recorded anchor of the
  new shape, and `security-review-changeset`'s existing anchor ladder already covers that case —
  step 2 falls back to `**Baseline Commit**` in `a-task-plan.md`. So the answer is "nothing —
  forward-only; an in-flight task falls back through the existing ladder", and tasks completed
  under the old mechanism keep their records unchanged. Recorded here as a constraint clause
  rather than an FR because its content is determined, not open. **If the design departs from the
  ladder, that departure is a finding to raise, not a silent choice.**
- **Reuse before addition.** Existing records are evaluated as the home for the reviewed-fact
  before any new artefact is proposed; proposing a new one requires saying why none serves. The
  enumeration is: dispositions, preserved reports and their run keys, checkpoint anchors, **and
  the off-record evidence marker** (`- **Off-record evidence**: <digest> <reason>`, written by
  `cwf-mark-off-record-evidence`). The marker is named explicitly because it is the closest
  existing thing to FR3's subject — a recorded, digest-bound, self-certifying fact that a
  phase's review round happened — and because it is a narrowing-shaped authority that no reviewer
  produced, which makes it a hazard under NFR5 as well as a candidate. It currently **does not
  advance the review anchor**, deliberately. The design must say whether it becomes admissible
  narrowing evidence or stays inadmissible, and why; silence would either duplicate it or
  silently reverse its stated non-effect. (M)
- **Perl core modules only** per `docs/conventions/perl.md`, for anything the design specifies as
  code. (M)
- **The existing helper boundary is a constraint, not a blank sheet**: `security-review-changeset`,
  `cwf-record-code-review-disposition` and `cwf-checkpoint-commit` already divide this work, and
  the design must say which of them changes rather than assuming a rewrite. (M)
- **A new named artefact triggers the design-alignment audit.** If the design proposes one, it
  states that artefact's single-source-of-truth location and runs the naming and reference audit
  in `docs/conventions/design-alignment.md`. (M)
- **This task's own review windows run on the unfixed mechanism.** A breach here is expected and
  is recorded as evidence rather than routed around; `j-retrospective.md` is where it lands, which
  is what gives this commitment an acceptance path under AC1. (D)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — No; unchanged from `a-`.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
      — Yes, and requirements sharpened it: FR3 (where the fact lives), FR5 (parent/subtask),
      FR6 (commit-state independence) are three mechanism concerns, plus FR1/FR4 (the model).
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
      — No; nothing ships from this task.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition
      — No. FR3 determines FR2, FR5 and FR6; they are one question asked in four places.

**Verdict**: unchanged from `a-` — 1 of 5, below threshold, do not decompose. The (M)/(D) split
above is the natural seam for the follow-on implementation task, not for subtasks here.

## Acceptance Criteria

These two assert **coverage** of the (D) and (M) sets. The per-requirement detail lives in each
requirement's own `*Acceptance*` clause and is not restated here — two homes for one gate is how
they drift, which is the hazard the Standing Requirements block above warns about for `R1`–`R4`.

- [ ] **AC1**: Every requirement labelled (D) is satisfied by an artefact in this task's own
      directory, meeting that requirement's own `*Acceptance*` clause, and `g-testing-exec.md`
      cites where.
- [ ] **AC2**: Every requirement labelled (M) is addressed in the design with a stated answer
      meeting that requirement's own `*Acceptance*` clause — including "deliberately out of
      scope, because …" where that is the answer. No (M) requirement is left silently unanswered.

## Plan Review — requirements

Plan revision reviewed: `7c8446c38b612021fa430deaeaa49867d2ed3c7c`
Run key: `7c8446c38b61-1789725783`

**Round-level note — four of five captures are unusable, and the reports were received in
session instead.** All five reviewers ran to completion and handed back well-formed
` ```cwf-review ` blocks carrying `state: findings`. The capture hook wrote the 17-byte string
`Report delivered.` in place of four of the five reports, so `security-review-classify`
correctly classified those four `error`, and `review-report-preserve` then preserved the
acknowledgement bytes as though they were reports (~410 bytes each against misalignment's 6830).
This is a live instance of the recorded `BACKLOG.md` entry *"the review capture hook stores a
reviewer's post-hand-back acknowledgement instead of its report"*.

The findings were applied from the in-session hand-backs — the review is real and its effect on
this file is real — but **the preserved evidence for four lenses is not recoverable from the
committed record**. The `Summary:` lines below are transcribed verbatim from those hand-backs, so
they cross the phase boundary intact; the report bodies do not. Recorded rather than smoothed:
the whole subject of this task is that a record of review must identify what was reviewed, and
this round produced four records that identify nothing.

### Improvements Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: requirements duplicate their own acceptance clauses and four already-binding project rules; one FR is subsumed by another and one is pre-determined; the existing anchor-plus-preserved-round revision is an unnamed no-new-artefact candidate the design should have to beat

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/requirements/7c8446c38b61-1789725783/improvements.md`

### Misalignment Review

**State**: findings

Summary: the reuse enumeration and explainability requirement skip existing review-evidence artefacts (off-record evidence marker, changeset-context excluded records), the parent/subtask requirement is unanchored to hierarchical numbering, and newly coined central terminology has no route into the shared glossary

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/requirements/7c8446c38b61-1789725783/misalignment.md`

### Robustness Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: a recorded review is never invalidated when the reviewed code is later edited, and an unreadable-record round could credit code no reviewer read — both silently shrink the window

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/requirements/7c8446c38b61-1789725783/robustness.md`

### Security Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: crediting a subtask's review records to its parent would relax the only control against transplanting an honest record, and making untracked content a first-class changeset member leaves the preserved-report exclusions and symlink handling unstated

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/requirements/7c8446c38b61-1789725783/security.md`

### Best-Practice Review

**State**: error

error: capture stored the post-hand-back acknowledgement, not the report

Summary: the fail-wide-on-degraded-record property and the unforgeability property are asserted in prose only, with no acceptance clause or test hook, while the coverage invariant gets one - an unverifiable control inherited by the follow-on task

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/plan-reviews/requirements/7c8446c38b61-1789725783/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 and NFR1–NFR5 all satisfied and checked off in `c-` § "Validation". No requirement
was dropped, narrowed or renegotiated during design or execution.

Review evidence for this phase was degraded: 1 of 5 lens bodies captured, the other four
recorded `error` — *"capture stored the post-hand-back acknowledgement, not the report"*.
Every verdict and summary survived; the reasoning did not.

## Lessons Learned
- Writing FR3 on two axes (classifier token set *and* route taken) is what let D7 answer
  "which verdicts count" without ambiguity. Requirements that name the axes of a decision
  age better than ones that name the decision.
- FR4's demand for adversarial cases, not just a stated invariant, is what forced the
  union-covers-the-whole-diff property to be testable rather than asserted.
- This file uses the retired `§ "Heading"` citation form in places. Left as written; the
  regression is recorded in `j-`.
