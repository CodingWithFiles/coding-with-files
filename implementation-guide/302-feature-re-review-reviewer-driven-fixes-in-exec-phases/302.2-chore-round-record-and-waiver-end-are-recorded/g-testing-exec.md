# Round record and waiver end are recorded - Testing Execution
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.2
- **Review Anchor**: 1c5fdb3a1bd1d80fe167885b7c51bdfdbf7a4ef1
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
`prove -rQ t/` at `1c5fdb3a`: 157 files, 3270 tests, **PASS** (317 s).

### Functional Tests
Every planned case has named subtests (`TC-2.<n>` in the test names) in `t/task-state.t`,
`t/run-marker-contract.t`, `t/review-report-preserve.t`,
`t/cwf-record-code-review-disposition.t`, `t/plan-mechanical-check.t` and `t/closure-gate.t`.

| Test ID | Case | Status | Notes |
|---------|------|--------|-------|
| TC-2.1–2.3 | round written, staged, verified; lens states; uncorroborated end refused | PASS | |
| TC-2.4–2.6 | transplant/edit refused; `round_record_of_wf` reasons; Run key accessor | PASS | + `wf-unreadable`, `state-undecidable`, unlaunched-lens `lens-mismatch` (review rounds) |
| TC-2.7, 2.9, 2.10 | waiver `end … kind waived`; `--from-changeset` refusals; pre-design waiver parses | PASS | + other-task artefact, non-tree end, `<no end>`, halt/defer with suffix `<malformed>` |
| TC-2.8 | no automatic waiver on degraded paths | PASS | one run-and-scan test (deviation, f- Step 6) |
| TC-2.11 | golden digests unchanged | PASS | |
| TC-2.12–2.13 | amended D-E mask equalities and negatives | PASS | negatives widened in rounds 1–4 (record lines, dispositions, qualifiers, U+017F, strict shapes) |
| TC-2.14 | `masked=` for `implementation` only; plan round; `design` not recorded | PASS | |
| TC-2.15, 2.19–2.21 | enumeration order/reasons, fail-closed, size cap, unknown family | PASS | |
| TC-2.16–2.18 | tally excludes round; lens refused ⇒ no round; re-run / diverged / untrusted | PASS | `stage-unverified` half of 2.16 not exercisable (f- Step 5) |
| TC-2.22–2.24 | step↔letter table; marker `masked`; context-record reader | PASS | 2.24 now drives `context_records_of` |

Plan note: `e-` names `window_record_of`; it became `context_records_of` in review round 1.

### Non-Functional Tests
- Security / reliability: covered by the cases above.
- System (live exit): this subtask's `f-` names its round through `Run key:` and
  `round_record_of_wf` verified it after each of the four rounds (final run
  `eb2b5a359c9e-1791647491`).

## Test Failures
None in the full run. Known flake (pre-existing, backlogged): TC-CONFIGCAP5 in
`t/security-review-changeset.t` fails when a random anchor sha contains `abc`.

## Coverage Report
No coverage tool; coverage is by case — every `e-` case and every reader reason has a test.

## Pass 2 Results
Re-run after f- Pass 2 (`f0dcc6c2`, `2fe78f13`, `f6b81fc0`). Window `1c5fdb3a`..worktree, 61 files, 3114 lines.
`prove -rQ t/` at `79e1742f`: 157 files, 3284 tests, **PASS** (320 s).
Pass 1's round (`1c5fdb3a1bd1-1791649628`, both `no findings`) stays on disk as audit trail.

Findings (advisory; owner decides):
- **security**: a `best-practice:no-applicable` skip is recorded on the model's word; nothing checks the resolver's zero count. Safe while best-practice is advisory; matters once 302.3's `mark` set credits skipped lenses.
- **best-practice 1**: `review-report-preserve --help` prints the full POD (`-verbose 2`), maintainer rationale included.
- **best-practice 2**: `cwf-record-reviewers` keeps its hand-rolled parser and a duplicated usage string beside the `Getopt::Long` preserve helper.

Pass 2's findings were fixed in `f-` Pass 3; its round (`1c5fdb3a1bd1-1791659054`) stays on disk as audit trail.

## Pass 3 Results
This pass re-runs `g-` after `f-` Pass 3 (`4c8e07dc` … `32009aa9`). The window is `1c5fdb3a` to the worktree: 51 files and 1,356 production lines, which is under the cap. It covers `32009aa9`, which `f-` left unreviewed.

`prove -rQ t/` at `32009aa9`: 157 files, 3285 tests, **PASS**. Nothing but wf files has changed since.

Security reports `no findings`. Best-practice reports three advisory, low-severity findings, which were not applied:
1. `cwf-record-reviewers` has no `--help`, although its sibling helper does.
2. `window_prefix_text` does not check its named-argument keys. The old `sprintf` code had the same exposure.
3. The test `run()` changes its behaviour on a mutable `$HELPER`.


## Review: testing-exec

Run key: `1c5fdb3a1bd1-1791714900`

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/testing-exec/1c5fdb3a1bd1-1791714900/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective (owner review first)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All `e-` cases pass. The full suite was green at `1c5fdb3a` (Pass 1), at `79e1742f` (Pass 2) and at `32009aa9` (Pass 3), and the live system check holds.

This phase's latest round, Pass 3, has a verifying `round` file. Security found nothing. Best-practice raised three low-severity findings, all advisory and none applied.

## Lessons Learned
`g-` re-reviewing from the `f-` anchor covered the unreviewed final fix `32009aa9` without a separate round.
