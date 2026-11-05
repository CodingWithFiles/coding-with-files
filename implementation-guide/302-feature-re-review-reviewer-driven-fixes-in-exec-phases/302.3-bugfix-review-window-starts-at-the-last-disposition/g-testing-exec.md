# Review window starts at the last disposition - Testing Execution
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.2
- **Review Anchor**: 86082742813aefb8de0de20194b86149838c0e35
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

All results below come from commands run this phase, at the f- checkpoint `86082742`.

### Functional Tests

`prove -Q t/latest-end.t t/security-review-changeset.t t/cwf-record-code-review-disposition.t
t/checkpoints-branch-manager.t t/review-runs-unaccounted.t`: 5 files, 202 tests, PASS. The full
`prove -rQ t/` was PASS on the f- checkpoint's tree (last f- run, 287-line summary, `Result:
PASS`).

| Test ID | Where | Status |
|---|---|---|
| TC-3.1, 3.10 | `security-review-changeset.t` "re-entering after a terminal round" | PASS |
| TC-3.2–3.8, 3.11 | `latest-end.t` | PASS |
| TC-3.4 | `security-review-changeset.t` waiver tip; waiver with `reason` | PASS |
| TC-3.6, 3.9, 3.12 | `security-review-changeset.t` | PASS |
| TC-L1 | exit codes pinned; three probe declines | PASS |
| TC-L2 | `cwf-record-code-review-disposition.t` every route ± checkpoint | PASS |
| TC-L3 | same file, waiver reason | PASS |
| TC-L4, TC-L5 | `checkpoints-branch-manager.t` | PASS |
| TC-L6 | `review-runs-unaccounted.t`, and the guard's report | PASS |
| TC-L7 | `grep`: the anchor is in all three SKILL.md files (1 each); `session-hygiene.md:153` heading, `:154` "Advisory." | PASS |
| D-B (f- review) | untracked, edited-after-staging, `assume-unchanged`, named round, `error` report owed | PASS |

**One-off real-tree check** (`review_runs_unaccounted`, scratch script, output verbatim):
- 302.1: 1 entry, `changeset-reviews/testing-exec skip`: expected (only `skip`).
- 302.2: 0 entries: expected.
- 302.3: 0 entries: all five f- rounds are named (prose for rounds 1–4, `Run key:` for 5).

### Live exit (`d-` Step 8, `a-` criterion)
- f- rounds 2–5 were each narrowed by step 0 from the previous round's end: 645, 334, 306 and
  295 lines against round 1's 2,479.
- This g- changeset: `# anchor 2ce68c9be6e1 step 0 credited`, `# credited 2ce68c9be6e1
  reviewed from task 302.3 phase f 32 files 1089 lines`: 252 lines reviewed. PASS.
- The retrospective's `checkpoints-branch-manager create` over this directory is the other half
  of Step 8; it runs at `j-`.

### Non-Functional Tests
- **Performance**: `latest_end` reads no field of a later letter's record (TC-3.11).
- **Security**: no-echo (TC-L2), diff-body `# credited` ignored (TC-L3), fail-closed guard rows
  and `printable` escaping (TC-L5/L6); f- review rounds 4 and 5 security `no findings`.
- **Reliability**: every decline is named, and an unreadable level is reported (TC-L6).

### Review round

Narrowed by step 0 (252 lines). Security `no findings`. Best-practice `findings`, one: the
owed-set comment named the wrong preserve change as the safe one (the residual false credit is
preserve starting to keep `no findings` reports). Applied after the round, comment only, in the
producer and in `f-`'s Round 5 note; no behaviour change.


## Review: testing-exec

Run key: `2ce68c9be6e1-1791724705`

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/changeset-reviews/testing-exec/2ce68c9be6e1-1791724705/best-practice.md`

## Test Failures

None.

## Coverage Report

Every parent TC-3.x and `e-` TC-L1–L7 case has a test; each decline token has a positive twin
(TC-3.8).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned tests PASS; live exit PASS (252 lines, credited from f-).

## Lessons Learned
The real-tree `review_runs_unaccounted` check is a cheap way to prove the naming rule on history.
