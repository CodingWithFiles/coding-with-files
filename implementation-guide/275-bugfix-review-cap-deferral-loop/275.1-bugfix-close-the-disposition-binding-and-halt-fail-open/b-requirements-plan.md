# Close the disposition binding and halt fail-open - Requirements
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Specify what S1, S3, S2 and S6 of
`implementation-guide/275-bugfix-review-cap-deferral-loop/d-implementation-plan.md` must achieve — the disposition
record's tamper evidence, the halt's closure refusal, the discharge record, and four small
fixes — as observable behaviour, so design and tests are judged against outcomes rather than
against the parent plan's mechanism.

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

## Relationship to the parent's requirements

This subtask discharges the parts of Task 275's **FR12** and **FR6** that did not ship, plus
the halt amendment to **FR2**. It does not reopen them. Parent files are cited by bare name
(`b-requirements-plan.md` etc.) and all live in
`implementation-guide/275-bugfix-review-cap-deferral-loop/`. Where this file and the parent's
requirements differ, the difference is stated at the requirement and is deliberate. **One
is**: parent FR12 property 3 names the anchor as part of a record's identity. That is
withdrawn (parent `d-` S1, lines 190-205): the anchor is rewritten whenever an earlier phase
re-runs, so binding it strands honest records. FR1.5 below is the requirement that withdrawal
protects, and NFR4 states what it costs.

**Still retired, and not to be reintroduced by this subtask** (parent D11): FR5's discharge
predicate, a `Discharged-by:` field, a confined-pointer test, a window comparison, and any
change to `_lens_corroborated`. Nothing from parent FR13 or FR14 — those are 275.2.

## Functional Requirements
### Core Features

- **FR1 — A disposition record is relied on only if this writer produced it, for this file.**
  Restates parent FR12's properties as tests.
  1. An edit **inside** the record — reason, window line, heading qualifier — is detected.
  2. An edit **elsewhere** in the document does not invalidate the record.
  3. A record copied into a **different wf file** does not verify there — including a copy
     between a task and its own subtask, and between two phases of one task.
  4. An honest record **verifies at the point of reliance** after the status line, the
     review round and `## Actual Results` have been written beneath it.
  5. An honest record **still verifies after an earlier phase of the same task is re-run**
     and its checkpoint rewrites this file's review anchor.
  6. A record whose **integrity line is absent** is not relied on. Today it verifies clean.
  7. A reason whose text begins with either machine-read field token (`window `, `digest `)
     is refused at write time. The off-record evidence marker's reason grammar is unchanged.
  - *Acceptance*: verification occurs at **every** point that relies on a record — the
    closure gate, the anchor-advance judgement, and the disposition reader used by status
    and retrospective — not only at write time.
  - *Acceptance*: what a failed verification does at each point is defined: the closure
    gate refuses, with a diagnosis that says the record was edited or is not this file's —
    distinct from "evidence-free"; the anchor judgement does not count the record as a
    discharge; the reader surfaces it as unverified and never silently omits it.
  - *Acceptance*: a record whose identity **cannot be derived** from the document's path
    (a directory name that does not parse) is treated as unverified, never skipped.
  - *Acceptance*: a record that is **truncated or partially written** is treated as
    unverified, never as absent.
  - *Acceptance*: an honest record that is **last in the file** still verifies after a
    non-heading line is appended beneath it — or, if the extent rule this subtask inherits
    cannot deliver that, the refusal names the cause. S4's extent function is out of scope,
    so the outcome is pinned here and chosen at design.
  - *Acceptance*, **refusal precedence at closure, fixed here**: undecidable fence state,
    then a duplicated or unverified record, then `(Halted)`, then the round arms. A
    `(Halted)` heading refuses closure whether or not it verifies; only the diagnosis
    differs.

- **FR2 — A halted phase never closes.** Whatever other review evidence the file carries —
  including terminal lens sections from an earlier round — a phase whose record is `(Halted)`
  is refused closure.
  - *Acceptance*: the case that closes today (`ROUND_PARTIAL` + `(Halted)`) is refused.
  - *Acceptance*: the evidence-free + `(Halted)` case keeps its current refusal class and
    message.
  - *Acceptance*: a file whose fence state is undecidable **is refused**, and the diagnosis
    is the undecidable one, not the halt.
  - *Acceptance*: absent a verification failure (FR1), no other round shape's refusal class
    changes. The change only ever refuses where closure was allowed, never the reverse.

- **FR3 — Discharging a halt by review leaves a record, and the phase closes.**
  - *Acceptance*: discharging a `(Halted)` or `(Deferred)` record leaves a visible
    `(Reviewed)` record in its place rather than deleting the section.
  - *Acceptance*: a file carrying `(Reviewed)` plus a complete review round **closes**, and a
    later write finds and updates the same section rather than appending a second.
  - *Acceptance*: `(Reviewed)` is not a bar, not a waiver, not a lens state — **and not
    evidence**. A file carrying `(Reviewed)` is judged for closure and for anchor advance
    exactly as a file with no disposition section: with an evidence-free round it is refused;
    with a partial round it closes on the existing floor and does not advance the anchor.
    That partial-round close is the closure gate's standing boundary, not a new exception,
    and the discharge adds no predicate of its own (parent D11 retired it). No status or
    retrospective output presents `(Reviewed)` as proof that review happened.
  - *Acceptance*: discharging a `(Waived)` record succeeds and leaves the waiver in place
    (parent FR6: a waiver is not retracted by a later review).
  - *Acceptance*: discharging an already-`(Reviewed)` record is refused with the helper's
    existing "transition not permitted" exit.
  - *Acceptance*: a discharge requires no free-text reason; an optional one is validated like
    every other.

- **FR4 — Any record can be superseded by a fresh halt, and a superseded route stays counted.**
  - *Acceptance*: a `(Waived)`, `(Deferred)` or `(Reviewed)` record is replaced by `(Halted)`
    when a later breach occurs in the same phase, and that phase then refuses closure (FR2).
  - *Acceptance*: route-to-route transitions keep their current rules.
  - *Acceptance*: the retrospective's status walk still reports a waiver or deferral that a
    later halt superseded — and still reports it after that halt is discharged to
    `(Reviewed)` and after any further re-halt, however long the chain.
  - *Acceptance*: when the record being superseded **fails verification**, the supersession
    records that its kind was unverified, and the retrospective reports it as such — in both
    directions (an edited `(Halted)`→`(Waived)` is not counted as an honest waiver; an edited
    `(Waived)`→`(Halted)` is not silently dropped).

- **FR5 — Task 275's own sealed record has a route out.** The disposition digest has never
  reached `main` or a tag; the only digest-sealed record in the repository is Task 275's
  `(Halted)` in its `f-implementation-exec.md`. (Measured: `git merge-base --is-ancestor
  008d575c main` fails; `git grep` for a digest line finds that one file.)
  - *Acceptance*: that record's shape, once FR1 lands, fails verification and can be
    re-halted and then routed.
  - *Non-requirement*: no installed documentation describes a recipe migration. No installing
    project can hold a pre-change record, so such a sentence would describe a state nobody
    reaches. **If Task 275 merges to `main` before this subtask, this non-requirement is
    void** and the migration sentence is required — that ordering is the owner's.

- **FR6 — Four small defects are removed.**
  - *Acceptance*: a window line containing any non-ASCII digit is rejected.
  - *Acceptance*: a halt recorded without a derivable window still names its phase.
  - *Acceptance*: the machine-readable task status carries the code-review disposition that
    the text status already shows; an absent one encodes as `null`. It carries the kind and
    any failure class **only — never reason text**, because that output is read into model
    context.
  - *Acceptance* (checked at review, not by a test — a comment's position is not
    behaviour): the explanatory comment for the unreviewed-marker predicate sits directly
    above that predicate.

- **FR7 — The installed documentation matches the new behaviour.** No sentence describing the
  halt, the routes or the discharge states the pre-change contract.
  - *Acceptance*: the halt's closure refusal is described as unconditional, not as a
    consequence of an evidence-free round.
  - *Acceptance*: the transition rules are described as "a route may not become another
    route; any record may be superseded by a fresh halt".
  - *Acceptance*: the discharge is described as rewriting the record, not removing it; the
    helper's usage text and exit-code table agree; the glossary names the fourth qualifier.
  - *Acceptance*: the source comment that argues for whole-document digest scope, and its
    false "runs to EOF" claim, are rewritten in the same change as FR1.
  - *Acceptance*: the installed statement of what the binding detects names NFR4's two
    accepted residual risks — section deletion and same-file replay — rather than implying
    the binding covers them.

### User Stories
- **As an** operator resuming a halted phase **I want** a refusal that says whether the
  record was edited or merely unreviewed **so that** I take the right route instead of
  treating a correct refusal as a broken tool.
- **As a** maintainer reading a retrospective **I want** a waiver superseded by a later halt
  still counted **so that** the waiver rate stays honest.

## Non-Functional Requirements
### Performance (NFR1)
- Verification at a point of reliance reads no file that point does not already read; its
  added cost is one digest over lines already in memory.

### Usability (NFR2)
- A verification failure's diagnosis names the file and the class of failure (edited, no
  integrity line, not this file's) and the route out. It is never reported as an
  evidence-free round.
- The discharge route stays cheaper than the waiver route: no mandatory prose.

### Maintainability (NFR3)
- A record's identity is derived in exactly one place and consumed by the writer and every
  verifier.
- No new terminal review token; `%REVIEW_TERMINAL` is unchanged; `halted` does not enter the
  configurable refuse-on-states vocabulary.
- The off-record evidence marker's digest is unchanged.

### Security (NFR4)
- **The adversary is the agent.** The binding is tamper **evidence**, not authentication;
  no document or comment may claim otherwise.
- **Narrowing only.** No change in this subtask makes an unreviewed phase read complete. The
  waiver remains the one deliberate, recorded, permanently visible exception; no second
  exception is added.
- **An ambiguous or unverifiable record resolves to the safe answer**, never the permissive
  one. A verification allowance never reaches a transition laxer than `halted`.
- Neither a waiver reason, a discharge reason, nor a superseded-route line is interpolated
  into an instruction channel, including machine-readable status output (FR6).
- **Accepted residual risks, stated so the documentation does not overclaim (FR7).** The
  binding is keyed on task and phase, and nothing in the file changes per round, so it does
  **not** detect: (a) **deletion of the whole disposition section**, which returns a
  partial-round `(Halted)` file to closing; (b) **replay of an earlier honest record from the
  same file's git history** over a later halt — it verifies, because withdrawing the anchor
  removed the identity's only time-varying part. No in-file control can close (b): a
  sequence number would need a store outside the record to compare against. Both are
  detectable only in git history. Each is pinned by a test asserting today's behaviour, so a
  later change to it is deliberate.

### Reliability (NFR5)
- A verification error at a point of reliance is a refusal, never a skip.
- A partially-written record is an unverified record (FR1), never an absent one.

## Open Decisions
- **Refusal class for a failed verification at closure**: a new refusal code, or a reason
  qualifier on an existing code? FR1 requires only that it be distinct from evidence-free.
  For design.
- **Where the superseded-route fact lives in the record** (FR4): for design; the requirement
  is only the retrospective outcome.
- **Legacy digest-less records**: 18 wf files from before Task 275 carry `(Deferred)` records
  with no window or digest. FR1.6 must not turn them into a noisy new class in status output,
  and must not reopen the absent-digest pass for a permissive kind. How the two are
  reconciled is design's.
- **Exact wording of the accepted-risk statement** in installed docs (NFR4): design.
- **`TemplateCopier` subtask-slug fix** — surfaced at `a-`, still the owner's call, not
  folded in here.

## Constraints
- Scope is parent S1, S3, S2, S6. Nothing from S4 or S5.
- Do not edit Task 275's `f-implementation-exec.md`; its halt record migrates when Task 275's
  `f-` resumes, by FR5's route (halt → halt).
- Every changed hash-registered file is re-recorded in the same commit; never
  `cwf-manage recompute-hashes`; edited scripts are restored to their recorded mode.
- Perl core modules only; `use utf8;`; POSIX-only; tests use fixtures, never the live task
  tree.

## Decomposition Check
- [ ] **Time**: No.
- [ ] **People**: No.
- [x] **Complexity**: Seven requirements, but FR1/FR3/FR4/FR5 are one mechanism seen from four
      sides.
- [ ] **Risk**: FR1 is high-risk and cannot be isolated from FR4/FR5.
- [x] **Independence**: FR2 and FR6 are separable.

Not decomposing further; reasoning unchanged from `a-task-plan.md` § Decomposition Check —
FR6 is the release valve if this subtask's own window approaches the cap.

## Acceptance Criteria
Every AC naming a defect that exists today (AC3, AC6, AC10) is written **failing first**
against the current code, then passing.

- [ ] AC1 (FR1.1–1.3): in-record edit, cross-file copy, task↔subtask copy and copy between
      two phases of one task each refuse.
- [ ] AC2 (FR1.2, 1.4, 1.5): an honest record verifies after content below it is written,
      after its anchor line is rewritten, and when it is last in the file with a non-heading
      line appended (or refuses naming the cause, per FR1).
- [ ] AC3 (FR1.6): a record with no integrity line refuses at closure and is not a discharge.
- [ ] AC4 (FR1.7): a reason beginning `window ` or `digest ` is refused; the marker's reason
      path is unaffected.
- [ ] AC5 (FR1): each point of reliance verifies, with the defined outcome on failure; an
      underivable identity and a truncated record are unverified; closure refusal precedence
      is as FR1 fixes it, including an unverified `(Halted)`.
- [ ] AC6 (FR2): `ROUND_PARTIAL` + `(Halted)` refuses; undecidable fence + `(Halted)` refuses
      with the undecidable diagnosis; evidence-free + `(Halted)` unchanged.
- [ ] AC7 (FR3): discharge leaves `(Reviewed)`; `(Reviewed)` + complete round closes;
      `(Reviewed)` + evidence-free round refuses; `(Reviewed)` + partial round closes without
      advancing the anchor; second discharge refused; waiver untouched by discharge;
      `(Reviewed)` is not bar, waiver or lens.
- [ ] AC8 (FR4): waived/deferred/reviewed each re-halt and then refuse closure; waiver → halt →
      reviewed → halt still reports the waiver; re-halting over an unverified record records
      it as unverified, in both directions.
- [ ] AC9 (FR5): a record shaped like Task 275's `f-` record, sealed under the current recipe,
      fails verification after FR1 and re-halts then routes.
- [ ] AC10 (FR6): the three behavioural defects each have a failing-then-passing test; the
      comment move is checked at review.
- [ ] AC13 (NFR4): section deletion and same-file replay are each pinned by a test asserting
      the accepted behaviour.
- [ ] AC11 (FR7): no installed sentence states the pre-change contract.
- [ ] AC12 (NFR3/NFR4): terminal token set, refuse-on-states vocabulary and marker digest
      unchanged; full suite green; `cwf-manage validate` clean.

## Plan Review — requirements

Plan revision reviewed: `a3d85a4e5bb79b180a394e2545b232fb26994847`
Run key: `a3d85a4e5bb7-1789470778`

Capture note: the first capture of all five reviewers stored each one's post-hand-back
acknowledgement rather than its report and classified `error`. Each reviewer was resumed and
re-emitted its report as its final message; the second capture classified as below with
`run-attribution: ledger-absent` (the resumed captures carried no launch record). Filed in
`BACKLOG.md`.

### Security Review

**State**: findings

Summary: dropping the anchor from record identity lets an old waiver be pasted back over a later halt and still verify; discharging a halt to Reviewed can drop a superseded waiver from the retrospective count; Reviewed is not barred from standing in for review evidence; undecidable-fence-plus-halt is not stated to refuse; new JSON status field not barred from carrying reason text

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/requirements/a3d85a4e5bb7-1789470778/security.md`

### Best-Practice Review

**State**: findings

Summary: halt fail-open and integrity-line-absent bugs lack a failing-test-first criterion, and the copy-between-phases-of-one-task rejection case is missing from acceptance criteria

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/requirements/a3d85a4e5bb7-1789470778/best-practice.md`

### Improvements Review

**State**: findings

Summary: the requirement to migrate records sealed under the old digest covers none outside this unmerged branch (the one that exists already re-halts today), so it adds installed doc text for nobody; a test is also demanded for moving a comment, and one criterion fixes where superseded-waiver data lives while claiming to leave that to design

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/requirements/a3d85a4e5bb7-1789470778/improvements.md`

### Robustness Review

**State**: findings

Summary: discharging a halt lets a partial review round close, re-halting over a tampered record erases the evidence, and several failure shapes (partial record, record last in the file, record removal or replay) have no defined safe outcome

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/requirements/a3d85a4e5bb7-1789470778/robustness.md`

### Misalignment Review

**State**: no findings

Summary: requirements reuse the existing disposition digest, qualifier and transition code, and follow the hash, Perl, glossary and citation conventions; nothing reinvented

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 275.1
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All functional and non-functional requirements addressed; acceptance criteria verified by
the 31 test cases in `e-testing-plan.md`, all PASS. Two requirements were narrowed in the
recording rather than in substance: the binding's identity claim now says what it does not
distinguish (a same-numbered task in another checkout), and the two residual gaps the
binding cannot detect — whole-section deletion and same-file replay — were accepted by the
owner on 2026-09-15 and pinned by TC-27.

## Lessons Learned
Stating what a control does *not* catch turned out to be part of shipping it. The
requirement as first written implied a stronger claim than the mechanism supports, and the
correction came from a reviewer rather than from the requirements round.
