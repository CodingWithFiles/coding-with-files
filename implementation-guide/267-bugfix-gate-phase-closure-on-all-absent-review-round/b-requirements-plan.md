# Gate phase closure on an all-absent review round - Requirements
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for making a review round in which
**every launched reviewer is `capture-absent`** consequential at phase closure.

The `a-` plan's goal, the intent behind it, and the scope tension it surfaced to the owner
are not restated here; see
[Goal](a-task-plan.md#goal) — an all-absent round today closes `Finished` with no
phase-level signal, so its recorded dispositions are unverifiable.

**Prohibition carried forward from `a-`, restated because a cited prohibition reads as
permission**: this task does **not** narrow, replace or weaken the shipped `--expect`
per-reviewer visibility, and it does **not** change the direction in which
`CWF::TaskState::review_complete` or `cwf-checkpoint-commit` fail. Both fail wide today
(a doubtful record reads as *less* reviewed) and must still do so afterwards.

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

### Terms

**Evidence-free round** — the backlog entry's "every reviewer `capture-absent`", stated
against terminality rather than against one token. See FR1.

**Off-record evidence marker** — the record an owner leaves to carry an evidence-free round
forward on evidence that was never written to disk. Deliberately **not** called an
*acknowledgement*: `.cwf/docs/glossary.md` already reserves that word for the single line a
changeset reviewer sends in place of repeating its report, and it is quoted from ten agent
definitions and two exec SKILLs. One word with two referents in those same documents is the
drift the glossary entry exists to prevent. If the design keeps this concept, it gets its
own glossary entry (FR4).

### Core Features

- **FR1 — The evidence-free condition is defined by terminality, and is decidable from the
  record.**
  A review round is **evidence-free** when the phase launched at least one reviewer and
  **no** launched lens reached a terminal state (`no findings` or `findings`).
  - AC1.1: The condition is decided from the phase's own wf file — its recorded roster and
    its recorded review states — with no dependence on the session transcript, task
    notifications, or scratch-directory contents.
  - AC1.2: The test is **terminality**, not equality against the string `capture-absent`.
    Two shapes make a token test wrong, and both are reachable today:
    a round of four `capture-absent` plus one `error` produced no evidence at all yet would
    escape a token test; and the plan family records the **qualified** form
    `capture-absent: no report captured (…)` (`.cwf/docs/skills/plan-review.md`), which a
    token test never matches, so the gate would silently never fire on `b`/`c`/`d`.
    `%REVIEW_TERMINAL` in `CWF::TaskState` is the existing closed set and is the one the
    condition is judged against.
  - AC1.3: A phase that launched **no** reviewers is **not** evidence-free. Zero-launched is
    a legitimate shape (on-main, empty changeset, over-cap with no docs) and is out of this
    task's scope; the round has no reviewers to be absent.
  - AC1.4: A `## Changeset Review — Code (Deferred)` section is out of scope. `deferred` is
    already decisive on its own in `review_complete` and this gate does not re-litigate it.
  - AC1.5: The gate judges a phase **at closure only**. It never re-judges an already-closed
    phase, so historical files predating the roster field are not retroactively caught.

- **FR2 — An evidence-free round is surfaced at phase closure, not only per section.**
  - AC2.1: Closing a phase whose round is evidence-free produces a signal naming the phase
    and the roster that came back empty.
  - AC2.2: That signal is distinguishable from the existing per-reviewer `missing:` /
    `capture-absent` reporting; a reader can tell "the round produced nothing" from
    "one reviewer was uncaptured".
  - AC2.3: **Closure is a set of write paths, not a single implied one.** The design must
    enumerate every path that writes a terminal status — `cwf-checkpoint-commit`,
    `cwf-set-status`, and any agent that types `**Status**: Finished` into the file directly
    — and state for each whether it is gated, or why it need not be. A gate placed only on
    `cwf-checkpoint-commit` is bypassed by `cwf-set-status`, which performs no caller check
    (`CWF::TaskState`, "the normalising write path"). This is `a-`'s Risk 2 recurring at a
    different locus.
  - AC2.4: The signal **extends or subsumes** `cwf-checkpoint-commit`'s existing
    not-review-complete warning; it does not sit beside it. Two warnings about the same round
    in the same output is how the per-reviewer `missing:` reporting became noise.
  - AC2.5: `security-review-classify` may still report an all-missing round on its own line
    for the record. What it may not be is the gate: its exit status is read by the agent that
    has already skipped this signal twice.

- **FR3 — A phase-level record, distinct from the per-section states.**
  Five `**State**: capture-absent` lines are already in the file today, so "a reader can
  tell" is satisfied by the status quo and is not a criterion. What is missing is a
  phase-level fact.
  - AC3.1: After closure, the wf file carries a **single phase-level record** that the round
    was evidence-free — one derived statement, not five per-section states a reader must
    aggregate.
  - AC3.2: The record distinguishes an evidence-free round carried forward under an
    off-record evidence marker from one that was re-run and captured.

- **FR4 — Proceeding is possible; neither silence nor self-certification can do it.**
  Task 239's own evidence-free rounds were substantively reviewed — the reports existed in
  context, just not on disk — so a gate with no way past would have blocked the task that
  found the defect.
  - AC4.1: An owner can carry an evidence-free phase to a terminal status.
  - AC4.2: **The marker is the human owner's, not the agent's.** The agent asks; it does not
    self-certify. Without this, the party whose round produced no evidence authors its own
    exemption — the posture `security-review.md` already rejects for verdicts and the roster.
    State the anti-rationalisation rule in the same place: *an evidence-free round is not to
    be reasoned into a captured one because the reports were seen in context* — which is
    precisely the reasoning Task 239's record contains.
  - AC4.3: The marker is **written by a registered helper with write-side validation**, on
    the `reviewers_launched_set` pattern — not by direct wf-file editing. The helper is
    registered in `.cwf/security/script-hashes.json`.
  - AC4.4: **A malformed marker fails CLOSED.** This is the opposite direction to FR5's
    roster rule and must be stated as its own criterion: an empty, duplicated, fenced or
    out-of-section marker does **not** open the gate. Applying FR5's wide-degrade here would
    make a one-character malformation a bypass.
  - AC4.5: Any free-text reason the marker carries is model-written markdown reaching an
    agent-read sink; diagnostics about it name a **class**, never the text (threat category
    (c), prompt injection, in `.cwf/docs/skills/security-review.md` § "Threat categories" —
    not this document's FR4).
  - AC4.6: The marker records that evidence was **not** on disk, as a single phase-level
    statement. It does not annotate individual dispositions — who would write those marks and
    when is unscoped and out of this task.
  - AC4.7: **A marker does not make the phase terminal for anchor purposes.** The round's
    content stays inside the next reviewer's window. Admitting a marked state into
    `%REVIEW_TERMINAL` would advance `**Review Anchor**` past a phase with no on-disk review
    evidence — a narrowing change, in the one direction `review_complete` and
    `security-review.md` both forbid, and one that produces no visible symptom.
  - AC4.8: **Inaction's consequence is stated, not assumed.** AC4.2 as first written ("taking
    no action must not be a way past the gate") is in tension with NFR5's "never aborts after
    a successful commit", under which a warning *is* something inaction gets past. The
    requirement is: either the gate sits on a path where refusal is possible before the
    commit, or inaction leaves a durable **non-terminal** record. The design must say which;
    it may not take the weaker reading by default.

- **FR5 — The working path is untouched, and the shipped roster contract is reused, not
  rebuilt.**
  - AC5.1: A round with at least one lens in a terminal state closes exactly as it does
    today — no new prompt, no new output, no new failure mode.
  - AC5.2: A phase with no review concept at all — **`a`, `e`, `h`, `i`, `j`**, the list
    `CWF::TaskState` already records — closes exactly as it does today. `b`, `c`, `d`
    normally *do* record a round and are in scope (FR7); a `b`/`c`/`d` file that recorded no
    round is the zero-launched case of AC1.3, not a review-free phase.
  - AC5.3: No existing test's **subject behaviour** changes. Expectation edits are permitted
    only where the fixture is itself an evidence-free round — otherwise the criterion is met
    by weakening the gate rather than by preserving the working path.
  - AC5.4: **Roster validation is not re-specified.** `reviewers_launched_get` already
    returns a failure *class* (`<empty>`, `<unknown reviewer name>`,
    `<outside Task Reference>`) for the empty / malformed / out-of-section shapes, already
    never echoes the offending text, and `review_complete` already `carp`s and returns 0 on
    it. This task **reuses** that and adds no second roster parser. Re-deriving it is the
    fence-blind-scan class of bug Task 266 just fixed.
  - AC5.5: The one novel roster case: a file recording only non-terminal states with **no**
    roster line is evidence-free. An absent roster is the normal state of pre-field files, so
    it must not fire the gate on a file recording no review states at all.
  - AC5.6: **Non-regression, already delivered**: an evidence-free round already fails
    `review_complete`, so the anchor already stalls and the unreviewed content already stays
    in every later window. Nothing in this task builds a second window-preservation path; the
    requirement is that this behaviour is unchanged.

- **FR6 — One normative statement, and one deterministic enforcement point.**
  These are two different things and the plan previously conflated them. A contract document
  consumed by an agent is **advisory**; NFR4 asks this gate to hold with zero exceptions.
  - AC6.1: Exactly **one** normative statement of the rule exists, consumed by every
    review-bearing phase. No second copy that can drift.
  - AC6.2: There are **two** classification contracts today, not one:
    `.cwf/docs/skills/security-review.md` owns the exec shape, and
    `.cwf/docs/skills/plan-review.md` owns the plan shape with its own states and its own
    `Report:` corroboration. The design names which is the single normative home, or moves
    the statement to a shared one. Writing into the exec contract alone satisfies AC6.1's
    letter and scopes the plan family out.
  - AC6.3: A **deterministic** enforcement point on the closure path fires whether or not the
    agent read the contract. A design satisfying AC6.1 with a document alone does not satisfy
    this. `cwf-checkpoint-commit` is the closure helper for all three families, so one code
    locus can cover `f`, `g` and every plan phase without per-family machinery.

### User Stories
- **As the task owner** I want a phase that produced no review evidence to say so at
  closure **so that** I do not learn months later that a green phase was never reviewed.
- **As a later reader of a task's record** I want one phase-level statement that the round
  was evidence-free **so that** I know which recorded dispositions are corroborated and
  which are not, without reconstructing it from five sections.

## Non-Functional Requirements
### Performance (NFR1)
- **At most one additional read of the wf file**, shared with the existing readers — not
  "no additional read". `cwf-checkpoint-commit` writes `Finished` *before* it reads any
  review content (`review_complete` runs later, after the commit), so a gate that must fire
  before the commit necessarily reads earlier than the current path does. The earlier
  "no additional file scan" wording forbade the only correct locus.
- No subprocess and no network call. No stated millisecond target: the work is a comparison
  over lines already in memory, and a number no one will measure is ceremony.

### Usability (NFR2)
- The signal states the phase, the roster, and what to do next — read
  `.cwf/changeset-review-capture.log` for the cause, then re-run or record an off-record
  evidence marker. A gate the owner cannot act on is a gate that gets worked around.
- Wording follows the existing helper diagnostics in tone and shape; it must not read as a
  crash.
- The marker path is discoverable from the signal itself, not only from the contract
  document.
- **The diagnostic classes are enumerated** — evidence-free round, roster-undecidable
  (FR5 AC5.4), marker-malformed (FR4 AC4.4) — as a closed set, so the messages are a
  checkable list rather than incidental strings.

### Maintainability (NFR3)
- The condition is computed from the existing roster and state readers in `CWF::TaskState`,
  not from a second parse of the same file. A second parse is how the fence-blind roster
  scan bug got in. Preferably the existing union walk in `review_complete` returns a
  *reason* rather than a standalone predicate re-deriving the denominator.
- **The record reuses the existing writer and line shape** — the
  `- **Key**: Value` idiom inside `## Task Reference`, written by the same single-key
  replacement path as `Review Anchor` and `Reviewers launched`. A third key of that shape
  needs no new parser; a free-text note or a new section does.
- The rule has exactly one normative home, and one deterministic enforcement point (FR6).
- Unit-testable against fixture wf files, without needing a live reviewer run.

### Security (NFR4)
- This is an integrity signal. It must not be silenceable by any action that leaves the
  record looking clean — no "mark reviewed" convenience, no recompute-style no-op.
  Surfacing is the feature; the friction is the point.
- The gate must not be defeatable by malforming the roster (FR5 AC5.4) **or** the marker
  (FR4 AC4.4) — noting the two fail in **opposite** directions.
- No new prompt-injection surface: the inputs are model-written markdown already read by
  this path, and diagnostics report classes, not attacker-chosen text. Threat category (c)
  in `.cwf/docs/skills/security-review.md` § "Threat categories" — not this document's FR4.
- Threat categories (a) bash injection, (b) git/user output without `-z`, and (d) unsafe
  environment-variable handling are **considered and not applicable**: the change reads an
  already-read file through existing readers and adds no command construction, no git-output
  parsing and no new environment input. Recorded so a later reader can tell "considered and
  N/A" from "not considered".
- No new file writes outside the paths the closure path already writes; no widening of any
  recorded permission.

### Reliability (NFR5)
- Fails wide: where the gate cannot decide the *round*, the phase reads as *less* reviewed,
  never more. The marker is the stated exception and fails closed (FR4 AC4.4).
- Never aborts after a successful commit. The existing rule that everything on the anchor
  path is "a silent no-op or a warning, never an exit" holds — any refusal must happen
  **before** the commit or not at all. FR4 AC4.8 governs what follows from that.
- Idempotent: re-running closure on an already-closed phase does not double-record or
  corrupt the marker.

## Constraints
- Perl core modules only; POSIX-only; `use utf8;` in every file under `.cwf/`.
- Recorded permissions are a **ceiling**: nothing may raise a mode bit. Any new or changed
  script or behaviour-binding document must be registered in
  `.cwf/security/script-hashes.json`.
- Hook registrations and agent definitions load at session start, so a live all-absent round
  may not be reproducible in the authoring session; verification must not depend on it.
- CwF eats its own dog food — this task's own `f` and `g` phases run the changed contract,
  so a regression surfaces immediately and must not be able to block the task irrecoverably.
- The `## Standing Requirements` block above is project text and is not edited by this task.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: ~1 day. Not triggered.
- [ ] **People**: single worker. Not triggered.
- [ ] **Complexity**: one concern — a gate on one condition. Not triggered.
- [ ] **Risk**: risks are about choosing the locus, not about isolating parts. Not triggered.
- [ ] **Independence**: the definition and the gate are one decision. Not triggered.

**Result**: 0 of 5 signals. No decomposition. Unchanged from `a-`.

## Acceptance Criteria
- [ ] AC1: An evidence-free round cannot reach a terminal status silently — closure surfaces
      it, and one phase-level record retains it (FR1, FR2, FR3).
- [ ] AC2: The owner, not the agent, can carry such a round forward, through a
      helper-written marker that fails closed and does not advance the review anchor (FR4).
- [ ] AC3: Rounds with at least one terminal lens, phases with no review concept, and phases
      that launched no reviewers are unaffected (FR1 AC1.3, FR5).
- [ ] AC4: Neither a malformed roster nor a malformed marker makes an evidence-free round
      read as reviewed (FR5 AC5.4, FR4 AC4.4).
- [ ] AC5: One normative statement plus one deterministic enforcement point cover every
      review-bearing phase, exec and plan alike, with no second copy (FR6).
- [ ] AC6: **A new test demonstrates the defect against current behaviour** — the
      evidence-free case fails before the change and passes after. A test that passes before
      the fix is testing the wrong thing.
- [ ] AC7: Tests run without a live reviewer and cover: the four round shapes (evidence-free,
      partial, none-absent, zero-launched); the mixed `capture-absent` + `error` shape; the
      qualified plan-family state string; the roster shapes (absent, empty, malformed,
      out-of-section); marker present / absent / malformed; and re-run idempotency.

## Plan Review — requirements

Plan revision reviewed: `812c7de89edeb89735f4815414641d4b039efe3f`
Run key: `812c7de89ede`

### Security Review

**State**: findings

Summary: FR4's acknowledgement — the new way past an integrity gate — lacks provenance, malformation-direction (must fail closed, unlike FR6's roster) and anchor-non-advancement requirements; plus an AC4.2/NFR5 conflict over whether the gate can refuse at all.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/requirements/812c7de89ede/security.md`

### Best-Practice Review

**State**: findings

Summary: gate's normative home is a prose contract while the plan demands zero-exception enforcement; acknowledgement actor unspecified so the agent can self-certify past it; and a bugfix plan with no requirement that a new test fail before the fix

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/requirements/812c7de89ede/best-practice.md`

### Improvements Review

**State**: findings

Summary: requirements restate shipped roster-validation and record-legibility behaviour as new work, and the all-absent condition as worded never matches the qualified state string plan phases actually record

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/requirements/812c7de89ede/improvements.md`

### Robustness Review

**State**: findings

Summary: Mixed absent+error round is specified out of the gate with nothing else catching it; AC3.1 already passes today; NFR1 forbids the only pre-commit locus; closure has ungated entry points beyond cwf-checkpoint-commit.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/requirements/812c7de89ede/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan reuses the word "acknowledgement" for a second, unrelated referent the glossary already reserves, and mis-lists the plan-review phases as review-free, which lets the in-scope plan family be scoped out

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/requirements/812c7de89ede/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All functional requirements were implemented and are covered by named cases in
`t/closure-gate.t` and `t/checkpoint-anchor.t`.

**NFR4 was corrected during `g-`.** Its category (d) clause recorded "no new environment
input" — true when written, and superseded by design decision D9, which introduced exactly
that: an ambient-process-input dependency (cwd → `cwf-project.json` → strictness list) on a
security gate's configuration. `e-` had inherited the clause verbatim, so nothing tested it.
The clause now states that (d) was re-examined after D9 and is accepted unguarded with the
residual named; **TC-53** is its characterisation, measuring the surface in both directions.
Categories (a) and (b) were re-checked and stand — nothing here constructs a shell command
or parses git porcelain.

## Lessons Learned
A requirement can be invalidated by a decision taken *downstream* of it, and nothing in the
phase order forces a backward sweep. NFR4 was true when written and false by the time it was
tested against, and it reached `e-` unchanged because inheritance is verbatim by default.
When a mid-plan decision changes a property, re-check the earlier plan files it invalidates,
not only the later ones it feeds.
