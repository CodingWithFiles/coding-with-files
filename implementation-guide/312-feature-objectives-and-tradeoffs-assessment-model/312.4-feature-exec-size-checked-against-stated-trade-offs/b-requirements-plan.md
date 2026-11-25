# Exec size checked against stated trade-offs - Requirements
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make f- compare the size of what it produced against d-'s `**Expected size**`, and make
j- record where the model was overridden and why. Why: 312.1 added the expected size,
but nothing reads it back, so a change that grows past its plan goes unremarked
(312 a- § Why).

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
Spends a little **Simple** (one more line to fill in f-, one more j- subsection) and a
little **Efficient** (a measurement per f-) to buy **Useful**: d-'s estimate is checked,
and an override leaves a reason the next task can read. No task-specific factors.

## Functional Requirements
A "new task" below is one created from `.cwf/templates/` after this task ships. Existing
phase files are not changed. "Production edit-lines" has the meaning
`implementation-planning.md`'s "Trade-offs and size" paragraph gives it, the counting
basis d-'s `**Expected size**` already uses. "The model" is the standing-requirements
model (`.cwf/docs/conventions/standing-requirements.md`), not the LLM.

### Core Features
- **FR1 — Measured size**: when f- closes, its record states the production edit-lines
  of the whole f- phase, fix rounds included. The window runs from f-'s recorded
  `**Review Anchor**` to the f- end tree at close (working tree and untracked files,
  measured just before the closing commit). It counts the paths the review cap counts:
  the cap and review exclusions are left out, and so is f-'s own phase file. The number
  comes from a command, not hand arithmetic.
  - The anchor is f-'s recorded one only: no fallback to a wider anchor and no
    narrowing to the last round. "Unusable" means failing any check
    `security-review.md` lists for a recorded anchor (format, ancestry, not too new, a
    checkpoint), not the format check alone.
  - Measuring is read-only: it opens no review round, writes no marker, ref or round
    record, and never writes the live git index. It gives a number at any size, the
    review cap included.
  - Running it again replaces the f- size block; an existing `bought:` or `estimate:`
    line is kept while the outcome is still `over`.
  - AC1: on a fixture task whose f- spans two review rounds, the number equals the cap
    count's basis over the whole window (both rounds), not the last round's. A second
    fixture, over the cap and with untracked files, still gets a number; its round
    count, live index and `git status` are the same before and after. Running twice
    leaves one block. An anchor that passes the format check but names a later commit
    gives `measurement failed: anchor rejected`.
- **FR2 — Comparison**: the same record states d-'s expected size beside the measured
  one, and one outcome:
  - `within`: measured ≤ 1.5 × expected.
  - `over`: measured > 1.5 × expected (and any measured > 0 when expected is 0). The
    record carries a reason slot whose unfilled form is the literal `<bought: … |
    estimate: …>`; the author replaces it with one line that starts `bought:` (what the
    excess bought) or `estimate:` (why the estimate was wrong).
  - `no comparison: <cause>`, where `<cause>` is exactly one of these tokens and never
    carries git output or text from d-:
    - `d- unknown`: d- says `unknown: <reason>` (the reason stays in d-);
    - `d- missing`: no `**Expected size**` under d-'s `## Trade-offs` (older tasks);
    - `d- duplicate`: more than one;
    - `d- not an integer`: the value is not one non-negative integer (the unfilled
      template placeholder included);
    - `measurement failed: anchor missing`, `measurement failed: anchor rejected`, or
      `measurement failed: git error`.
  - The 1.5 factor is provisional. The one pair to hand is 312.1's (62 measured against
    60 expected); later retrospectives revisit it.
  - AC2: each outcome and each `no comparison` token is produced from a fixture; the
    1.5 boundary is tested on both sides; a fresh `over` record holds the literal
    unfilled slot.
  - AC3: no outcome, a measurement failure included, refuses closure or exits non-zero.
    The comparison informs; the author's reason settles it.
- **FR3 — Overrides in j-**: a new task's j- lists, under `## Variance Analysis` as
  `### Overrides`, each decision where the model was overridden, with its reason, or
  "none". An override is a decision that put a lower standing requirement ahead of a
  higher one; whether a decision is one is the author's judgement, not a mechanical
  test. The guidance names what the author checks:
  - f-'s `bought:` line, if any; an `over` whose slot is still unfilled is reported in
    j- as such, never read as "none";
  - the waivers and declines the retrospective skill's Step 6a already has the author
    report (`.cwf/docs/skills/retrospective-extras.md`), cited, not restated.
  - AC4: the j- guidance names both sources and cites Step 6a; nothing in Step 6a is
    copied.

### User Stories
- **As a** task author **I want** f- to show measured against expected size **so that**
  growth past the plan is noticed while the work is fresh.
- **As a** later author **I want** j- to list overrides with reasons **so that** I can
  see where the model was knowingly set aside.

## Non-Functional Requirements
### Performance (NFR1)
- The measurement takes under 5 s on this repo for a 2000-production-edit-line window
  (this repo's effective review cap).

### Usability (NFR2)
- The f- record is one block of at most four lines; an author reads the outcome without
  opening another file.

### Maintainability (NFR3)
- One counting basis: a change to what the review cap counts changes this measure too,
  with no second edit.
- The 1.5 factor is stated once, in the phase doc, and the code that applies it cites it.

### Security (NFR4)
- d-'s value is parsed as a strict integer; nothing in it is evaluated or passed to a
  shell. The measure reads only git and this task's d- and f- files.
- The anchor read from f- must be a full 40-hex sha, checked by the rule
  `security-review-changeset` already applies, before any git call. Git is run with an
  argument list, never a shell string. Anything else is `measurement failed`.
- Nothing from d- but the parsed integer enters the f- record (FR2).
- Any new or edited hash-recorded file has its hash refreshed in the same change.

### Reliability (NFR5)
- Covered by FR2's `measurement failed` tokens and AC3: a failure never yields a number
  or a `within`.

## Constraints
- Perl core only.
- Templates and phase docs shape new tasks only; no migration.
- The f- review rounds and the cap are unchanged: this task reads the count, it does not
  change how review windows are cut.

## Decomposition Check
- [x] **Time**: >1 week? No.
- [x] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? No — measure-and-compare, and the j- section.
- [x] **Risk**: high-risk parts? No; read-only measurement.
- [x] **Independence**: separable? Yes, but small; no split.

## Acceptance Criteria
- [ ] AC1–AC4 above.
- [ ] AC5: tests pin the strict integer parse and the anchor check (a value starting
  with `-` is refused before git) (NFR4).
- [ ] AC6: `prove -rQ t/` passes and `cwf-manage validate` reports no violation
  (baselined items are not violations).

## Review: requirements

Run key: `52b22265bb56-1795608375`

### Improvements Review

**State**: findings

Summary: round-2 points applied; NFR5 and NFR4's third bullet restate FR2's measurement-failed and no-copy rules and can be cut

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/requirements/52b22265bb56-1795608375/improvements.md`

### Misalignment Review

**State**: no findings

Summary: both earlier misalignment points applied; override guidance now cites the retrospective's waiver and decline step, and the measure reuses the review helper's counting basis and private-index pattern

### Robustness Review

**State**: findings

Summary: an anchor checked only for hex format can narrow the size window and give a false within; an over left without a reason line is undefined and invisible to j-; the no-comparison causes are not enumerated and one takes open text; re-running the measurement may duplicate the f- record block

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/requirements/52b22265bb56-1795608375/robustness.md`

### Security Review

**State**: no findings

Summary: live-index write now forbidden and checked in AC1; d- reason text no longer copied, so only a validated anchor and a strict integer reach git or the f- record

### Best-Practice Review

**State**: findings

Summary: round-2 points applied; the read-only measure requirement still prescribes a private index copy in scratch, a design choice the no-live-index need already covers

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/requirements/52b22265bb56-1795608375/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR3 met, with three changes recorded in f- and j-: the record lives in g-, `helper error` replaces `git error`, and `phase set undeterminable` was added.

## Lessons Learned
A requirement that names where a record lives should check that phase's closure gate first.
