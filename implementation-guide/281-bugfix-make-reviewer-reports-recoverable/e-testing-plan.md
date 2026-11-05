# Make reviewer reports recoverable - Testing Plan
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.2
- **Review Anchor**: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f

## Goal
Define test strategy and validation approach for Make reviewer reports recoverable.

Cases trace to `b-requirements-plan.md` ACs and to the review findings folded into
`d-implementation-plan.md` Steps 1–6. **Restated rules:** FR2–FR4 cases fail first against
the pre-change code, and each failure is recorded in `g-testing-exec.md`; FR1 (TC-1) and AC3h
(TC-4) are exempt by name, expected to pass on first run. Every fixture report carries a
non-ASCII character (`—`).

## Test Strategy
### Test Levels
- **Unit**: `CWF::ReportPreserve`, the capture-record functions in `CWF::Common`,
  `begin_review_run`, `classify_dir` — called directly (`t/report-preserve.t`, `t/common.t`,
  `t/artefacthelpers.t`, `t/security-review-module.t`).
- **Integration**: the two capture hooks run as processes against isolated throwaway repos
  (`t/pretooluse-changeset-review-capture.t`, `t/subagentstop-changeset-review-capture.t`); the
  two helpers run as processes (`t/review-report-preserve.t`, `t/security-review-classify.t`).
- **System (live)**: this task's own `f` and `g` changeset rounds (AC2).
- **Regression**: `prove -r t/`, unchanged existing cases green.

### Test Coverage Targets
- Every b- AC and every d- Step 5/6 case below has one named test.
- Every new cause token (`source-untrusted`, `source-diverged`) and each tamper/unknown branch
  has at least one test that reaches it.
- Hook stdout asserted empty on every new path.

## Test Cases
### Functional Test Cases
- **TC-1 (FR1, AC1a; exempt)**: plan-family hand-back then acknowledgement
  - **Given**: a `plan-review-run` marker; agent type `cwf-plan-reviewer-robustness`
  - **When**: hand-back hook with a full `findings` report, then stop hook with a verdict-less
    acknowledgement
  - **Then**: the report path holds the report; classifies `findings`
- **TC-2 (D2 regression)**: `t/review-report-preserve.t` passes unmodified after Step 2
- **TC-3 (D2)**: `preserved_run_dir` / `preserve_lens` unit cases — cross-check refusals,
  `marker =>` bypasses the re-read, `create => 0` creates nothing, symlinked destination refused,
  moved code produces no stdout
- **TC-4 (AC3h; exempt)**: five concurrent `preserve_lens` into one new run dir all succeed
- **TC-5 (NFR4 containment)**: task tree / reviews dir / destination symlinked outside the repo
  - **Then**: refused with a cause; nothing written outside; via the hook, capture still lands,
    exit 0, empty stdout
- **TC-6 (FR2, AC2a/b)**: an `error` lens preserved at REDUCE carries
  `State: error — … NOT the reviewer's report`; a `findings` lens carries `State: findings`
  and a byte-identical body (AC2c)
- **TC-7 (D4 record)**: line grammar; digests 0/1/2; malformed line ignored; empty file ⇒ known
  empty; oversize/symlink ⇒ unknown
- **TC-8 (D4 reset)**: `begin_review_run` leaves an empty 0600 record for its family and leaves
  the other family's record untouched
- **TC-9 (AC4a)**: plant before any capture of the run
  - **Given**: fresh (empty) record; a well-formed `no findings` report at the report path
  - **When**: genuine `findings` hand-back
  - **Then**: genuine report in the slot; plant at `<report>.untrusted-<epoch>-<pid>`; tamper
    line with path, sha256, length; empty stdout
- **TC-10 (robustness, octets)**: genuine non-ASCII `findings` then acknowledgement ⇒ report
  stays, nothing moved aside
- **TC-11 (unknown provenance)**: oversize record ⇒ stored `findings` not replaced by a later
  acknowledgement; record append failure ⇒ capture aborted, named cause
- **TC-12 (AC4c)**: `error` then `findings` from one reviewer upgrades; TC-2H-4/6 green
- **TC-13 (AC3a, AC3e)**: `findings` hand-back ⇒ preserved copy placed, unstaged; a later
  acknowledgement leaves it byte-identical
- **TC-14 (AC3d)**: read-only task dir ⇒ capture lands, preserve failure logged, exit 0, empty
  stdout
- **TC-15 (AC3b)**: scratch leaf deleted after capture-time preserve ⇒ classify `findings`;
  preserve re-stages, exit 0
- **TC-16 (AC4b)**: scratch substituted after capture
  - `findings` lens ⇒ classify `findings` (copy is authority); preserve `refused
    (source-diverged)`, exit 3
  - `no findings` lens ⇒ classify `error` + stderr `untrusted`; preserve `refused
    (source-untrusted)`, exit 3
- **TC-17 (security D4-1)**: preserved copy edited to a `no findings` body under
  `State: findings` ⇒ `error`, tamper warning, no fall-through to scratch
- **TC-18 (D4 order)**: a previous round's leftover in scratch ⇒ `missing:`, no tamper warning
- **TC-19 (AC4f)**: a refused lens's bytes are not in the run dir
- **TC-20 (robustness)**: re-run preserve after the author filled `# Author Response` ⇒
  re-staged, no `source-diverged`
- **TC-21**: `security-review-classify` creates nothing in the task tree

### Non-Functional Test Cases
- **Performance (NFR1)**: no new subprocess on the hook path; asserted by review of the diff,
  and the hook suites' existing timing unchanged.
- **Security (NFR4)**: TC-5, TC-9, TC-16, TC-17, TC-19; hook stdout empty on every path (the
  existing table-driven assertion extended to new paths).
- **Usability (NFR2)**: new causes appear only in existing vocabularies and line shapes
  (TC-16 asserts the exact `refused (<cause>)` lines).
- **Reliability (NFR5)**: TC-2 and full `prove -r t/`; tests use the isolated-repo default and
  never reach the live scratch dir.

## Test Environment
### Setup Requirements
- Throwaway git repos per test (`run_hook` default), a scratch base under the test's temp dir,
  markers written via `begin_review_run`.
- Core Perl only; `PERL5OPT` from the settings env.

### Automation
- `prove -r t/` (bare). No CI; run locally at each step and at `g`.
- Fail-first evidence: each FR2–FR4 case run against the pre-step code and its failing output
  recorded in `g-testing-exec.md`.

## Validation Criteria
- [ ] TC-1…TC-21 passing
- [ ] Fail-first recorded for TC-3, TC-5…TC-21 (TC-1, TC-2, TC-4 exempt, reasons stated)
- [ ] `prove -r t/` green; `cwf-manage validate` OK
- [ ] AC2: this task's `f`/`g` changeset rounds classify and preserve with no evidence-free
      round and no laundered report
- [ ] FR5 retirements in `CHANGELOG.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass. TC-9b was added. Five cases are owner-accepted fail-first exemptions (by construction). See `g-testing-exec.md`.

## Lessons Learned
Where a guard only stops the new mechanism misfiring, mark it as a fail-first exemption in the plan itself, not after review.
