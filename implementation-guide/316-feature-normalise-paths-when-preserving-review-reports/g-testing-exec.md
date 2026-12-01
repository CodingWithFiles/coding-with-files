# Normalise paths when preserving review reports - Testing Execution
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 6e46691b4c81252ce5761291b180d636d0a4aa92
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

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Rewrite of every location and near miss (AC1) | every location replaced by its form; near misses unchanged; longest match and tie as planned; idempotent | `t/report-preserve.t` normalise subtests pass | PASS | The `<scratch>/` exception was removed in f- (fixed point with `\G`); the test now asserts the full rewrite, including twelve glued scratch parents |
| TC-2 | Integrity after the rewrite (AC2) | the flag records; the verdict is unchanged; an edited copy is refused | the Author Response line reads against the round's body bound; `verdict_detail` matches at every join; the one-byte edit is refused | PASS | The edit is refused `destination-exists` (f- deviation), not `source-diverged` |
| TC-3 | Both producers agree (AC3) | the re-run is accepted; locations are unchanged under another `HOME`/`TMPDIR`; divergence and raw copies are refused | all pass | PASS | Raw copies are refused `copy-not-normalised` (f- round 1, misalignment-1); a changed scratch report is still refused `source-diverged` |
| TC-4 | The docs say what is rewritten (AC4) | every "verbatim", "byte-exact" or "copied without being read" hit is qualified or about something else | `ReportPreserve.pm:62` and the glossary say "byte-exact after path normalisation"; `plan-review.md:793` is about the agent's context, `:939` about the read, `:245`/`:460` about delivery to a reviewer | PASS | The Not covered list is in the glossary's preserved-report entry, and `plan-review.md` links to it (f- round 1, improvements-2) |
| TC-5 | Undetermined locations refuse (AC4a) | refused `location-undetermined` with the cause named; nothing written; exit 3; a clean v2.1 round runs; a home of `/` warns once | unit refusals, the helper driver on v2.1 and v2.2, and the `/` home all pass | PASS | — |
| TC-6 | This task's own rounds (AC5) | no L1–L4 literal of this host in the f- or g- preserved reports | f-: a grep of all 14 reports in the three rounds finds no hit, and the reviewers' paths read `~/analysis/…` and `./.cwf/…`. g-: the round-1 report and this file find no hit | PASS | — |
| TC-7 | Full suite (AC6) | `prove -rQ t/` passes; count = baseline + new | 183 files, 3850 tests, PASS; baseline 3832 + 18 new subtests | PASS | The 18th subtest is f- round 2's glued-run case |

### Non-Functional Tests
- **Security**:
  - The join cases keep the verdict unchanged.
  - The fail-open paths are closed:
    - a raw copy and an Author Response naming a path refuse `copy-not-normalised`;
    - undetermined locations refuse;
    - an empty location list croaks;
    - a rewrite that does not settle dies.
  - Invalid UTF-8 passes through unchanged, and every form passes `record_free_text_ok`.
- **Reliability**:
  - An edited stub refuses only that lens, and the other lens is still reported.
  - `preserve_lens` refuses `[]`, a scalar and a hash ref.
- **Performance**: not tested, as planned.

### Size against plan
- **Expected size**: 120 (d-)
- **Measured size**: 497 production edit-lines (f-, 4d6fc08..6e46691)
- **Outcome**: over
- **Reason**: estimate: d- counted the code only. The window also holds:
  - the owner-requested redaction of shipped docs (`tmp-paths.md`, `worktree-process.md`);
  - the doc and POD rewrites for the new causes;
  - three review rounds of fixes.

## Test Failures
None in the final runs. During f-, one helper test assumed a one-byte copy edit refuses
`source-diverged`. It refuses `destination-exists`, as it already did before this task, so
the assertion was corrected.

## Coverage Report
Every refusal path in e-'s coverage targets has a passing case. The only exception is the
`/` home's L1/L2 rewrite: it is checked by the `private_locations` result, not by a rewrite.

## Review: testing-exec

Run key: `cf2d4cf1b5a4-1796081262`

### Security Review

**State**: no findings

Summary: the testing-exec change only renames one test description and records the round in the workflow file; no command, input handling or private host path is introduced

### Best-Practice Review

**State**: no findings

Summary: the test asserting an unsettled path rewrite is now named as a die, matching the module's plain-die-for-own-invariant choice; the testing results record is consistent with the change

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- TC-1 to TC-7 pass. `cwf-manage validate` is OK.
- AC5 holds on the f- and g- rounds.
- **g- round 1**: security found nothing. best-practice had one finding (a test name still
  said "croaks"), applied by renaming it.

## Lessons Learned
*To be captured during retrospective*
