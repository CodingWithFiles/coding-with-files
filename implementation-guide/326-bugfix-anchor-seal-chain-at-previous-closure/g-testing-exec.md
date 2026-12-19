# Anchor seal chain at previous closure - Testing Execution
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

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

### Functional Tests
`prove -rQ -j16 t/` with f-'s round-3 `locate` fix in the tree (committed here as g-
work, on the owner's choice, so this phase's review covers it): 192 files, 3893 tests,
PASS.

| Test ID | Where | Status |
|---------|-------|--------|
| TC-1 | `t/seal-start.t` (seen failing before Step 3, f-) | PASS |
| TC-2, TC-3, TC-4 | `t/phase-set-history.t`, `t/seal-start.t` | PASS |
| TC-5, TC-6, TC-7, TC-8 | `t/seal-start.t`, `t/checkpoints-branch-manager.t` | PASS |
| TC-9 to TC-12 | `t/seal-start.t` | PASS |
| TC-13, TC-14 | `t/workflow-manager-control.t`, existing seal tests unchanged | PASS |
| TC-15, TC-16 | `t/seal-start.t` | PASS |
| TC-17 | TrustFiles deny on `cwf-seal waive … start` (blocked live in this task) | PASS |
| TC-18 | `t/checkpoints-branch-manager.t` | PASS |
| TC-19 | glossary `seal`, `review window`, `code-review waiver` checked; no new entry | PASS |
| TC-20 | `t/v22-rounds.t` | PASS |
| Round-3 fix | `t/seal-start.t`: bogus `.git` file, git that cannot run, unenterable dir | PASS |

System, on this repository: `checkpoints-branch-manager verify 325` and `verify 324`
verified, matching the Step 1 spike; `verify 319` refuses ("its checkpoints branch has
no seal (made before seals)"), as a pre-seal task should. This branch's derived start is
`5d9a9720` (f- Step 7).

### Non-Functional Tests
- **NFR1**: `verify 325` 0.30s; `control` for g- 0.80s; f- measured derivation 0.43s and
  `closure(f)` 0.47s. Within 2× of the pre-change gates.
- **NFR3**: 441 net code lines against the 150 cap (f-), plus about 10 for the round-3
  fix. The owner accepted the overrun.
- **NFR4**: signing cases in `t/seal.t` (an unsigned start confirmation refuses under
  `cwf.reviewSigning=required`); crafted squash subjects `Task 1;x` and `Task ../1`
  refuse in `t/seal-start.t`. PASS.
- **NFR2, NFR5**: asserted in each refusing case.

### Size against plan
- **Expected size**: 260 (d-)
- **Measured size**: -
- **Outcome**: no comparison: measurement failed: anchor missing

`cwf-exec-size` has no anchor for this task (the Baseline Commit line is no longer the
start); the NFR3 count above is the measurement.

### Review round 1 (`fdcf6c295a63-1797638112`, seal `5a0fe891`)
Privacy: no findings. Security 1 (important) and best-practice 1 (minor), one cause:
`_git_entry_above` walked the path as a string, so a relative path never ended and a
symlinked one could miss a `.git` git finds. Both applied: it resolves the path with
`abs_path` (failing closed when it cannot) and walks with `dirname` to the fixed point.
New tests: a symlinked, a relative and an unresolvable path. `t/seal*.t` pass.

## Test Failures
None.

## Coverage Report
Every `Refusal` kind and every `start_of` rule and `verify_squash` step has a passing
and a refusing case (e- targets).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned cases pass; f-'s round-3 fix carried and reviewed here.

## Lessons Learned
When every change is already in sealed work commits, the checkpoint commit has nothing to commit and fails; g- had no closing commit of its own, so `cwf-active-hours` reads g- as unmeasured.
