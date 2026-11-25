# Exec size checked against stated trade-offs - Testing Execution
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: b9d6854d721d8d08c1bc904687b29568afad2363
- **Reviewers launched**: security,best-practice

## Goal
Run e-'s cases against f-'s `--measure`, `cwf-exec-size` and the g-/j- slots.

## Test Results

### Functional Tests
`prove -rQ t/`: 180 files, 3793 tests, PASS. `t/exec-size.t` has 10 subtests;
`t/security-review-changeset.t` and `-adapters.t` pass unedited.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | whole-window count, cap basis | PASS | 15 over two rounds; `vendor/` and task markdown left out |
| TC-2 | read-only, over the cap | PASS | index bytes, `git status`, `refs/cwf/`, scratch unchanged |
| TC-3 | anchor checks | PASS | `-`-leading anchor gives `anchor missing` (f- deviation) |
| TC-4 | `--measure` usage | PASS | |
| TC-5 | outcomes at 1.5× | PASS | 10 → within, 9 → over, 0 → over; reason slot only on over |
| TC-6 | d- tokens | PASS | reason text never copied |
| TC-7 | f- closed in a commit | PASS | plus TC-7b: a decoy `GIT_DIR` is ignored |
| TC-8 | helper error via stub | PASS | stub stderr never shown |
| TC-9 | every outcome exits 0 | PASS | asserted in TC-3, TC-5 to TC-8 |
| TC-10 | bad input not echoed; `--help` | PASS | |
| TC-11 | templates and doc links | PASS | g- slot after Non-Functional Tests; j- Overrides last under Variance Analysis; Step 6a linked once |

### Non-Functional Tests
- **NFR1**: PASS. Timed on a synthetic fixture, since no older task's f- window is
  reachable after its squash: an f- of 20 rounds totalling exactly 2000 production
  edit-lines. `--measure` printed `measured 2000` in 0.095 s, and `cwf-exec-size` took
  0.163 s. On this task's own f- window (455 lines), 0.14 s and 0.19 s.
- **NFR2**: the block is three or four lines (TC-5).
- **NFR3**: 1.5 appears once in `testing-execution.md`; the helper names the ratio and
  cites the doc.
- **NFR4**: TC-3, TC-6, TC-10; `cwf-manage validate` OK after the hash refresh.

### Size against plan
<!-- See `testing-execution.md`, "Size against plan". -->
- **Expected size**: 400 (d-)
- **Measured size**: 455 production edit-lines (f-, 6d9d2b8..b9d6854)
- **Outcome**: within

## Test Failures
None.

## Review: testing-exec

Run key: `98a9f6e31ce0-1795613003`

### Security Review

**State**: no findings

Summary: the diff only edits the task's testing-exec record (reviewer list, a re-timed performance result, two review summaries and a report path); it adds no code, commands, environment handling or injectable text

### Best-Practice Review

**State**: no findings

Summary: last round's point applied: the 5-second performance check is now timed at the full 2000-line size the requirement sets, using a synthetic fixture, and the record says why it departs from the planned method

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All cases pass; suite 180 files / 3793 tests. Size against plan: 455 against 400, within.

## Lessons Learned
Measure an NFR under its stated condition first time.
