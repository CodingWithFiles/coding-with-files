# Namespace reviewer captures per run - Testing Plan
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.1
- **Review Anchor**: 7cfe101fbc20f0f5b364512b02745d71fc73cee6

## Goal
Define test strategy and validation approach for Namespace reviewer captures per run.

## Test Strategy

### Two rules that override convenience, both learned from incidents

1. **No test invokes a live helper against the real task scratch.** Task 272 destroyed five
   real reviewer reports with a test that did. Everything here drives the boundary under a
   localised `$CWF::Common::SCRATCH_BASE`.
2. **Every time-dependent case is fabricated with `utime`, never waited for.** The equal-mtime
   boundary is reachable at second granularity and is the case both predicates turn on; a
   test that races the clock is a test that passes for the wrong reason.

### Test Levels
- **Unit** — `classify_dir`'s dating branch and `%found` bookkeeping; `read_existing`'s
  widened return; `begin_review_run` after the sweep is removed.
- **Integration** — a report travelling capture → classify → preserve under a localised
  scratch base, including across a second run boundary.
- **Contract/regression** — the existing suite, unchanged except where a contract
  deliberately moved: `t/artefacthelpers.t` TC-35 must still pass untouched (FR6), and any
  test that needs editing is evidence the change went further than intended.

### Test Coverage Targets
- **Every new branch has a case**: stale, undeterminable mtime, equal mtime, failed open,
  attribution unavailable — in both the classifier and the gate, where both exist.
- **Both families** (`plan`, `changeset`) for the FR1 regression. One family passing is not
  evidence for the other; they are separate callers of one function.
- **Both directions of every asymmetric predicate.** The two `<` / `<=` sites must each have
  a case proving the *other* direction would fail, or a later "tidy-up" will unify them.

## Test Cases

### The FR1 regression — the one that must fail first

- **TC-1 (plan family)**: a second run must not destroy the first run's report.
  - **Given** a localised scratch base with a `plan` marker for task N phase `design`, and a
    report written through the capture path
  - **When** `begin_review_run` is called again for the same task and phase
  - **Then** the first report's bytes read back unchanged.
  - **Must fail on the pre-change code.** Capture that failure output for
    `f-implementation-exec.md` — AC1 cannot be re-verified once the change lands.
- **TC-2 (changeset family)**: identical, via `security-review-changeset`'s boundary.
- **TC-3 (FR1 second half)**: after the second boundary, a reviewer of the *new* run is still
  captured — the monotonic gate must not refuse it. This is the failure mode that gating the
  sweep would have produced, and FR1 forbids it explicitly.

### The dating guard in `classify_dir`

- **TC-4**: a report older than the run epoch yields a `missing:` line, **not** a classified
  verdict, and **not** silence. (The silence case is the regression the `%found` ordering
  introduces if got wrong.)
- **TC-5**: a report with mtime **exactly equal** to the run epoch is stale. Fabricated with
  `utime`. Proves the `<=` direction.
- **TC-6**: a report whose `fstat` fails is stale.
- **TC-7**: a report that cannot be opened (planted symlink, `O_NOFOLLOW` ⇒ ELOOP) classifies
  `error` **and counts as found** — it must not appear as `missing:`. This pins Task 243 D9's
  decision, which the reordering could silently undo.
- **TC-8**: a fresh report (mtime strictly newer) classifies normally. The control case.

### The attribution refusal in `security-review-classify`

- **TC-9**: discovery mode with an unresolvable attribution exits non-zero with a
  `[CWF] ERROR:` naming the reason, and emits **no** `missing:` lines.
- **TC-10**: `review-report-preserve`'s path is unaffected — it passes `run_epoch` explicitly
  under `ttl => 'exempt'`, so a marker past its TTL must still preserve. This is the case the
  refusal must not catch, and the one a careless scoping would break.
- **TC-11**: every other attribution shortfall still reports the non-fatal
  `run-attribution: unavailable (<reason>)` and exits 0 — the published contract survives
  except where FR3(b) requires otherwise.

### The monotonic gate

- **TC-12**: an existing report **strictly older** than the marker epoch is overwritten, and
  the overwrite is recorded in the capture log.
- **TC-13**: an existing report with mtime **equal** to the marker epoch is **not** stale —
  today's monotonic rule applies. Fabricated with `utime`. This is the counterpart of TC-5
  and proves the two predicates differ on purpose: here a wrong "stale" destroys a real
  report, and the message that would replace it is routinely a post-hand-back
  acknowledgement.
- **TC-14**: an undeterminable mtime is **not** stale — the write is refused.
- **TC-15**: `read_existing`'s `(-1, …)` arm still refuses, and now emits the FR6 warning.
- **TC-16**: within one run, the `error` → verdict upgrade still works and a
  verdict → `error` downgrade is still refused. Unchanged behaviour, pinned because the
  branch around it moved.

### FR6 — the boundary and the hook

- **TC-17**: `t/artefacthelpers.t` TC-35 passes **unmodified** (marker write forced to fail →
  no run id, reason matching `cannot write run marker`).
- **TC-18**: a caller's exit-1 posture on a boundary failure, asserted rather than left to a
  comment — the one new assertion the improvements lens allowed for at requirements.
- **TC-19**: each hook non-write path — marker unusable, scratch unavailable, no path formed,
  newline in target, unreadable target, failed write — exits 0 **and** emits a
  `[CWF] WARNING:` on **STDERR**. Assert the stream: stdout is the block-decision JSON
  channel and a warning there corrupts the decision.

### Preservation ordering (DD0) and the Author Response

- **TC-20**: `cwf-checkpoint-commit` stages the preserved run directory, so an Author Response
  written after preservation reaches the commit. Regression for the defect observed on this
  task's own phase b.
- **TC-21 (AC7, as restated)**: a grep-level check that each of the four skill/doc files
  contains exactly one `review-report-preserve` invocation, positioned after the
  `security-review-classify` call. This is what the move can verify; the residual —
  preservation still being a step a session can skip — is not testable and is carried by the
  `Stop`-hook backlog entry.

### Non-Functional

- **Security**: TC-7 (symlink never followed), TC-9/TC-10 (refusal scoped so it cannot be
  used to suppress a legitimate round), TC-13 (the destructive licence is the conservative
  one), TC-19 (stream separation). Plus: no test may leave a file outside the localised
  scratch base — assert it after each run.
- **Reliability**: every new branch fails closed in the direction its site requires, and the
  two directions are tested against each other (TC-5 vs TC-13).
- **Performance**: not measured. The boundary loses a `readdir`-and-unlink loop and gains
  nothing; there is no plausible regression to bound, and asserting a timing on a filesystem
  operation would be noise.
- **Usability**: TC-9's diagnostic names the attribution reason, not just "failed".

## Test Environment

### Setup Requirements
- Perl core modules only. `prove -r t/` bare — `PERL5OPT=-CDSLA` is already in the settings
  env and an inline assignment trips a permission check.
- A localised `$CWF::Common::SCRATCH_BASE` per test file, torn down after.
- `utime` for every mtime-dependent case. No `sleep`.
- Marker and ledger fixtures written directly, not by invoking a live helper.

### Automation
- The existing `prove -r t/` gate. No new framework, no CI change.
- New cases land in the existing files: `t/artefacthelpers.t`,
  `t/security-review-module.t`, `t/security-review-classify.t`,
  `t/subagentstop-changeset-review-capture.t`, `t/review-report-preserve.t`.

## Validation Criteria
- [ ] TC-1 and TC-2 fail on the pre-change code, with the output recorded in
      `f-implementation-exec.md`
- [ ] All test cases passing
- [ ] `prove -r t/` green
- [ ] `cwf-manage validate` clean, with recorded permissions restored on every edited
      hashed file
- [ ] TC-17 passes with `t/artefacthelpers.t` TC-35 unmodified — an edit there is evidence
      the change went further than intended
- [ ] Source-level grep clean: no remaining prose describing the sweep, and every
      `review-report-preserve` / `security-review-classify` invocation site accounted for

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases executed and pass. Two test artefacts were added beyond the plan, both
in response to review findings: six `overwrite_licensed` rows in
`t/security-review-module.t` (closing the capture-hook gate from 4-of-5 to 5-of-5) and
the new `t/checkpoint-commit-staging.t` (a real regression guard for TC-20, which the
plan had accepted as live-verified only). Suite at task end: 114 files, 2281 tests, PASS.

## Lessons Learned
Fabricating times with `utime` rather than sleeping was the right call and produced no
flakiness across every mtime boundary case, including the equal-mtime cases on both sides
of the asymmetry.

Two weaknesses the plan did not anticipate, both found in review:

- **A case that cannot fail is not coverage.** TC-14 was planned as a control case and
  could not go red if the guard it covers were inverted. The plan's own table said so; the
  review pressed on it, and the answer was to make the arm reachable by extracting the
  predicate, not to reword the table.
- **"Live-verified against this task's own commit" is an observation, not a guard.** TC-20
  was planned that way. Two lenses independently rejected it for a defect that had already
  regressed once. Reproducibility plus prior recurrence should have forced a real test at
  plan time.
