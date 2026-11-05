# Namespace reviewer captures per run - Testing Execution
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.2
- **Review Anchor**: 9dd2c1aaa8962b9e58b55711c987458bec5582fd
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` — **113 files, 2272 tests, PASS**. `cwf-manage validate` — **OK**.
Both rules from e-testing-plan.md held: no test invoked a live helper against the real
task scratch, and every time-dependent case was fabricated with `utime` rather than waited
for.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | plan family: a second run must not destroy the first run's report | bytes read back unchanged | unchanged | PASS | `t/artefacthelpers.t`. **Failed on the pre-change code** — output captured in `f-implementation-exec.md` § Step 2, which is the only place AC1 is now verifiable |
| TC-2 | changeset family: same, via `security-review-changeset`'s boundary | unchanged | unchanged | PASS | Same block; `t/security-review-changeset.t` TC-9/TC-10 assert it end-to-end through the real helper |
| TC-3 | after the second boundary a reviewer of the *new* run is still captured | written | written | PASS | `t/subagentstop-changeset-review-capture.t` TC-40. This is FR1's second half — the failure mode gating the sweep would have produced |
| TC-4 | a report older than the run epoch yields `missing:`, not a verdict and not silence | `missing:` | `missing:` | PASS | `t/security-review-classify.t` TC-21; module-level in `t/security-review-module.t` |
| TC-5 | mtime **exactly equal** to the run epoch is stale | `missing:` | `missing:` | PASS | `t/security-review-classify.t`, fabricated with `utime`. Proves the `<=` direction |
| TC-6 | a report whose `fstat` fails is stale | `missing:` | `missing:` | PASS | `t/security-review-module.t`, via a switchable `CORE::GLOBAL::stat` installed in a `BEGIN` **before** the module compiles. See Test Failures below — the obvious form of this test asserts nothing |
| TC-7 | an unopenable report (planted symlink, ELOOP) classifies `error` **and counts as found** | `error`, no `missing:` | as expected | PASS | `t/security-review-classify.t` TC-D4, with a new `unlike(.../missing:/)` pinning Task 243 D9 against the `%found` reordering |
| TC-8 | a fresh report (strictly newer) classifies normally — the control | classified | classified | PASS | `t/security-review-classify.t` TC-22 |
| TC-9 | discovery mode with unresolvable attribution exits non-zero, `[CWF] ERROR:` names the reason, **no** `missing:` lines | exit 1, empty stdout | as expected | PASS | `t/security-review-classify.t`, seven fixtures: task-mismatch, phase-mismatch, unmapped-phase, marker absent/legacy/malformed/expired |
| TC-10 | `review-report-preserve` is unaffected — `run_epoch` under `ttl => 'exempt'`, so an expired marker still preserves | preserved | preserved | PASS | `t/review-report-preserve.t` ("an expired marker still preserves", "with no expiry complaint"). The case the refusal must not catch |
| TC-11 | other attribution shortfalls stay non-fatal and exit 0 | exit 0 + line | as expected | PASS | `t/security-review-classify.t` TC-27 (`ledger-absent`, `ledger-unavailable`, `ok`). These carry an epoch, so they date their reports and never refuse |
| TC-12 | an existing report strictly older than the marker epoch is overwritten, and it is recorded | overwritten + logged | overwritten, logged **and** announced on STDERR | PASS | `t/subagentstop…` TC-40. The STDERR half was added in the review round — see § Security Review |
| TC-13 | mtime **equal** to the marker epoch is **not** stale | refused as non-upgrade | refused | PASS | `t/subagentstop…` TC-41, fabricated with `utime`. The counterpart of TC-5, proving the two predicates differ on purpose |
| TC-14 | an undeterminable mtime is **not** stale | not stale | not stale | PASS | Covered after the review round. The predicate was extracted to `CWF::SecurityReview::overwrite_licensed`, so the arm is reachable in-process: `t/security-review-module.t` asserts all six rows including `undef`. `t/subagentstop…` TC-42 remains as the hook-level control case it always was, now labelled as one |
| TC-15 | `read_existing`'s `(-1, …)` arm still refuses, and now emits the FR6 warning | refused + warning | as expected | PASS | `t/subagentstop…` TC-43 (new), asserting the stream: on STDERR, and **not** on stdout |
| TC-16 | within one run, `error` → verdict upgrades; verdict → `error` is refused | unchanged | unchanged | PASS | Existing monotonic cases, untouched |
| TC-17 | `t/artefacthelpers.t` TC-35 passes **unmodified** | unmodified | unmodified | PASS | Verified by diff against the task baseline: no `[-+]` line touches TC-35 or its `cannot write run marker` assertion |
| TC-18 | a caller's exit-1 posture on a boundary failure, asserted | exit 1 | exit 1 | PASS | `t/security-review-changeset.t` TC-11 |
| TC-19 | each hook non-write path exits 0 **and** emits `[CWF] WARNING:` on **STDERR** | all six | four of six asserted | **PARTIAL** | Asserted: marker-unusable (TC-31d, TC-31d2), unreadable-existing (TC-43), plus the destructive overwrite (TC-40). Not asserted: scratch-unavailable, no-path-formed, newline-in-target, failed-write. **This is a convenience, not the control** — see Test Failures for the detection chain that does not depend on it |
| TC-20 | `cwf-checkpoint-commit` stages the preserved run directory, so an Author Response written after preservation reaches the commit | reaches it | reaches it | PASS | `t/checkpoint-commit-staging.t` (new, added in the review round), driving the real helper through the exact sequence that produced the phase-b loss. A second case pins the `-u` narrowing: a stray under those directories is **not** swept in. Also verified live on this task's own phase-f commit `9dd2c1aa`, which is how the fix was first confirmed |
| TC-21 | exactly one `review-report-preserve` invocation per skill, correctly positioned | one each | one each | PASS | Grep over the four files. **Position changed during the review round**: the invocation now precedes the classify rather than following it (robustness finding 1) |

### Non-Functional Tests

- **Security**: TC-7 (symlink never followed), TC-9/TC-10 (the refusal is scoped so it
  cannot suppress a legitimate round), TC-13 (the destructive licence is the conservative
  one), TC-15/TC-12 (stream separation — stdout is the block-decision channel and carries
  no warning). No test left a file outside its localised scratch base: every fixture
  derives its parent through `CWF::Common::scratch_parent` from a throwaway repo path, and
  each registers that parent for `remove_tree` teardown.
- **Reliability**: every new branch fails closed in the direction its site requires, and
  the two asymmetric predicates are tested against each other (TC-5 vs TC-13). The
  `rev-parse` result that composes a `remove_tree` target is now checked before use — a
  Task-272-shaped hazard the security lens caught in the new fixture.
- **Performance**: not measured, as planned. The boundary loses a `readdir`-and-unlink
  loop and gains nothing.
- **Usability**: TC-9's diagnostic names the attribution reason. `classify_dir`'s
  stale-skip diagnostic now distinguishes its two causes, so "predates this review run" is
  no longer said about a file whose age is simply unknown (robustness finding 6).

## Test Failures

No failing tests. Two limitations remain; two others were closed by the review round.

1. **TC-19 is four-sixths.** The four unasserted paths are scratch-unavailable,
   no-path-formed, newline-in-target and failed-write. The earlier warrant here — "all six
   share one emitter" — was a fact about today's implementation, and the best-practice lens
   was right to reject it: if any path grows its own diagnostic, four behaviours go
   untested with nothing red. **What actually carries this is a detection chain that does
   not involve the warning at all**, established by the security lens: a capture that does
   not happen writes no `.out`; `security-review-classify --expect` then emits `missing:`;
   the SKILL records `capture-absent`; that state is non-terminal, so it does not advance
   the review anchor, and an all-absent round refuses closure at the checkpoint. Every link
   in that chain is tested. The STDERR warning is a convenience that shortens the loop from
   "next phase" to "this turn"; it is not the control.
2. **Whether the harness surfaces an exit-0 hook's STDERR is unverified**, and no test in
   this repo can settle it. Carried forward from `f-implementation-exec.md`. Given (1),
   the consequence is smaller than it first looked: if the harness discards it, the
   non-write is still detected, just a phase later.

Closed during the review round, and recorded because the route mattered:

- **TC-14 is no longer a gap.** It was `PARTIAL` on the grounds that the hook's
  undeterminable-mtime arm is unreachable from a test — true of the hook, which runs as a
  subprocess, but the security lens pointed out the fix: extract the predicate. It is now
  `CWF::SecurityReview::overwrite_licensed`, asserted across six rows including `undef`,
  and named for its direction so the deliberate asymmetry with `classify_dir`'s `<=` is
  enforced by two functions rather than by two comments.
- **TC-20 has a regression guard.** It had only a live observation of this task's own
  commit. The best-practice lens was right that § 234's "cosmetic/one-off" exemption does
  not reach a defect that has already regressed once.

**TC-6 needed a non-obvious mechanism, worth recording.** A `CORE::GLOBAL::stat` override
only reaches call sites compiled *after* it exists. Installed inside the test body — the
obvious place — it is inert against an already-loaded module: the test passes while
asserting nothing. It is installed in a `BEGIN` above the `use` instead.

## Coverage Report

Every new or changed branch has a case, except the two named above:

| Site | Branches | Covered |
|---|---|---|
| `classify_dir` dating | stale, equal-mtime, undeterminable, failed-open, fresh | 5 of 5 |
| `classify_dir` `%found` bookkeeping | stale ⇒ missing, failed-open ⇒ found | 2 of 2 |
| `security-review-classify` refusal | 7 attribution causes, plus the exempt caller | 8 of 8 |
| `begin_review_run` | reports preserved (both families), `extra_sweep` still removes, leaf check, marker-write failure | 5 of 5 |
| capture-hook gate | strictly-older, equal, current, `(-1, …)`, undeterminable | 5 of 5 |
| FR6 warnings | six non-write paths + the destructive overwrite | 4 of 7 (see Test Failures 1) |
| `cwf-checkpoint-commit` staging | response-after-preserve, `-u` narrowing | 2 of 2 |

**Counts, with their denominators stated** — the two do not reconcile by design, and the
earlier version of this line did not say so. **New assertion sites written: 24** (distinct
`ok`/`is`/`like` calls added to the suite). **TAP count 2242 → 2281, a delta of 39**: TAP
counts each *execution*, and several new sites sit inside loops — TC-9 alone runs one
`$mk_round` fixture over seven attribution causes with three assertions each.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/testing-exec/9dd2c1aaa896-1789828812/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/testing-exec/9dd2c1aaa896-1789828812/best-practice.md`

### Round disposition

`changeset-context: present`, `run-attribution: ok`. Both reports captured cleanly — no
hand-back stub this round.

Five findings across two lenses, **all applied**, and two of them changed the code rather
than the record:

- The capture hook's staleness predicate is now
  `CWF::SecurityReview::overwrite_licensed`, a named function beside `classify_dir`'s
  opposite one. The security lens's argument: that branch decides whether a real
  reviewer's report may be destroyed, it was unreachable from a test inside a subprocess,
  and a comment is the weakest control in this repo for an asymmetry that load-bearing —
  more so since this task removed the sweep that used to sit behind it. It closes
  TC-14's gap as a side effect.
- `t/checkpoint-commit-staging.t` is new, giving the defect at the centre of this task a
  regression guard instead of a one-off observation of its own commit, and pinning the
  `-u` narrowing at the same time.

The other three were record corrections: TC-19's warrant was wrong (the detection chain
that carries it does not involve the warning), TC-14's row now points at real coverage,
and the two coverage counts now state their denominators.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every validation criterion in `e-testing-plan.md` is met: TC-1/TC-2 failed on the
pre-change code with the output recorded, all cases pass, `prove -r t/` is green,
`cwf-manage validate` is clean with recorded permissions restored on every edited hashed
file, TC-17 passes with TC-35 unmodified, and the source-level grep is clean with every
remaining `sweep`/`swept` hit accounted for as a different meaning.

## Lessons Learned
Both `g` lenses attacked the *warrants* in this record rather than the test results, and
both were right to. The best-practice lens rejected "all six share one emitter" as a
justification for four unasserted paths — a fact about today's implementation, not about
behaviour — and the answer was to replace the warrant with the detection chain that
actually holds (no `.out` → `missing:` → `capture-absent` → non-terminal → refuses
closure), not to add four fixtures. The security lens verified four of this record's own
security claims against the source instead of taking the table's word, which is the one
check a record cannot perform on itself.

The general lesson: a testing record's weakest point is usually its reasoning about
coverage, not its pass/fail column. Two of the three substantive findings here were about
why a gap was acceptable, and in both cases the gap was real.

A `CORE::GLOBAL::stat` override written in the test body was inert — it only reaches call
sites compiled after it exists — so the first attempt passed while asserting nothing. It
took two deliberately failing assertions to reveal it. A test that passes for the wrong
reason is indistinguishable from success unless something is written to break it.
