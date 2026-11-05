# Upgrade CwF in place and migrate task docs to v2.2 - Testing Execution
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 2d2e085e1d62805e71726c79b95b16c13ab6e9ff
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
TC-1–TC-12 ran inside the subtasks, at the points e- names; their results are in
303.3's and 303.4's `g-testing-exec.md` (both Finished). TC-13 ran here, at `2d2e085e`.

| Test ID | Test Case | Status | Evidence |
|---------|-----------|--------|----------|
| TC-1–TC-3 | scratch scripts refuse each cause | PASS | 303.3 g- |
| TC-4–TC-7 | census, no open round, mechanical commits, FR5 list first | PASS | 303.3 g- |
| TC-8–TC-12 | exclusion, hand-edit order, FR7 records, format lines, FR8 | PASS | 303.4 g- |
| TC-13 | every task directory is v2.2 | PASS | census `top 2.2: 300`, `sub 2.2: 27`, `not 2.2: 0` (scratch `g-census.out`); validate OK; `prove -rQ t/` 171 files, 3547 tests, PASS (`f-prove-final.out`, same code as HEAD) |

### Non-Functional Tests
- **NFR2**: PASS; long owner steps went out as `! sh` scripts.
- **NFR3**: deviation, owner-decided: the migration script, glossary and `INSTALL.md`
  changed against c- D4 (recorded in `hand-changes.md`, see f-). Suite PASS.
- **NFR4**: settings diff from the baseline `0c9e808c` has no line naming the
  migration: PASS. sha256 violations at any commit: none. "Every `--write` was a
  prompt": **FAIL** for 303.4's run (a `--write` was classifier-approved). Fixed in f-
  Pass 2: a waived write now needs the owner to type `<tree> <n>` at a terminal,
  refuses with no tty, and re-checks HEAD, the tree and the record after the answer.
  `t/migrate-v21-to-v22.t` covers each; its 12 timed checks ran, none skipped
  (`f-pass2-prove.out`, `g-pass2-prove.out`). Accepted limit, owner decision: an agent
  that wraps the run in `script(1)` can answer it; the owner's merge is the check.
- **NFR5**: validate OK after every commit (f-, subtask g-); `t/migrate-v21-to-v22.t` PASS.
- **NFR1**: nothing slow enough to notice.
- **AC1**: every unexpected failure is in f- with its fix or BACKLOG entry.

## Test Failures

NFR4's prompt check, above: 303.4's write cannot be re-run. The gate that now stops
it is tested; the `script(1)` limit stays open by owner decision.

Pass 2 re-run at `e7c8961a`: validate OK; `prove -rQ t/` 171 files, 3547 tests, PASS.

## Coverage Report

No coverage tooling (c- D4). The f- fix to the `found:` trim has a red-then-green test
in `t/migrate-v21-to-v22.t`.

## Review: testing-exec

Run key: `46182627866a-1793479974`

### Security Review

**State**: no findings

Summary: the test helper now decodes the child's exit status with POSIX, so a signal-killed run fails instead of reading as success; the spawn stays list-form with paths passed through the environment, and the review-record edits add no injection text and no new owner-consent claim

### Best-Practice Review

**State**: no findings

Summary: both earlier Perl nits are fixed — the timed test helper now decodes the child status so a signal-killed run no longer reads as exit 0, and the timed change and answer-typing are now in block ifs instead of postfix unless conditions; nothing else diverges

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every test case passes; g- closed on the owner's waiver once 303.5 landed.

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

end-ambiguous bug; both g- Pass 2 rounds clean

```text
round 46182627866a-1793479974 digest-of-round 19edb18b4654
digest 2c9f3500ae16
```
