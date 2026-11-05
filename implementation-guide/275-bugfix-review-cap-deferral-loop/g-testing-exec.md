# Review cap deferral loop - Testing Execution
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.2
- **Review Anchor**: 08344413d85948a68b867a688d3e27b7a9a0e614
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### The review anchor was rewritten before this phase ran

`cwf-checkpoint-commit` writes the next phase's anchor forward-only and will not
overwrite one that exists, so this file inherited `f-`'s anchor
(`0dc151fca7a16f22e7753d782209b82c1ec131df`) and would have measured the identical
~5522-line window and halted identically. On the owner's instruction the anchor was
rewritten to `08344413d85948a68b867a688d3e27b7a9a0e614` — the `f-` phase checkpoint —
so this phase measures only its own work.

This is the third shape of the "anchor never moves" defect (after workflow-step
re-runs and merged child subtasks) and is already filed as a discovery entry in
`BACKLOG.md` (committed at `58dac5e9`). The rewrite here is a deliberate manual
act recorded so a later reader does not mistake it for drift; making it
unnecessary is that discovery task's subject, not this phase's.

### What this phase actually did

`e-testing-plan.md` is a re-run revision: it plans TC-41–TC-87 against work that
largely landed **with its tests** in subtasks 275.1–275.3 and in `f-`. So the
executable part of this phase is the suite, and the substantive part is checking
that each planned test case is genuinely asserted somewhere rather than assumed.
That check was run as three parallel evidence sweeps over `t/`, each required to
cite `file:line` it had read, with the sharpest claims re-verified directly here.

**A test whose name matches is not evidence.** Several plan TCs turned out to
name subs, line numbers or mechanisms that the implementation did not ship —
recorded below as plan/implementation divergence, not as passing tests.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-41–TC-44 | § A inverted fixtures now sealed | digest-less fixtures no longer discharge | as expected | PASS | `t/closure-gate.t:728,789,807`; `(Halted)` message assertions survive verbatim at `:752-771` |
| TC-45 | frozen-fixture oracle replaces the subprocess oracle | reader no longer its own oracle | oracle in place; TC-4/TC-4a still shell out | PARTIAL | `t/markdownparser.t:598`; the two divergence tests were not restated as properties |
| TC-46 | `section_bounds` LIST/empty contract preserved | both retained | as expected | PASS | `t/markdownparser.t:409,456` |
| TC-47 | `contextinheritance.t` rewritten for the shared pair | path-based subtests rewritten | fence fixture added; five path-based subtests unchanged | PARTIAL | `Core.pm` kept path-based wrappers, so nothing was deleted |
| TC-48 | withdrawn doc-scoped artefact swept | assertions and scaffolding both gone | assertions swept, scaffolding remains | PARTIAL | `doc_confirm_count`/`doc_changeset_of` have no callers |
| TC-49 | legend record-type count asserted | count matches enumeration | count **removed**, not corrected | PASS (by other means) | `security-review-changeset:1300-1302` now says the types are enumerated "and nowhere else"; there is no count left to drift |
| TC-50, TC-51 | transition table's new `* → halted` cells | asserted both sides | as expected | PASS | `t/task-state.t:852-872`; `(Reviewed) → --halt` not exercised through the script |
| TC-52–TC-55, TC-58 | S1 binding: FR12's four properties | one assertion each | as expected | PASS | `t/task-state.t:1264,1304,1279,1185,1451` |
| TC-56 | one identity producer, four consumers agree | single seal-then-verify-at-all-four test | asserted, but scattered across four sites | PARTIAL | `t/task-state.t:1326` |
| TC-57 | pre-S1 record has a route out | real pre-S1 fixture | route fully asserted; fixture is recomputed, not taken from `f-implementation-exec.md` | PARTIAL | `t/task-state.t:1550` |
| TC-59 | **the regression test for the whole round** | halt refuses closure in every round shape | as expected | PASS | `t/closure-gate.t:826`; controls assert each shape closes *without* the halt first |
| TC-60, TC-61 | refusal ordering and the surviving evidence-free half | fence floor outranks the halt | as expected | PASS | `t/closure-gate.t:858`, `:752-771` |
| TC-62 | `halted` stays out of `%REFUSE_VOCABULARY` | absence asserted + unrecognised-token warning | absence asserted; warning text not asserted | PARTIAL | `t/closure-gate.t:908-911` |
| TC-63, TC-64 | `--clear` writes `(Reviewed)`; a `(Reviewed)` file closes | close asserted, not just the write | as expected | PASS | `t/closure-gate.t:881-888` asserts the close itself |
| TC-65 | three negatives for `(Reviewed)` | each asserted | behaviour asserted; **two named subs do not exist** | PARTIAL | `_has_unreviewed_code_marker` / `_has_waived_code_review` are absent from the whole tree — plan named a design draft that did not ship |
| TC-66 | re-breach reproduction, end to end | one test does the whole loop | pieces asserted separately | PARTIAL | no single end-to-end re-breach test; no CLI assertion that `--halt` over `(Reviewed)`/`(Waived)` exits 0 |
| TC-67 | superseded route stays visible | `superseded <kind>` surfaced and counted | as expected | PASS | `t/task-state.t:1491-1503`, `t/phase-set-consumers.t:903` |
| TC-68 | `--reason` optional for `--clear`, same validation | as expected | as expected | PASS | `t/cwf-record-code-review-disposition.t:545-558` |
| TC-69, TC-70 | `heading_extent` level rule; non-heading start refused | `#` closes `##`, `###` does not | as expected | PASS | `t/markdownparser.t:619,696` |
| **TC-71** | every live call site is ATX-anchored | enumeration asserted in the test | **written this phase** | PASS (new) | `t/markdownparser.t` — found a **fifth** unenumerated call site on first run |
| TC-72 | the bypass S4 would otherwise create | `# x` inside a record reads unverified | as expected | PASS | `t/task-state.t:1214` |
| **TC-73** | `$fence` stays required | omitting the map is fatal | **refuted — it is not** | **NOT MET** | see Test Failures; backlogged |
| TC-74 | frontmatter boundary, both halves | reader has one, module does not | reader half asserted; module half not | PARTIAL | `t/cwf-markdown-reader.t:183`, `t/markdownparser.t:598` |
| TC-75 | `/a`: U+00A0-padded heading is not a heading | as expected | as expected | PASS | `t/markdownparser.t:650-670` |
| TC-76, TC-77 | byte-identical program output / structural map | before-and-after byte comparison | module-level agreement only | PARTIAL | no golden-file comparison of `cwf-markdown-reader` program output; `context-inheritance-v2.0`'s map not byte-compared |
| TC-78 | reader resolves its library independent of cwd | property holds | holds, **by a different mechanism** | PASS | `cwf-markdown-reader:46` uses `__FILE__`, not `FindBin` — `:42` explains FindBin's `Cwd` fallback spawns `/bin/pwd` |
| TC-79, TC-81 | `Over cap:` stamped on generated output; plan family guarded | as expected | as expected | PASS | `t/review-report-preserve.t:844,838` — asserted on generated output, per the Task 59/90 rule |
| TC-80 | the fail-open the obvious fix reinstates | malformed → `yes` (safe default) | malformed → `unknown (malformed)` | PARTIAL | anchoring/confinement fully asserted; the **token differs from the plan** — see divergence note |
| TC-82 | `retrospective-extras.md` registered, owner-only | registered and validated | registered (`script-hashes.json:86-90`, `0400`), owner-only covered transitively | PARTIAL | nothing asserts *this* doc is registered; the coverage walker does not reach `.cwf/docs/skills/` |
| TC-83 | no `docs.out` reference remains; discount arithmetic intact | both halves | arithmetic intact; **references do remain, by design** | PARTIAL | `security-review-changeset:533` sweeps stale ones and `security-review-classify:231` explains why — the plan predates the sweep-not-delete design |
| TC-84, TC-86 | `/a` on `$WINDOW_RE`; JSON carries `code_review` | as expected | as expected | PASS | `t/task-state.t:1243,1254`; `t/phase-set-consumers.t:845` |
| TC-85 | windowless halt names its phase | `_disposition_render` renders the phase letter | outcome holds; **the stated mechanism is refused by contract** | PARTIAL | `_disposition_render` deliberately takes no `phase` argument (removed in `f-`); the phase is derived from the path |
| **TC-87** | the misplaced comment block | moved above the sub it documents | **was not moved; moved this phase** | DONE (this phase) | plan cited `security-review-changeset:2602`, but that file is 1757 lines — the artefact is `t/security-review-changeset.t:2587` |

### Non-Functional Tests

- **Security (NFR4)** — the named security suite (TC-52–TC-58, TC-70, TC-72,
  TC-75, TC-78, TC-80, TC-84) is green, and the property the task exists for
  holds: no change permits an unreviewed phase to read complete (TC-41, TC-55,
  TC-59, TC-64, TC-72 all assert the refusal). **One qualification**: TC-73's
  refutation is a fence-blindness hole in a shared parser, which is the same
  fail-open family — latent rather than live, because no caller omits the map.
- **Reliability (NFR5)** — the "a refusal leaves the file unchanged" idiom is
  asserted throughout `t/task-state.t`'s refusal cases. Not re-derived here.
- **Usability (NFR2)** — a property of the documented procedure, asserted by
  reading the skill text rather than by a test, exactly as the plan says. The
  `f-` phase's own halt/clear cycle exercised it end to end: one helper call per
  route, a reason required only to waive.
- **Performance (NFR1)** — no changeset-wide scan added. Suite wall-clock is
  119s for 113 files, unchanged from the pre-phase measurement.

## Test Failures

### TC-73 — `section_bounds` accepts an undef fence map (NOT MET, backlogged)

The plan asserts "`section_bounds` cannot be called without a fence map". It can.

**Reproduction**: `section_bounds(\@lines, qr/^## Status/, undef)` over
`"# T\n## Status\nx\n"` returns `(1, 2)` — no warning, no death. Rvalue
dereference of an undefined scalar yields undef, so `next if $fence->[$i]`
(`MarkdownParser.pm:347`) never skips and every line reads as unfenced.

**Consequence**: `CWF::Common::md_section`'s recorded *by-construction*
guarantee that every section scan is fence-aware rests on no caller omitting the
map, which nothing enforces. A fence-blind scan finds headings inside fenced
blocks — the substitution a model-authored document can perform on a reader that
parses it.

**Why it is latent, not live**: the two direct `section_bounds` callers
(`TaskState.pm:1847`, `:2968`) both pass a map, and every other route reaches it
through `has_section` or `find_field_line_lines`, which build their own. TC-71
asserts this — but only for calls in the shape its scan recognises, so it is a
tripwire rather than a proof of absence, and the enforcement sits in a test
where it belongs in the function.

**Corrected during review.** The first draft of this section and of the backlog
entry both said "all five live call sites pass a map, now asserted by TC-71".
That was wrong twice: TC-71's capture regex stopped at the second argument and
never examined the fence argument at all, and "five" conflated the five *section
patterns* with the two *`section_bounds` callers*. The security reviewer caught
it. TC-71 was extended to assert the fence-map property for real (with a
negative control, since an empty result set is also what a detector that matches
nothing produces) and both records were corrected. Recorded rather than quietly
amended because the defect was a record overstating a control — the same class
this task exists to close, reproduced in the phase that was reporting on it.

**Disposition**: the test was **withdrawn rather than weakened**. Writing it to
assert the observed behaviour would have recorded the fail-open as correct, and a
tripwire that fails when someone later adds the guard is worse than none. Filed
as a `bugfix` backlog entry instead; the fix is one `croak` in the shape
`headings` already uses, plus the TC-73 the plan specifies. Not done here because
production changes belong to `f-`, not to testing execution.

### `t/plan-round-resolve.t` test 48 — intermittent

`TC-50: no capture invocation refreshes the index` failed once during a full
`prove -r t/` run, then passed in isolation and on an immediate re-run of the
full suite. Two subsequent full runs are green.

No root cause is claimed. It is a git-index assertion, which is the family most
exposed to the background-git contention this project already works around with
the `sleep 1 && git` prefix, but that is a hypothesis and was not verified.
Recorded here rather than dismissed, because an intermittent test that is
re-run until green is indistinguishable from a passing one, and this is the only
place that distinction survives.

## Coverage Report

No coverage instrumentation exists in this repo and none was added; the plan's
targets are obligations against named behaviours.

**Suite**: `prove -r t/` — **113 files, 2239 tests, PASS** (119s). The count rose
by one from the pre-phase 2238: the TC-71 subtest added, the attempted TC-73
subtest withdrawn.

**`cwf-manage validate`**: OK. No permission drift; no sha256 drift.

**Plan coverage**, 47 test cases (TC-41–TC-87), after this phase's work:

| Disposition | Count | |
|---|---|---|
| Asserted | 30 | includes TC-71 (written this phase) and TC-87 (done this phase) |
| Partial | 16 | asserted in substance, narrower than the plan's wording |
| Not met | 1 | TC-73 — refuted and backlogged |

**The partials are not uniform, and three are plan errors rather than gaps** —
the plan named things the implementation deliberately does not have:

- **TC-65** names `_has_unreviewed_code_marker` and `_has_waived_code_review`.
  Neither exists anywhere in `.cwf/lib`, `.cwf/scripts` or `t/`.
- **TC-85** requires `_disposition_render` to render the phase letter. It takes
  no `phase` argument by contract — that argument was deleted in `f-` this task,
  and the phase is derived from the file path instead.
- **TC-80** specifies `yes` as the safe default for a malformed record; the
  helper returns `unknown (malformed)`. `unknown` is not `no`, so the fail-safe
  direction is preserved and arguably stated more honestly, but plan and code
  disagree on the token.

**Two further plan/record divergences**, both harmless and both recorded so a
later reader does not chase them: TC-78's `use FindBin` recipe is contradicted by
`cwf-markdown-reader:46` on purpose, and TC-87 cites a line number in a file
1757 lines long.

The remaining partials are genuine narrowness — no golden-file comparison of the
reader's program output (TC-76), no byte-comparison of `context-inheritance-v2.0`'s
structural map (TC-77), no end-to-end re-breach test (TC-66), and the residual
scaffolding of the withdrawn doc-scoped artefact (TC-48). None blocks the task's
own property; each is a place a future regression could hide.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/testing-exec/08344413d859-1789722764/security.md`

Two findings, both acted on. The first is recorded in full under Test Failures
above: this file and the backlog entry both cited TC-71 as asserting that callers
pass a fence map, which it did not check — a record overstating a control. TC-71
was extended to assert it, and both records corrected. The second was that the
enumeration had several silent-skip paths (unreadable sources skipped with `or
next`, a roster missing `.cwf/scripts/hooks/**` and `.cwf/scripts/*.d/**`); the
roster is now walked with `File::Find` over `.cwf/lib` and `.cwf/scripts` entire,
and an unreadable source is fatal. The remaining narrowness — wrapped calls and
inline `qr//` arguments are invisible to a line-scoped scan — is now stated in
the subtest's own comment rather than left implied by its name.

The reviewer independently verified the anchor rewrite against git before
accepting it, rather than taking this file's claim of authorisation as evidence
of it. That is the correct reading: a wf file asserting it was authorised is not
proof that it was.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/changeset-reviews/testing-exec/08344413d859-1789722764/best-practice.md`

Seven findings against the Perl and testing-discipline corpora. Two (the silent
`or next`, the narrow source roster) were already closed by the security round's
fixes before this report was read — it reviewed the same pre-fix snapshot. Four
more were applied: the exception assertion now names its class
(`/\(not-a-heading\)/`) instead of accepting any death; the anchoring check
accepts `qr{...}` as well as `qr/.../`, so a future pattern following the house
recommendation is not pushed towards the wrong delimiter to stay green; `/a` was
added to the new identifier-matching patterns, which had adopted the opposite
default to the `$WINDOW_RE` fix this same task made; and both detectors gained
negative controls, since an empty result set is also what a detector that matches
nothing produces.

The seventh is not fixed and is the honest residue: the fence-blind
`section_bounds` has no executable presence beyond the call-site tripwire. The
corpus's position is that a defect found belongs in the suite. The counter — that
a production `croak` belongs to an implementation phase, and that asserting the
current behaviour would record the fail-open as correct — is why it is backlogged
instead, and the reviewer stated that counter-argument itself.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Suite green at **113 files / 2239 tests**; `cwf-manage validate: OK`. Of the
plan's 47 test cases, 30 are asserted, 16 are narrower than the plan's wording,
and 1 (TC-73) is refuted and backlogged.

Three things this phase produced that the plan did not anticipate:

- **TC-71 found an unenumerated call site on its first run** — `alignment-resolve`
  passes a fifth section pattern that neither the plan nor the pre-write grep
  listed. It was ATX-anchored, so nothing was broken; the point is that the
  enumeration was wrong and only running it revealed that.
- **TC-73 is refuted, not merely unwritten.** `section_bounds` accepts an undef
  fence map and scans fence-blind. The test was withdrawn rather than weakened
  into asserting the fail-open.
- **The phase reproduced, in its own record, the defect class it was reporting
  on** — citing a test for a control it did not check. Caught by the security
  reviewer, fixed in the test rather than softened in the prose.

The review anchor was rewritten to `08344413` before the phase ran; the changeset
measured 36 production lines against a cap of 2000, where the inherited anchor
would have measured 5522 and halted. Both reviewers ran; neither was blocked.

## Lessons Learned
**Executing a test case is not the same as reading one.** Three of this plan's cases name
subs, arguments or tokens that do not exist, and one asserts behaviour that is refuted by the
code. None of that was visible from the plan.

**An empty result set is also what a detector matching nothing produces.** TC-71 initially
asserted a property its own capture regex never examined, and read as passing. Any test whose
success condition is "nothing matched" needs a negative control in the same subtest.

**An intermittent test re-run until green is indistinguishable from a passing one.**
`t/plan-round-resolve.t` test 48 failed once and passed three times afterwards. Recorded as
intermittent, with the contention hypothesis flagged unverified rather than asserted.

**A reviewer caught the author's record defect, not a code defect.** The value of the review
round here was in checking what the phase *claimed*, which is the one thing the test suite
cannot check.
