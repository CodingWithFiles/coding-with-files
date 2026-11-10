# Assess re-review limit and finding relevance - Testing Execution
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Review Anchor**: 51e7b4d66e825b86be8bd705f2bf75c636b8ac9b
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
| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 to TC-27 | `analysis/t/` (13 files) | PASS | `prove -rQ t/` in `analysis/`: 147 tests, including the f- and g- review rounds' added cases (`t/12-audit.t` new); after the g- review fixes the audit re-run on the real transcripts is byte-identical |
| Repo suite | `prove -rQ t/` at the root, unchanged | PASS | 171 files, 3562 tests |

### Non-Functional Tests
- **Reproducibility (AC8)**: `derive-and-replay --final` and `--markdown`, run into a
  scratch directory from the committed data, are byte-identical to the committed
  `analysis/data/`, `report-tables.md` included. Every `report.md` count is a cell of
  `report-tables.md`, or is marked `†` as a sum over the named table's rows.
- **Security (NFR4)**: `07-security.t` passes over every script; the judge tool audit
  (`analysis/data/judge-tool-audit.tsv`) is clean over all 130 judge batches.
- **Reliability (NFR5)**: TC-2, TC-3, TC-8, TC-16 and TC-17 pass, and so does the
  audit's fail-closed case set.

### Acceptance Validation
| AC | Evidence | Result |
|----|----------|--------|
| AC1 | `analysis/inventory.md`: sources with coverage and gaps, eras E1–E4 each tied to a task and date, the straddle count (1) | PASS |
| AC2 | f- Steps 1, 3a and 5: scope before census, the two-pass rules before the draw, `pass2.tsv` committed before any Pass 2 grade; the derive's join refuses a graded key outside the drawn set | PASS |
| AC3 | `bore-out.tsv`: 137 Waived/Re-review decisions, the agreement rate with 55 `not found`, and each `undeterminable` with its cause; all 162 records are in `decisions.tsv` | PASS |
| AC4 | grades are rubric v2, checked per row by the derive; packets hold no round, run key or disposition (TC-14); rates carry intervals or `insufficient` | PASS |
| AC5 | `replay.tsv` and `report.md` Q1/FR8: the rule, its open-security behaviour, its inversion conditions and the count-rule equivalence | PASS |
| AC6 | `eras.tsv` (effort `n/a`: no data) and `cost.tsv` | PASS |
| AC7 | `report.md`: each of the four questions has its answer, evidence, confidence and gaps | PASS |
| AC8 | the byte-identical re-derive above | PASS |
| AC9 | `handcheck.tsv`; `spotcheck.tsv` (first and fresh samples, with the revision recorded in f- Step 6); `owner-corrections.tsv`; the exit-3 events in f- Step 4 with the owner's answer | PASS, with the escape triage and blame failing validation twice, as reported |
| AC10 | scope: `git diff --name-only -z 71898e1b..HEAD` holds only task-directory paths (0 outside); refs: see below; no sibling project E or transcript write tool used (f- Notes); every scrub run clean (f- Scrub runs) | PASS (owner exception) |

**Ref check (AC10).** `list-refs` against `analysis/data/refs-start.tsv`: no ref changed
or removed. 6 were added, all `refs/cwf/304/<run-key>` round records written by this
task's own review rounds:
- the d- re-plan rounds: `2daac5f3313f-1794058619`, `1c4a3f98d970-1794059349`,
  `8ed5012f875c-1794060097`;
- the f- rounds: `ee68d99862a4-1794231482`, `09058cde636d-1794327863`,
  `3d5560fedefb-1794328545`.

The owner accepted them as a recorded exception (2026-11-10).

## Test Failures

None.

## Coverage Report

Every TC in `e-testing-plan.md` is present in `analysis/t/`. The f- review rounds added
cases for each behaviour change they made.

## Review: testing-exec

Run key: `24292d1c5cf5-1794341280`

### Security Review

**State**: findings

Summary: the judge Bash listing's hide-character class now catches controls and bidi marks but still passes zero-width and Unicode tag characters unescaped and unflagged, so hidden text can ride in a listed command; reuse the repo's existing invisible-character class

Report: `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/changeset-reviews/testing-exec/24292d1c5cf5-1794341280/security.md`

### Best-Practice Review

**State**: no findings

Summary: last round's two findings are fixed: the judge Bash listing's hide-character class now uses the Unicode control and bidi-control properties, so it covers the Arabic letter mark, and tests now cover bidi, Arabic-mark and line-separator commands and the shared name pattern

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).

## Review: Owner Choice (Waived)

**State**: waived

Owner waived at the round limit: the one fix reuses CWF::Common invisible-character constants; 147 tests pass, audit re-run byte-identical.

```text
round 24292d1c5cf5-1794341280 digest-of-round 8f46169f1c06
superseded re-review
digest 4df2f36261c2
```
