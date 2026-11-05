# The 223 residue and the two live defects - Testing Execution
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.2
- **Review Anchor**: feb6983080d464abfb0d968d7c5cb3122d360788
- **Reviewers launched**: security,best-practice

## Goal
Execute [e-testing-plan.md](e-testing-plan.md)'s 24 cases and four NFRs.

## Run
`prove -r t/`: **110 files, 2190 tests, PASS**. `cwf-manage validate`: **OK**.

**Regression-first**: the new test files were run against a `git archive be711925 .cwf` tree in
scratch (method in [f-](f-implementation-exec.md#commits)). TC-1, TC-9, TC-14 and TC-20 each fail
there.

**Two planned cases were missing at the end of `f-` and were added here**: TC-12's unreadable
(chmod 0) artefact, and TC-18's symlinked scratch base. Both pass. Both are additions to
`t/` that `e-` already specified, not plan changes.

## Test Results

### Functional Tests

| TC | Where | Status | Notes |
|---|---|---|---|
| 1 | baseline run of `Over cap: a real over-cap run…` | PASS (fails at `be711925`) | a one-off demonstration; a committed test cannot assert the old `no` |
| 2 | `review-report-preserve.t` `Over cap: a real over-cap run reads yes…` | PASS | produced by the real helper in-test |
| 3 | same subtest, cap record stripped | PASS | `unknown (no-record)` |
| 4 | `security-review-changeset.t` TC-223-5 | PASS | `breach yes`, no `# breach` record |
| 5 | TC-CAP1c | PASS | exactly one record, `breach no` |
| 6 | value set, `duplicated, never first-wins` | PASS | |
| 7 | fixture legend line in every case; `a record after the terminator is ignored` | PASS | |
| 8 | `non-ASCII digits`, `trailing junk`, `no terminator` | PASS | the record sits last before the terminator, where an unchomped `\z` would fail |
| 9 | `another round's artefact` | PASS (fails at `be711925`: read `no`) | |
| 10 | `a marker with no rev cannot name a round` (existing) | PASS, **deviation** | `unknown (no-rev)` cannot be reached: the helper refuses such a marker at `:227` before preserving (see `f-` S2) |
| 11 | `no, but a breach record`; `recorded yes` | PASS | |
| 12 | `absent`, dangling symlink, symlink to a valid artefact, chmod 0 | PASS | chmod 0 added in `g-`; skipped under root |
| 13 | `the plan family reads n/a` | PASS | |
| 14 | TC-31a | PASS (fails at `be711925`) | |
| 15 | TC-31c | PASS (fails at `be711925`) | |
| 16 | TC-31d | PASS | exit 0, empty stdout and stderr, nothing created |
| 17 | TC-31a (nothing in the repo), TC-31 (this checkout's log unchanged) | PASS | |
| 18 | TC-31a (absent base created), TC-31d (not a directory), TC-31d2 (symlink) | PASS | TC-31d2 added in `g-` |
| 19 | TC-31e | PASS (fails at `be711925`) | newline only; the scrub class is `[\x00-\x1f\x7f]`, so other control bytes go the same way |
| 20 | `security-review-classify.t` TC28 re-cased | PASS (fails at `be711925`) | |
| 21 | same | PASS | re-cased with a comment recording why |
| 22 | inspection; `f-` S5 table | PASS | both inverted passages keep their conclusions; `doc_pathspec`, `extra_sweep` and the window-optional rule are present; `extra_sweep`'s reason is at the line |
| 23 | generated output | PASS | the implementation-exec artefact carries `# cap production 439 cap 2000 breach no` and the legend line; the five preserved reports for that round read `Over cap: no` via the new reader |
| 24 | grep | PASS | no record-type count in the producer, `security-review.md` or the glossary; the example block carries the cap record |

### Non-Functional Tests
- **NFR-1**: no timing asserted, per plan.
- **NFR-2**: `validate` OK at each of the four commits in `f-`, with the manifest refreshed in each.
- **NFR-3**: `git diff be711925 -- .cwf/lib/CWF/Common.pm` is empty.
- **NFR-4**: no test disabled or marked TODO. The one new skip is the existing root-only
  chmod-0 guard pattern.

## Test Failures
None.

## Coverage Report
Every row of `c-` D2's table has a case, apart from `no-rev`, which is unreachable (TC-10).
Both destinations have an availability case and a failed-write case (TC-31b/c for the first;
TC-31a/d/d2 for the second).

## Review: testing-exec

### Security Review

**State**: findings

Summary: TC-31d2 asserts only that one named log file is absent from the symlink target, so a write of any other file through the symlink would still pass

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/testing-exec/feb6983080d4-1789568036/security.md`

### Best-Practice Review

**State**: findings

Summary: TC-31d2 checks less than its neighbour TC-31d (symlink kept, stdout and stderr empty, nothing in the repo); the new `chmod 0 … or die` carries no message or errno

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.2-bugfix-one-section-extent-function-and-the-223-residue/changeset-reviews/testing-exec/feb6983080d4-1789568036/best-practice.md`

**Both lenses agree on TC-31d2**, and the fix is test-only: assert TC-31d's full silence plus an
empty target and an intact symlink. **Not applied**, pending the owner's review, like the `f-`
findings. The security lens also asked about the parent `f-` moving from Finished to In
Progress: that is parent 275's file, deliberately left uncommitted and outside this subtask.

Classified after both completion notifications, not after the hand-backs: 2 of 2 captured on
the first run.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 24 cases and four NFRs pass. Two missing cases were added in this phase.

## Lessons Learned
A "nothing written" assertion must check the whole target directory, not one file name. Both
lenses found that TC-31d2 checked only one.
