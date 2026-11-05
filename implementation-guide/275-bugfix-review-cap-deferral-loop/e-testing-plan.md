# Review cap deferral loop - Testing Plan
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.2
- **Review Anchor**: 0dc151fca7a16f22e7753d782209b82c1ec131df

## Goal
Define test strategy and validation approach for Review cap deferral loop.

## Test Strategy

### What this task is, for testing purposes

Every behaviour that matters here is a **refusal**. The loop shipped because a gate read
as passed when it had not run, so the tests that matter are the ones asserting something
is *refused*, *barred*, or *does not close* — not the ones asserting the happy path
works. A suite green on the positive cases and thin on the negative ones would have
passed against the defect this task fixes.

- **Every negative case is written before its guard.** A guard whose test never failed
  first has not been shown to be doing anything.
- **The fail direction is asserted, not just the outcome.** Where a guard can fail open
  or closed, the test names which — the guards here that fail open (a drifted fence
  grammar, a vocabulary token with no clause, an absent digest that verifies) are the
  ones that reproduce the original defect in a new place.

### This plan is a re-run, and most of its first revision is now discharged

The implementation landed at `008d575c` **with its tests**. Measured: `t/task-state.t`
54 subtests, `t/closure-gate.t` 33, `t/cwf-record-code-review-disposition.t` 17,
`t/markdownparser.t` 26, `t/security-review-changeset.t` 103. The first revision of this
file planned TC-1–TC-40 against a task that had not started; the great majority of those
behaviours now have a green test, and re-listing them as work to do is the same defect
`c-design-plan.md` D0 was written to stop.

**So this revision plans three things and nothing else:**

- **§ A — existing tests that must INVERT.** The highest-risk category in the whole
  task. These are green today *because* they encode behaviour S1 and S3 deliberately
  change. An implementer who makes them pass again without noticing has reverted the fix.
- **§ B — existing tests that must be EXTENDED**, including the test-harness residue of
  the withdrawn doc-scoped artefact.
- **§ C — new tests for the six pending pieces** (S1–S6 in `d-implementation-plan.md`).

**Two corrections to the first revision's own text**, both made stale by FR2's reversal:

- TC-4 was written as "a breach where the doc review has recorded terminal lens sections
  (which is the normal case, and is why `ROUND_EVIDENCE_FREE` cannot fire)". **The doc
  review is withdrawn**; on a breach no lens runs. The premise inverted, and the
  conclusion it supported — that the `(Halted)` bar is load-bearing — survives for a
  different reason, now stated in § C as TC-52.
- TC-37 asserted "the task-doc discount and **the doc-scoped over-cap review** are
  unchanged". The second half describes a mechanism this task removed.

### Test Levels

- **Unit** (`prove -r t/`, the project's only automated level): `CWF::TaskState`'s
  digest, locator, transition table and closure gate; `CWF::MarkdownParser`'s shared
  heading and extent functions. The bulk of the suite.
- **Script/integration**: `cwf-record-code-review-disposition` invoked as a program
  against a fixture task tree; `cwf-markdown-reader` and both `context-inheritance`
  scripts as programs, which is the only level at which S4's convergence is observable
  end to end; `review-report-preserve` for the `Over cap` field.
- **System**: the loop reproduction, and — new this revision — the **re-breach**
  reproduction, which is what the `* → halted` correction exists for.
- **Acceptance**: the AC set in `b-requirements-plan.md`, minus the four D11 retires.

### Coverage Targets

No coverage instrumentation exists in this repo and none is added. Targets are
obligations against named behaviours, which is what the existing suite does:

- **Every guard named in `d-implementation-plan.md` has at least one test that fails
  without it.** Checkable by inspection, and the target that matters.
- **Every row of `%DISPOSITION_TRANSITION` is asserted**, allowed and refused —
  including the four new `* → halted` cells.
- **Every inverted test in § A fails against the pre-S1 build.** If one passes both
  before and after, it was not testing what its name says.
- **Regression**: `prove -r t/` green at every step boundary, not only at the end.

### Retired acceptance criteria — not tested, by decision

`c-design-plan.md` D11 retires **FR5, AC8, AC9 and AC16**. No test is written for a
discharge pointer, its confinement, its window comparison, or the pre-cutover
unavailability case, because none is built. Recorded so a later reader does not read the
absence as a coverage gap.

## Test Cases

### Functional Test Cases

#### § A — Existing tests that must invert

**These fail after S1, and that is correct.** Each is green today on a fixture that
writes a disposition section **with no `digest` line**, which
`_disposition_verify_digest` currently accepts (`TaskState.pm:1725`, `return 1 unless
defined $idx`). S1 makes an absent digest a refusal, so every such fixture becomes an
unverified record. The danger is not that they fail — it is that they are made to pass
by adding a digest to the fixture *without* asserting the new refusal, which would
delete the test's whole point.

- **TC-41** — `t/closure-gate.t` **TC-46d** ("with NO lens evidence, the disposition IS
  the round", `:727-788`). Its `$mk` helper appends
  `## Changeset Review — Code ($qualifier)` + `**State**:` and nothing else.
  - **Today**: `(Waived)` → `ROUND_COMPLETE` and the phase closes (`:784-787`);
    `(Deferred)` → `ROUND_PARTIAL`; `(Halted)` → `ROUND_EVIDENCE_FREE` and exit 4.
  - **After S1**: the `(Waived)` and `(Deferred)` fixtures carry no digest, so neither
    verifies, so **neither is a discharge** — the waiver must no longer reach
    `ROUND_COMPLETE` and must no longer close the phase.
  - **Required shape**: split it. Keep the digest-less fixtures and assert the **new**
    outcome (unverified → not discharged), and add sealed fixtures — written through
    `code_review_disposition_set`, not by hand — that assert the original outcomes. A
    hand-written fixture cannot produce a valid digest, which is the mechanism working.
  - **The `(Halted)` assertions at `:750-772` stay exactly as they are**, including the
    refusal-message assertions (`human needs to step in`, `hand-roll a commit`, and the
    two `unlike` cases that keep it off the capture log and off the marker). S2 widens
    when that refusal fires; it does not change its class or its words.

- **TC-42** — `t/closure-gate.t` **TC-46e** ("a record never overrides a round that DID
  produce evidence", `:790-808`). Both fixtures append a digest-less `(Waived)`.
  - The first assertion (a waiver does not suppress a lens `findings`) holds for a
    *stronger* reason after S1 and must be re-justified in the test's own comment, not
    left resting on the clause-ordering argument alone.
  - The second needs a **sealed** waiver to keep testing what it claims — that a round
    with four terminal lenses is judged on those and not on the record. With an
    unverified waiver it would pass even if the clause ordering were wrong.

- **TC-43** — `t/closure-gate.t` **TC-46c** (`waived` is a knob with a clause). Same
  digest-less fixture class. The knob must still fire on a **sealed** waiver; a test
  that only ever fires on an unverified one would not notice the clause being deleted.

- **TC-44** — every other `t/` fixture that hand-writes a `## Changeset Review — Code`
  section. **Enumerate them by grep before starting S1**, do not work from this list:
  the sweep is the test, and a fixture missed here becomes a silent pass. Known at least
  in `t/closure-gate.t`; check `t/task-state.t` and
  `t/cwf-record-code-review-disposition.t` too.

- **TC-45** — `t/markdownparser.t` **TC-3** ("conformance with the oracle", `:324`) and
  **TC-4/TC-4a** ("the two expected divergences, asserted not tolerated", `:355`). TC-3
  shells out to `cwf-markdown-reader` as an independent oracle; S4 makes the reader share
  the module's implementation, so the subprocess form checks nothing.
  - **Required**: replaced by a **frozen-fixture** oracle per D14 — expected heading sets
    over committed fixture documents, captured from the reader's current output **before**
    `parse_headings` is deleted. Add the frontmatter and non-breaking-space fixtures S4
    requires; the first is the behaviour that only the reader has today, the second is the
    `/a` case none of the three converging parsers has ever been checked on.
  - TC-4/TC-4a assert *divergences* between the two implementations. After convergence
    there is one implementation, so state which property each was protecting and where it
    is now asserted — do not delete them silently.

- **TC-46** — `t/markdownparser.t` **TC-44** (`section_bounds` returns a LIST, empty on
  no match) and **TC-46** (the composition is behaviour-preserving across both callers).
  Both must still hold after `section_bounds` is re-expressed on `heading_extent`; TC-46
  in particular is the existing behaviour-preservation gate and is the cheapest place to
  catch a level-derivation error.

- **TC-47** — `t/contextinheritance.t`, all five subtests calling
  `CWF::ContextInheritance::Core::extract_headers` (`:56`, `:66`, `:73`) and
  `::calculate_boundaries` (`:87`, `:99`). They call subs S4 deletes, and they are
  **path-based** where the shared pair is lines-based.
  - **Required**: rewritten, not extended, and **not** duplicated into a hyphenated
    sibling — the repo splits module tests unhyphenated (`markdownparser.t`,
    `contextinheritance.t`, `taskpath.t`) from script tests kebab
    (`cwf-markdown-reader.t`).
  - Add the fence fixture: all three copies of the pair are fence-**unaware** today, so
    this is the assertion that the convergence fixed a defect rather than only removing a
    duplication.

#### § B — Existing tests that must be extended

- **TC-48** — `t/security-review-changeset.t` still carries the withdrawn artefact as
  **harness infrastructure**: `:178` ("an over-cap run also writes a doc-scoped .out in
  the same leaf"), `:213` (the doc-scoped confirmation line), `:229` (a reader for it),
  `:2087`. `TC-223-5` at `:2188-2223` already asserts the withdrawal correctly and
  `:2222` asserts no artefact on disk — so the *assertions* are swept and the
  *scaffolding* is not. D13's sweep-by-class covers test files too; a helper function
  reading an artefact nothing writes is how the next reader concludes it still exists.
- **TC-49** — same file: the legend's record-type count. S5 fixes
  `security-review-changeset:1282` ("ONE block, three record types") against a
  six-entry legend at `:1326-1332`. Assert the count matches the enumeration, so the
  next record type added cannot drift it again.
- **TC-50** — `t/cwf-record-code-review-disposition.t` `:290` ("exit 3 — a recorded
  route is not re-writable by flag") and `:299`'s note that re-halting a `(Halted)` phase
  is allowed. S3 widens `* → halted`, so the exit-3 set shrinks: `(Waived)` → `--halt`
  and `(Reviewed)` → `--halt` move from refused to allowed. **Assert the new boundary
  from both sides** — the file's own `:432` subtest already establishes that idiom.
- **TC-51** — `t/cwf-record-code-review-disposition.t` `:352` ("`--clear` is the review
  route, and a waiver survives it"). `--clear` no longer deletes; it rewrites to
  `(Reviewed)`. The waiver-survives half is unchanged and must stay asserted.

#### § C — New tests for the pending work

**S1 — the binding.** FR12's four properties are the test list, one assertion each:

- **TC-52** (property 1): an edit **inside** a sealed record is detected.
- **TC-53** (property 2): an edit **elsewhere** in the document is not. The concrete
  case, which is also property 4: append a status change, a review round and an
  `## Actual Results` section beneath a sealed `(Waived)` and assert it **still
  verifies**. Under whole-document scope this could never pass, which is why that scope
  was rejected.
- **TC-54** (property 3): a sealed `(Waived)` section copied verbatim into a **sibling
  phase's** wf file does not verify. Then the sharper case the identity exists for: copied
  into **another task's** file at the same phase letter, and into the **same task's
  subtask** file — the last is why the identity takes the full dotted number rather than
  `_wf_file_task_num`'s parent-collapsing one.
- **TC-55** (the fail-closed change): a disposition section with **no** `digest` line
  reads unverified and not discharged, at each of the three reliance points, with the
  distinct outcome each one owes — a refusal class at `closure_refusal`, no discharge at
  `_judge_round`, and `why => '<unverified>'` surfaced (never skipped) at `..._get`.
- **TC-56** (one producer): the identity string is produced by `_disposition_identity`
  and the seal and all three verifies consume that one value. Assert it by behaviour, not
  by inspection: seal a record, then verify at each reliance point, and assert all four
  agree. A formatting divergence between sites makes every honest record refuse with no
  diagnosis, and this is the only test that would catch it.
- **TC-57** (the migration): a record sealed under the **pre-S1** recipe fails
  verification, and the route out works — `--halt` over it succeeds (halt skips digest
  verification, `:1503-1504`), re-seals, and a route may then be taken. Run this against
  a real pre-S1 fixture, not a synthesised one; this task's own `f-implementation-exec.md`
  is the worked case.
- **TC-58** (the two new reason refusals): a reason beginning `window ` or `digest ` is
  refused at the **disposition** sink, and **still accepted** at
  `off_record_evidence_set` — the second half is the regression that proves they were
  composed at the call site and not added to the shared guard.

**S2 — the halt refuses closure unconditionally.**

- **TC-59** (**the regression test for this entire round**): a wf file carrying terminal
  lens sections from an earlier round **and** a `(Halted)` section **refuses closure**.
  - **Given**: a phase that reviewed early (`$members > 0`, so the round is
    `ROUND_PARTIAL`), then committed more work, re-ran and breached.
  - **Then**: closure is refused with `REFUSAL_CODE_REVIEW_HALTED`.
  - **It must fail against the current build**, where the halt clause sits inside the
    `ROUND_EVIDENCE_FREE` arm and `halted` is absent from `%REFUSE_VOCABULARY`, so the
    phase closes. Assert the old behaviour is gone, not merely that the new one exists.
- **TC-60** (placement, the diagnosis that would be lost): an **unclosed fence** plus a
  `(Halted)` section still reports `REFUSAL_UNDECIDABLE_FENCE`, not
  `REFUSAL_CODE_REVIEW_HALTED`. This is what pins the clause *after* the
  `ROUND_UNDECIDABLE` floor rather than above it.
- **TC-61**: `ROUND_EVIDENCE_FREE` + `(Halted)` still refuses with the same class and the
  same message (this is `t/closure-gate.t` TC-46d's surviving half, asserted from the new
  placement).
- **TC-62**: `halted` is still **not** in `%REFUSE_VOCABULARY` — configuring it warns as
  an unrecognised token — and D10's `deferred`/`waived` knobs behave exactly as today.

**S3 — `(Reviewed)`, and the transition table's third door.**

- **TC-63**: `--clear` on `(Halted)` and on `(Deferred)` leaves a `(Reviewed)` section,
  not an absent one; on `(Waived)` it still removes nothing and returns 0.
- **TC-64** (**the one that fails dangerously if missed**): a `(Reviewed)` file
  **closes**. If the qualifier is outside `$DISPOSITION_HEAD_RE` the next write does not
  find it, appends a second section, `_disposition_locate` reports `<duplicated>` → halted,
  and a phase whose code genuinely was reviewed can never close. Assert the close, not
  just the write.
- **TC-65** (the three negatives, each asserted rather than inferred): `(Reviewed)` is not
  matched by `_has_unreviewed_code_marker`, not matched by `_has_waived_code_review`, and
  not in `%REVIEW_TERMINAL`.
- **TC-66** (**the re-breach reproduction** — the loop's third door): a phase records
  `(Reviewed)`, commits more work, re-runs and breaches again.
  - **Then**: `--halt` **succeeds**, the bar is written, and closure is refused.
  - **It must fail against a build with `reviewed => {}`**, where `--halt` exits 3, no bar
    lands, and S2's refusal never fires — closure over unreviewed code.
  - **Same test for `(Waived)`**, which has this hole in the code as it ships today.
- **TC-67**: a halt that supersedes a route records `superseded <kind>` in its fenced
  block, `code_review_disposition_get` surfaces it, and the retrospective's status walk
  still counts the superseded waiver. Without this, `* → halted` buys safety by spending
  FR6's waiver-rate honesty.
- **TC-68**: `--reason` is optional for `--clear`, and when supplied is validated by the
  same path (including S1's two new refusals).

**S4 — one section-extent function.**

- **TC-69** (the interface): `heading_extent` terminates at the next heading of **same or
  higher** level. The two cases the old rule got wrong, asserted directly: a `#` **does**
  close a `##` section, and a `###` **does not**.
- **TC-70** (the contract change): a matched start line that is **not** an ATX heading is
  **refused**, not defaulted. Legal today with defined behaviour, so this is a stated
  contract change and gets a test that names it as one.
- **TC-71** (the grep that must precede TC-70): every live `section_bounds` /
  `has_section` / `find_field_line*` call site passes an ATX-anchored regex. Assert by
  enumeration in the test, so a future caller passing a non-ATX regex fails here rather
  than at a refusal in production.
- **TC-72** (**the bypass S4 would otherwise create**): insert `# x` between a disposition
  heading and its fenced block. The narrowing rule puts the `digest` line outside the
  located extent; the record must read **unverified and not discharged**. Depends on S1;
  **if this test passes before S1 lands, the ordering constraint was violated** and a
  tampering refusal has become a pass.
- **TC-73** (`$fence` stays required): `section_bounds` cannot be called without a fence
  map. This is what keeps `CWF::Common::md_section`'s recorded by-construction guarantee
  true (`.cwf/docs/reference/cwf-markdown-reader.md:379-387`) rather than needing a
  replacement argument.
- **TC-74** (the frontmatter boundary): a `#` inside a leading `---` block is not a
  heading **to the reader** and **is** one to `section_bounds`. Both halves asserted —
  the reader keeps its boundary via `from`, and the module does not acquire one, because
  importing it would reach five existing consumers including the review-anchor read.
- **TC-75** (`/a`): a heading padded with U+00A0 is not a heading. The fail-open class S6
  closes on `$WINDOW_RE`, at the pattern every reader in the tree now shares.
- **TC-76** (the reader as a program): `cwf-markdown-reader sections` and `section` give
  byte-identical output before and after convergence, over the frozen fixture set. The
  three call sites at `:351`/`:374`/`:479` change from a list to an arrayref return, which
  is exactly the class of change that passes a unit test and breaks a program.
- **TC-77** (the structural map, and the reason it is byte-compared): both
  `context-inheritance` scripts produce a **byte-identical** structural map before and
  after. Not "the heading sets agree" — this path copies heading lines verbatim into the
  map handed to a model, which `t/phase-set-consumers.t:351-359` records as a
  security-relevant surface, and the conversion is index-base **plus** last-section-end
  **plus** read-into-lines.
- **TC-78**: `cwf-markdown-reader` resolves its library through
  `use FindBin; use lib "$FindBin::Bin/../../lib";` and works when invoked from an
  unrelated cwd. It is the one helper reviewer subagents may exec on untrusted content, so
  a cwd- or `PERL5LIB`-derived path would make *which* module loads depend on where it ran.

**S5 — the residue sweep.**

- **TC-79** (the headline defect, and the only test that catches it): `review-report-preserve`
  stamps `Over cap: yes` on an over-cap run and `no` on an under-cap one. **Asserted on
  generated output**, per `docs/conventions/design-alignment.md` § 3 step 5 — a
  source-level grep cannot see a value computed at runtime, which is the Task 59/90
  regression class this defect is a fresh instance of.
- **TC-80** (the fail-open that the obvious fix reinstates): the match is anchored,
  whole-line, and confined to the `# changeset-context:` block. Negative cases: an `.out`
  whose **diff body** contains a literal `# breach window …` line still stamps the value
  the context block gives; the **legend** line `#   breach window <sha> …`
  (`security-review-changeset:1332`) does not match; a missing or unreadable `.out` gives
  `unknown`, not `no`; a duplicated or malformed record gives `yes`, the safe default.
- **TC-81**: the `$opt{family} eq 'changeset'` guard is kept — the plan family has no
  changeset `.out` at all, and the first draft of S5 dropped it.
- **TC-82**: `retrospective-extras.md` is registered in `script-hashes.json` with an
  owner-only recorded mode, verified through `cwf-manage validate`.
- **TC-83**: no `docs.out` reference remains under `.cwf/`, `.claude/` or `t/`; and
  `doc_pathspec` still discounts task-doc markdown from the production count (the
  arithmetic is untouched — only its dead `include` key goes).

**S6 — the four grouped fixes.**

- **TC-84**: `$WINDOW_RE` refuses a window whose counts are non-ASCII digits (Devanagari,
  fullwidth). Fails open without `/a`, which is the whole point of the one-flag fix.
- **TC-85**: `_disposition_render` renders the phase letter, and a `--halt` recorded with
  **no** window still carries it — that is the case where the record otherwise has nothing
  to say. And it is **not** an identity source: TC-54 still passes.
- **TC-86**: `status-aggregator-v2.1 --format=json` carries `code_review`; `undef` encodes
  as JSON `null`, matching the `percent`/`progress` rule the block's own comment states. A
  machine consumer that cannot see a waiver defeats FR6's visibility.
- **TC-87**: the comment block moved to `:2602` documents the sub beneath it. Not
  automatable; a read-and-confirm item on the S7 checklist, listed here so it is not
  mistaken for an automated assertion.

### Non-Functional Test Cases

- **Security (NFR4)**: TC-52–TC-58, TC-70, TC-72, TC-75, TC-78, TC-80, TC-84 are the
  security suite — every one is a refusal, and each targets a path by which model-authored
  text reaches a fence-aware scan, a hashed buffer, a module load or a filesystem write.
  Additionally, and this is the property the whole task exists for: **no change permits an
  unreviewed phase to read complete** (TC-41, TC-55, TC-59, TC-64, TC-66, TC-72).
  - **Stated limit**: the binding is tamper-**evidence**, not authentication. The recipe
    is documented, so an adversary who can edit the record can reseal it. No test asserts
    otherwise, and none should — property 1 means *detected against a record nobody
    resealed*.
- **Reliability (NFR5)**: a partially-completed disposition is not a disposition — every
  refusal asserts **the file is unchanged**, not merely that a non-zero code came back. A
  refusal that half-writes is worse than one that does not fire.
- **Usability (NFR2/AC16 as amended)**: both the review and the waive route cost one
  helper call; waiving additionally requires an authored reason. Asserted as a step count
  in the skill-text review, not as an automated test — it is a property of the documented
  procedure, and saying so is more honest than a test that cannot see it.
- **Performance (NFR1)**: no changeset-wide scan is added; one sha256 over a buffer
  `closure_refusal` already holds resident. The extent function is called per located
  section rather than per line.

## Test Environment

### Setup Requirements

- Perl core modules only; no CPAN. `prove -r t/` bare — `PERL5OPT=-CDSLA` comes from the
  settings env and is **never** assigned inline.
- Fixture task trees are built in `$TMPDIR`, not `/tmp`. Standing constraint:
  `cwf-manage validate` resolves through `find_git_root()` and **cannot be pointed at a
  temp directory**, so any end-to-end validate assertion writes to the real repo config
  and restores after.
- **Sealed fixtures are written through `code_review_disposition_set`, never by hand.** A
  hand-written fixture cannot carry a valid digest — that is the mechanism working, and it
  is why § A's tests split rather than getting a digest pasted in.
- **A pre-S1 sealed fixture is required for TC-57**, captured before the recipe changes.
- **A frozen heading-fixture set is required for TC-45/TC-76**, captured from
  `cwf-markdown-reader` **before** `parse_headings` is deleted. Capture-before-delete is
  an ordering constraint, not a preference: fixtures generated afterwards are produced by
  the code they are meant to check.
- Fixtures needed for the new cases: **frontmatter**, **U+00A0-padded heading**, a
  document with a `#` between a disposition heading and its fenced block, and a **CRLF**
  document.
- Git fixtures use the intent-to-add window the changeset helper already establishes, so
  untracked task markdown is visible to the diff.
- No database, no network, no mock services.

### Automation

- The existing `t/` suite is the whole automation surface; there is no separate CI. The
  gate is `prove -r t/` green plus `cwf-manage validate` OK, both run at each step
  boundary rather than once at the end.
- **Modified**: `t/closure-gate.t` (§ A, S2, S3), `t/task-state.t` (S1, S3, S6),
  `t/markdownparser.t` (§ A, S4), `t/cwf-markdown-reader.t` (S4),
  `t/contextinheritance.t` (**rewritten**, S4),
  `t/cwf-record-code-review-disposition.t` (§ B, S3),
  `t/security-review-changeset.t` (§ B, S5).
- **No new test file.** The first revision named `t/record-code-review-disposition.t` as
  new; it shipped as `t/cwf-record-code-review-disposition.t`. Nothing in this revision
  needs a file that does not exist.

## Validation Criteria

- [ ] `prove -r t/` green — and green at every step boundary, not only at the end.
- [ ] `cwf-manage validate` OK, with no permission drift left unclamped.
- [ ] Every guard in `d-implementation-plan.md` has a test that failed before it.
- [ ] **TC-59 fails against the current build.** If it passes before S2, it is not
      testing the fail-open — and that fail-open is this task's own bug, re-entered
      through this task's own fix.
- [ ] **TC-66 fails against a build with `reviewed => {}` / `waived => {}`.** If it
      passes, the halt is still unreachable after a discharge and the loop has a third
      door.
- [ ] **TC-72 fails before S1 lands.** If it passes, the ordering constraint was
      violated and D14's narrowing has converted a tampering refusal into a pass.
- [ ] Every § A test was **observed failing** after its step and then re-established
      against a *sealed* fixture — not made green by pasting a digest into the old one.
- [ ] Every row of `%DISPOSITION_TRANSITION` asserted, allowed and refused.
- [ ] Every AC in `b-requirements-plan.md` is either mapped to a TC above, mapped to an
      already-green test, or listed under the D11 retirement — none silently unaddressed.
- [ ] No test disabled to make the suite pass.

## Decomposition Check
Assessed at `a-task-plan.md`; owner decided against decomposition (2026-09-09).
Re-checked against this revision and unchanged.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Of 47 planned test cases: **30 asserted, 16 partial, 1 refuted** (TC-73). Suite green at 113
files / 2239 tests. Full mapping to `file:line` evidence is in `g-testing-exec.md`.

## Lessons Learned
This file is **stale** against the contract that shipped, and it is the one where staleness
cost something. TC-33's unconditional breach record and TC-22's "same-kind refused" specify
behaviour the implementation has outrun, which is part of why `g-` reports 16 partials.

Three further cases are plan errors rather than coverage gaps, found only by trying to
execute them: TC-65 names two subs (`_has_unreviewed_code_marker`, `_has_waived_code_review`)
that exist nowhere; TC-85 requires `_disposition_render` to render a phase letter, but it
refuses a `phase` argument by contract; TC-80 specifies `yes` for a malformed record where the
helper returns `unknown (malformed)`.

TC-73 is not unwritten — it is **refuted**. `section_bounds($lines, $re, undef)` returns
normally and scans fence-blind. The test was withdrawn rather than weakened into asserting the
fail-open, and the behaviour was filed as a bugfix.

The plan's TC numbering appears nowhere as labels in `t/`, so verifying coverage required an
evidence sweep citing `file:line` rather than a grep. Numbering a plan's cases without a
corresponding label in the test is numbering that cannot be checked cheaply.
