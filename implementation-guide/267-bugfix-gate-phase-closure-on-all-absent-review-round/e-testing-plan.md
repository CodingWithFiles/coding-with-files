# Gate phase closure on an all-absent review round - Testing Plan
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.2
- **Review Anchor**: 350b8476edb2c47b0a2ff1e4742c91a31e1fa9d4

## Goal
Define the test strategy and the case list for the evidence-free-round closure gate, against
[Acceptance Criteria](b-requirements-plan.md#acceptance-criteria) AC1–AC7 and the
[Validation](c-design-plan.md#validation) list.

**Prohibitions restated in full** (a cited prohibition reads as permission):

- Do **not** weaken or delete an existing case to make a new one pass. If an existing
  expectation must change, the fixture must itself be an evidence-free round (`b-` AC5.3);
  anything else means the gate is wrong, not the test.
- Do **not** mark a case passed from a green suite count. `b-` AC6's case must be observed
  **failing** first, and the output recorded.
- Do **not** assert a `%PHASE_BEARS_REVIEW`-style constant against itself. That constant is
  not built (`d-` Goal); the recorded-launch test is asserted against behaviour.

## Test Strategy

### Test Levels
- **Unit** — `CWF::TaskState` and `CWF::WorkflowFiles` called directly against fixture wf
  files written into a `File::Temp` directory. This is where the round taxonomy, the marker
  contract and the digest binding are proven; it needs no reviewer, no agent and no session.
- **Integration** — the three command helpers run as scripts against a synthetic repo.
  `t/checkpoint-anchor.t` already has this harness (it runs `cwf-checkpoint-commit`
  end-to-end); `t/cwf-set-status.t` has its own `run_script`. Reuse both rather than building
  a third.
- **System** — this task's **own** `f` and `g` phases run the changed gate. That is the only
  live proof available, and it is genuine: a regression blocks this task's own closure.
- **Acceptance** — the AC-to-case map below.

**No live-reviewer test.** Hook registrations load at session start, so an all-absent round
cannot be induced in the authoring session (`b-` Constraints, and the Task 239/243
precedent). Every case here runs from fixtures. Nothing in the plan depends on capture
actually failing.

### Test Coverage Targets
- **Every `ROUND_*` constant and every `REFUSAL_*` class reachable by a fixture** — the
  design's own Validation bullet. Nine values, none inferred.
- **Both terminality notions separated by at least one case each** — membership without
  corroboration, and corroboration itself. This is the pair that a single test cannot cover
  and that the design's largest correction turned on.
- **Both fail directions asserted**: roster unusable fails *wide*, marker unusable fails
  *closed*. A case for each, because a future change that copies one rule to the other field
  is the named hazard.
- **Regression**: `prove -r t/` green overall. Every existing case in
  `t/checkpoint-anchor.t` and `t/cwf-set-status.t` passes **unchanged** except where its
  fixture is itself an evidence-free round.

## Test Cases

### Group A — the failing-first regression case (`b-` AC6)

- **TC-1**: the defect, demonstrated before the fix.
  - **Given**: a synthetic repo with a task whose `f-implementation-exec.md` records a
    `**Reviewers launched**` roster of five lenses and five `**State**: capture-absent`
    sections, status not yet terminal.
  - **When**: `cwf-checkpoint-commit <task> f "<why>"` is run against **current `HEAD`**
    (before Step 2 of `d-`).
  - **Then**: it exits 0, the file reads `**Status**: Finished`, and the phase is committed —
    i.e. the case **fails**. The observed output is pasted into `f-implementation-exec.md`.
  - **And after the fix**: it exits 4, the file is byte-identical to before the run, and
    nothing is committed.

### Group B — the round taxonomy (`t/checkpoint-anchor.t`, unit)

Each asserts `review_round_state` **and** that `review_complete` still returns what it
returns today.

- **TC-2** `ROUND_COMPLETE`: all lenses terminal, corroborated, no deferred section.
- **TC-3** `ROUND_EVIDENCE_FREE`: roster present, every lens `capture-absent`.
- **TC-4** `ROUND_EVIDENCE_FREE`, **mixed shape**: four `capture-absent` plus one `error`.
  The case a `eq 'capture-absent'` token test would have missed.
- **TC-5** `ROUND_EVIDENCE_FREE`, **plan family qualified string**: states recorded as
  `capture-absent: no report captured (…)`, the form `plan-review.md` prescribes. The second
  case a token test would have missed, and the reason the test is membership-based.
- **TC-6** `ROUND_EVIDENCE_FREE`, **roster present, zero sections**: nothing recorded at all.
- **TC-7** `ROUND_PARTIAL`, **the stated boundary**: one terminal lens among four
  `capture-absent`. Asserts it does **not** gate. This is the case an implementer might
  "fix"; the test is what stops them.
- **TC-8** `ROUND_PARTIAL`, **all terminal but deferred**: a `## Changeset Review — Code
  (Deferred)` section present. Asserts `partial`, not `complete`, and not `evidence-free` —
  the orthogonality decision.
- **TC-9** `ROUND_PARTIAL`, **all terminal, dangling `Report:`**: membership satisfied,
  corroboration not. Asserts `review_complete` is still false here — the regression guard for
  the design's largest correction.
- **TC-10** `ROUND_NONE`: an `a`/`j` file with no review content.
- **TC-11** `ROUND_NONE`, **stray review-shaped prose**: a `j-retrospective.md` containing a
  bare `## Security Review` heading with **no** `**State**:` line. Asserts `ROUND_NONE`, not
  `ROUND_EVIDENCE_FREE` — the false-refusal path, and the reason launch evidence requires a
  state line rather than a shape.
- **TC-12** `ROUND_UNDECIDABLE`, unclosed fence.
- **TC-13** `ROUND_UNDECIDABLE`, unusable roster (empty / unknown name / sited outside
  `## Task Reference`), each asserting the `carp` diagnostic names a **class** and never the
  offending text.
- **TC-14** `ROUND_UNDECIDABLE`, empty or unreadable file. Three sub-cases — empty, absent,
  mode-0 — asserting all three gate rather than pass.
- **TC-15** the existing empty-lens-set guard (`TC-A6`'s successor): with a `local`ised empty
  `%PHASE_LENS_OVERRIDE` entry **and** terminal sections recorded, the round is
  `ROUND_UNDECIDABLE`, never `ROUND_COMPLETE`. Ordered before the launch test, so it fires
  whatever the fixture's phase.

### Group C — the marker (`t/closure-gate.t`, unit)

- **TC-16** write and read round-trip: `off_record_evidence_set` then
  `off_record_evidence_get` returns the value with `$why` undefined.
- **TC-17** single-key replacement: setting twice leaves **one** `- **Off-record evidence**:`
  line, per the `_task_reference_set` contract.
- **TC-18** **the forged-anchor guard**: a reason containing `\n- **Review Anchor**: <40 hex>`
  makes `off_record_evidence_set` **croak**, and the file is byte-identical afterwards. Then
  assert directly that no `- **Review Anchor**:` line was written. This is the highest-value
  case in the plan: the injected line is not the marker line, so no read-side check can
  catch it.
- **TC-19** the rest of the write guard, each croaking: any C0 control character,
  `\x{2028}`, `\x{2029}`, a reason matching `/\A- \*\*/`, a whitespace-only reason, and one
  over 200 characters. Assert **croak**, never a silently repaired value.
- **TC-20** read-side classes: `<empty>`, `<outside Task Reference>`, `<malformed>` (a
  digest that is not 12 lowercase hex, and a digest with no reason after it). `$why` names a
  class; the offending text appears nowhere in it.
- **TC-21** **fence-awareness**: a fenced example of the marker line inside the file is
  documentation, not data — the sibling case `TC-C11` already makes for the roster.
- **TC-22** list-context contract: the absent case binds both `$value` and `$why` to `undef`
  under `my ($v, $w) = …`.

### Group D — the digest binding (`t/closure-gate.t`, unit)

- **TC-23** a marker recorded on a round, read back on the **unchanged** file, matches.
- **TC-24** **the standing-exemption case**: record a marker; then edit any other line of the
  wf file; assert the marker now classifies `REFUSAL_MARKER_UNUSABLE` and the gate fires.
  This is the case the states digest could not have caught, and the reason the digest binds
  the file.
- **TC-25** the digest does not hash itself: the `- **Off-record evidence**:` line is excluded,
  so recording a marker does not immediately invalidate it (TC-23 is the assertion; this case
  states the property being relied on and fails loudly if the exclusion is dropped).
- **TC-26** a marker recorded on phase `f` does not validate on phase `g`'s file.

### Group E — the refusal classes and the two enforcement points (integration)

- **TC-27** `cwf-checkpoint-commit` refuses with each of the **five** `REFUSAL_*` classes
  (**amended during `f-`**: this read "four" after D9 added `configured-state` — a stale
  count on the one checklist whose whole purpose is exhaustiveness, and on the very class
  where the `use constant` trap below would land),
  exit **4**, one distinct message each. Assert the message text is non-empty for every class
  — the `use constant` hash-key gotcha fails exactly here, producing an empty `warn` with a
  correct exit code.
- **TC-28** **pre-write proof**: after each refusal the wf file is byte-identical to before
  the run, `git status` shows no new commit, and the index is unchanged.
- **TC-29** a matching marker lets `cwf-checkpoint-commit` proceed: exit 0, status Finished,
  committed.
- **TC-30** **the anchor does not advance on a marked round**: after TC-29, the successor
  phase's `- **Review Anchor**:` is the *inherited* value, not the new checkpoint sha. The
  single most important non-regression assertion in the plan.
- **TC-31** **no reason is echoed**: for every refusal message, every acceptance message, and
  both marker-helper outcome messages, assert the reason string does **not** appear in
  stdout or stderr. Use a distinctive sentinel reason so the assertion cannot pass vacuously.
- **TC-32** a thrown `closure_refusal` refuses: induce the croak (an invalid phase letter
  reaching it) and assert exit 4 with a message, not an uncaught die with a library-worded
  message and a different code.
- **TC-33** `cwf-set-status` gates a **terminal** transition on an evidence-free round: exit
  4, file unchanged.
- **TC-34** `cwf-set-status` passes through, unchanged from today, on each of the three
  non-gating conditions: a non-terminal new status; a file whose basename yields no phase
  letter; and a file that is `f-something.md` but sits **outside** a task directory. The
  third is the containment case — without it, any such file with a `**Status**:` line would
  be judged and could be refused.
- **TC-35** `cwf-set-status` adds no subprocess: assert it still imports no `CWF::Common` and
  spawns no `git`. A grep-shaped assertion is acceptable here and is stated as such.

### Group F — the marker helper (integration)

- **TC-36** refuses on a non-evidence-free round and **names the state**, once per
  `ROUND_COMPLETE`, `ROUND_PARTIAL` and `ROUND_NONE`. This is the only consumer of the latter
  two tokens, so it is also their reachability case.
- **TC-37** records on an evidence-free round; a second run prints `already recorded`, and
  both outcomes are distinguishable in the output.
- **TC-38** usage errors: missing `--file`, missing `--reason`, a non-existent file.

### Group H — the strictness knob (D9), `t/closure-gate.t`

**Added after `e-` first closed, following an owner-directed scope addition and a five-lens
re-review of `c-`. This group was not itself re-reviewed; the cases are the ones `c-` D9's
Validation list names.**

- **TC-40** default: with the key absent, empty, or malformed, behaviour is identical to
  today — **and the floor still refuses in each case**. Includes the malformed sub-cases:
  non-array, non-string entry, unknown token, and `"no findings"` (rejected as a value).
- **TC-41** **the unparseable config file.** Not a malformed *value* — a `cwf-project.json`
  that does not parse, which `load_config` swallows and reports as `undef`. Assert the floor
  still refuses, and assert the `carp` that D9 requires when a config file exists on a search
  path but yielded nothing. This is the case whose absence made "degrades loudly" an
  overclaim.
- **TC-42** a configured state refuses — one case per separator the corpus actually uses:
  bare, `—`, `.`, `,`, `(`, `→`.
- **TC-43** **the missed-refusal case**: a mixed round, one lens bare-terminal and one
  `findings — …`, with `["findings"]` configured. Must refuse. A colon split would have
  closed it.
- **TC-44** `findings` does **not** match `no findings`; config entries differing in case and
  surrounding whitespace resolve identically.
- **TC-45** `capture-absent` is **accepted** as a value and refuses a four-`no findings`-plus-
  one-`capture-absent` round — the round that closes by default and that the first draft's
  vocabulary could not express.
- **TC-46** `deferred` refuses against an over-cap **heading** fixture (`## Changeset Review —
  Code (Deferred)`) **and** against a `**State**: deferred` fixture, and the two are
  distinguished. The heading case is the one an operator means.
- **TC-47** **the domain is the denominator, not the roster**: the knob refuses with the
  `- **Reviewers launched**:` line **absent**. If this passes only with a roster present, the
  gate has a one-line off switch.
- **TC-48** `configured-state` is reachable; its diagnostic names the lens, the token and the
  key; it does **not** contain the lens's recorded qualifier text (use a distinctive sentinel
  qualifier so the assertion cannot pass vacuously); and it does **not** mention
  `cwf-mark-off-record-evidence`.
- **TC-49** **a marker does not clear a `configured-state` refusal.** Record a valid marker,
  configure `["findings"]`, and assert the refusal stands. This is the assertion that keeps
  the owner's configured strictness out of reach of the D7 self-certification path.
- **TC-50** `%REVIEW_TERMINAL` is unchanged: a `no findings — <reason>` state is **not**
  terminal for anchor purposes, before and after the knob exists. The regression guard for
  the single extraction leaking into the terminality test.
- **TC-51** `_refuse_on_state` is read once per closure, not once per lens (assert the
  cached derived value, per `_ensure_status_map`'s precedent).

**Added during `f-`, from the changeset review** (three reviewers, converging):

- **TC-40b** **one bad entry costs that entry, not the policy.** `["findings",
  "not-a-state"]` must still refuse on `findings`, and the diagnostic must name the
  entry's **index** and never its value. The first implementation degraded the *whole
  list* to `[]` on the first bad token — fail-open on a security gate's configuration, in
  the most likely operator error there is. Every TC-40 sub-case is a one-entry list, so
  the partial-list loss was unobservable there.
- **TC-52** `closure_refusal`'s two contexts agree on the class, and the list form carries
  the detail a message needs. The module has two context-sensitive returns and `e-` as
  first written tested one (TC-22).

**Traceability addendum**: TC-40…TC-52 cover `c-` D9. `b-` has no D9 requirement — the knob
is an owner-directed addition made after `b-` closed, and `c-` D9 states the requirement in
full rather than citing one. TC-42/TC-43 also record the **opt-in departure** from `b-` FR5
AC5.1: a configured refusal of a round with a terminal lens is intended, and the `[]` default
preserves AC5.1 verbatim.

### Group G — `CWF::WorkflowFiles`
- **TC-39** `phase_letter_of`: each of `a`–`j` with and without `.md`; `undef` for a
  non-phase-shaped name, for `k-foo.md`, and for a name with a path separator.

### Non-Functional Test Cases
- **Security** — TC-18 and TC-19 are the security cases (line injection into
  `## Task Reference`). TC-31 is the prompt-injection-surface case (threat category (c)).
  TC-20's class-not-text assertion is the third. Threat categories (a) and (b) were
  recorded not-applicable in `b-` NFR4 and have no case, deliberately — re-checked during
  `g-`: nothing here constructs a shell command or parses git porcelain.

  **Category (d) was NOT "never applicable" — it was superseded**, and saying otherwise
  reports a question as closed that was in fact reopened. `b-` NFR4 was written before D9,
  and D9 introduced exactly what that clause disclaimed: an ambient-process-input
  dependency (cwd → `load_config`'s search path) on a security gate's configuration.
  **TC-53** characterises it, in both directions, rather than leaving the surface unstated.
  It is accepted unguarded, with the residual named in `c-` D9: a wrong-source read can
  only lose configured strictness or add a refusal, never close a round the floor would
  refuse.
- **Reliability** — TC-14 (unreadable input gates), TC-28 (no partial state on refusal),
  TC-32 (a thrown error refuses rather than escaping), and idempotency: re-running
  `cwf-checkpoint-commit` on an already-closed marked phase does not double-record the marker
  or corrupt it.
- **Usability** — TC-27 asserts every class produces a non-empty, distinct message. The
  refusal message names the log to read and the command to run; assert both substrings are
  present, since a gate the owner cannot act on is a gate that gets worked around.
- **Performance** — no timing assertion. `b-` NFR1 was deliberately restated as a structural
  bound rather than a millisecond target, so the case is TC-35's "no subprocess", not a clock.

### No-false-refusal matrix (`c-` Validation)

Every one of these closes **without** refusal. Listed as a matrix because it is the failure
mode with the highest operational cost, and because three separate reviewer findings pointed
at different cells of it:

| shape | expectation |
|---|---|
| plan phase, reports present on disk | closes |
| plan phase, reports swept (dangling `Report:`) | closes (`partial`) |
| exec phase, all terminal | closes |
| zero-launched — on-main, `no findings: on main` × 5 | closes |
| zero-launched — over-cap with no docs | closes |
| `a`/`e`/`h`/`i`/`j`, no review content | closes |
| `j` with stray review-shaped prose | closes (TC-11) |
| any phase, `$repo_root` unresolvable | closes — **the floor** never consults it |

**Correction to the last row, made during `f-`.** It read "the refusal path never consults
it", which two reviewers refuted against this task's own diff: `_refuse_on_states` reaches
`load_config`, which resolves a git root from the process's **cwd**. Root-independence is
a property of the **floor** — which is what `closure_refusal`'s two-argument signature
rests on — and not of the whole function. The row's expectation still holds (an
unresolvable root yields `[]`, which closes), but its stated reason was false, and a
stated reason is what a later reader reuses. The residual now recorded in `c-` D9 and in
`closure_refusal`'s POD: a root resolving to a *different* repository reads that
repository's setting with no diagnostic at all, because a parseable config was found.

**The over-cap-with-no-docs row is the one `c-` D1 flagged as an assumption rather than a
proven fact.** It is this plan's job to settle it: if that path records a non-terminal state
for a lens it did not launch, the gate would fire on a legitimate round, and the assumption
is wrong. Resolve it by reading the over-cap branch of both exec SKILLs and building the
fixture that branch actually produces — not the one this plan imagines.

## Test Environment

### Setup Requirements
- Perl core only. `Test::More`, `File::Temp`, `File::Path`, `FindBin`, `Digest::SHA`.
- No database, no network, no reviewer subagent, no live session.
- Synthetic repos under `File::Temp` with `CLEANUP`. **Never point a test at the real repo**:
  `cwf-manage validate` resolves the git root internally and cannot be redirected, and a test
  writing into the real scratch directory is the Task 239 contamination class — settled there
  by making isolation the default rather than an argument a caller can forget.

### Automation
- `prove -r t/`, bare. `PERL5OPT=-CDSLA` is already in the session environment and must not
  be set inline.
- New file `t/closure-gate.t`; extensions to `t/checkpoint-anchor.t` and
  `t/cwf-set-status.t`, following each file's existing `subtest 'TC-…' => sub` convention.

## Validation Criteria
- [ ] TC-1 observed **failing** against pre-fix `HEAD`, output recorded in
      `f-implementation-exec.md`, and passing after
- [ ] All of TC-2…TC-53 pass

      **Amended during `f-`**, on a finding two reviewers reached independently: this bar
      read `TC-2…TC-39` after Group H (TC-40…TC-51) was added, so a green run of the old
      range satisfied the criteria with the whole knob group unrun — and Group H is the
      group this file itself flags as not re-reviewed. TC-52 is new in `f-` (see below).
- [ ] Every `ROUND_*` and `REFUSAL_*` value reached by at least one case
- [ ] Every row of the no-false-refusal matrix closes without refusal, the over-cap row
      settled from source rather than assumed
- [ ] `prove -r t/` green overall; any pre-existing failure attributed by evidence, not by
      rewording the bar
- [ ] No existing case weakened, disabled or deleted; any changed expectation is on a fixture
      that is itself an evidence-free round, and each such change is listed with its reason
- [ ] `cwf-manage validate` OK, with permission drift clamped on sight

## Traceability

| `b-` AC | cases |
|---|---|
| AC1 — an evidence-free round cannot close silently | TC-1, TC-3…TC-6, TC-27, TC-28 |
| AC2 — owner-only marker, fails closed, no anchor advance | TC-18…TC-20, TC-24, TC-29, TC-30, TC-36 |
| AC3 — working path unaffected | TC-2, TC-7…TC-11, TC-34, the matrix |
| AC4 — neither malformed roster nor marker reads as reviewed | TC-13 (wide), TC-20 + TC-24 (closed) |
| AC5 — one rule, both families | TC-5 (plan shape), TC-3 (exec shape), TC-33 |
| AC6 — a new test fails before the fix | TC-1 |
| AC7 — coverage of shapes, roster forms, marker forms, idempotency | Groups B–G, Reliability |

## Decomposition Check
- [ ] **Time**: ~1 day including tests. Not triggered.
- [ ] **People**: single worker. Not triggered.
- [ ] **Complexity**: one concern. Not triggered.
- [ ] **Risk**: no component needs isolation. Not triggered.
- [ ] **Independence**: one decision. Not triggered.

**Result**: 0 of 5 signals. No decomposition. Unchanged from `a-`, `b-`, `c-` and `d-`.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case was executed. `t/closure-gate.t` shipped with 29 subtests covering Groups
C–H plus the no-false-refusal matrix; `t/checkpoint-anchor.t` gained 4 subtests and changed
none of its 39 pre-existing ones. Suite: 102 files, 1815 tests, all pass.

Two cases were added beyond the plan:

- **TC-53**, characterising the cwd-relative config surface D9 introduced — written in `g-`
  after the security lens showed `f-`'s corrected claim was still too narrow. It measures
  both directions: a stray directory's config refuses a round the wf file's own repo would
  have closed, and the file's own repo config is ignored from another cwd.
- **TC-267-1**, a regression case for the gate's own message shape.

## Lessons Learned
**A cached file-scope `my` forces subprocess isolation.** `load_config` caches its result, so
Group H runs every case as a separate process. Worth naming in the plan for any future suite
touching a config reader — in-process cases would have silently tested the first case's
config for all of them.

**A residual you accept deserves a characterisation test.** TC-53 turns "we accept this cwd
surface" from a sentence in a design document into a fact the suite will notice changing.
The plan's stated pass bar and TC-27's cardinality were both corrected against the `f-`
changeset review rather than left stale.
