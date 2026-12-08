# review capture survives slow and lost rounds - Testing Execution
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: 7e741ea1ccbab68efd71540de6169f52a9046ed8
- **Reviewers launched**: security,best-practice,privacy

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

### Functional Tests
All in the full suite at `7e741ea1` plus this phase (`prove -rQ -j16 t/`: 192 files, 4016
tests, PASS).

| Test ID | Where | Status |
|---|---|---|
| TC-1, TC-2 (FR1, FR2 a–b) | `t/pretooluse-changeset-review-capture.t`, Task 318 section | PASS |
| TC-3–TC-7 (FR2 c–d, FR3, FR4) | `t/v22-rounds.t` 318 FR3/FR4 subtests | PASS |
| TC-8 (FR5) | `t/artefacthelpers.t` 318 FR5 | PASS |
| TC-9 (FR6) | `t/v22-rounds.t` 318 FR6 (both) | PASS |
| TC-10 (FR7) | `t/checkpoint-anchor.t` 318 FR7 and cutover | PASS |
| TC-11 (FR8) | `t/security-review-changeset.t` 318 FR8 | PASS |
| TC-12 (FR9) | `t/v22-rounds.t` 318 FR9 | PASS |
| TC-13 (FR10) | `t/security-review-classify.t` 318 FR10 | PASS |
| TC-14 (FR11) | `t/checkpoint-anchor.t`, `t/checkpoint-commit-attribution.t` 318 FR11 | PASS |
| TC-15 (locks) | `t/io-flock.t`, `t/taskstack.t` | PASS |
| TC-16 (run folders) | `t/review-runs.t` (not `t/report-preserve.t`; f- deviation) | PASS |
| TC-17 (boundary) | `t/artefacthelpers.t` 318 subtests | PASS |
| TC-18 (FR14) | items 1–2 `t/common.t`, `t/run-marker-contract.t` TC-34; items 3–4 `t/artefacthelpers.t` (marker symlink replaced and logged); items 5–6 `t/io.t` | PASS |

**AC1 (baseline).** The 16 changed test files, run per subtest (`prove -v`) against
`e38e82e3`'s code with today's `t/`:
- Every 318 subtest that runs there fails: FR1, FR2, FR6, FR7, FR10, FR11 (both), FR14
  item 5, the ledger lock append, `read_run_marker(path =>)`. The rest never run, because
  their file dies loading the new code at the first one (`io-flock`, `review-runs`,
  `artefacthelpers` from its 318 block, `run-marker-contract` retention, `v22-rounds` FR9
  on, `checkpoint-anchor` cutover): they cannot pass at the baseline.
- Pinning, passing at the baseline as e- planned: `t/security-review-changeset.t` 318 FR8;
  FR14 items 1–2 (`t/common.t` bounded reader, `t/run-marker-contract.t` TC-34); the
  shared write-failure TC-5 in `t/pretooluse-changeset-review-capture.t`.
- Other baseline failures: `pretooluse` TC-HB-13, whose expected cause 318 renamed
  (`foreign-run` → `late-unplaceable`); `pretooluse` TC-11 and `common.t`'s capture-record
  subtest, not traced further; `security-review-changeset` TC-VALIDATE, an integrity check
  over the mixed tree.
- `subagentstop-changeset-review-capture`, `taskstack` and `test-suite-io` pass there:
  their changes pin behaviour (TaskStack on the new lock primitive) or the exemption list.

### Non-Functional Tests
- **NFR1, NFR5 bounds**: `t/artefacthelpers.t` 318 AC3 (many seeded rounds stay under
  every bound). PASS.
- **NFR4**: the forged-marker, join-limit, forged/future ledger and write-failure (TC-5)
  tests pass unmodified or as added. PASS.
- **NFR2**: refusal messages asserted by the FR3/FR9/FR10/FR11 subtests. PASS.
- **NFR3**: the single-clock test in `t/pretooluse-changeset-review-capture.t`. PASS.
- **AC3 history check**: every phase file of Tasks 310–317 (133) judged by
  `closure_refusal` with each commit's own library **and its own probe helper**: identical
  at `68ce35fd` and the head (59 closable, 42 limit-needs-owner, 32 round-end-unusable).
  A first run that spawned today's probe helper from the old library differed on 32
  files; that was the probe's grammar, not a verdict change, and is not the comparison.
  The probe answers `tree-absent` for 310's and 317's `f-` (checked by hand): the rounds'
  end trees are not in the object store, at either commit alike.

### Size against plan
- **Expected size**: 1100 (d-)
- **Measured size**: 2180 production edit-lines (f-, 09255a1..7e741ea)
- **Outcome**: over
- **Reason**: bought: four review rounds hardened the held-report listing, the refresh and
  the lock replacement.

## Test Failures

None.

## Coverage Report

Every FR and NFR has a named test above, except FR12, FR13 and FR15, which the AC5 check
settles. NFR5's removal logging: removal at retention is logged and asserted
(`t/review-runs.t`, the sweep subtest); a refresh's removal of a taken report has no
log-line test. Every refusal cause the task added is asserted.
AC5: the D9 docs were checked against the discard paths in all four f- rounds (security
review: no findings in rounds 3 and 4); FR14 settled per item; the eleven folded entries
are retired under 318 with their evidence; `backlog-manager validate --all` clean;
`cwf-manage validate` OK.

## Review: testing-exec

Run key: `a0975fe5cbe3-1796718550`

### Security Review

**State**: no findings

Summary: the testing-exec changeset only edits the phase record (test-name fix, baseline and coverage wording, review summaries); it adds no code, spawn, path handling, environment use or instruction-shaped text

### Best-Practice Review

**State**: findings

Summary: the test record says a refresh's removal of a held report has no logging test but gives no decision, though the refresh prints a taken-in line the tests already assert and never says the file was removed, so whether every held-report removal is logged stays unsettled

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/changeset-reviews/testing-exec/a0975fe5cbe3-1796718550/best-practice.md`

### Privacy Review

**State**: no findings

Summary: the testing-exec changeset names no people, hosts, accounts, private services or internal URLs, and holds no copied local tool output; its paths are repo-relative, and it otherwise holds test names, commit hashes and review summaries

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All TCs pass; AC1 per subtest, AC3 equal, suite 4016 PASS.

## Lessons Learned
Record only what a run showed; round 1 caught overclaims.
