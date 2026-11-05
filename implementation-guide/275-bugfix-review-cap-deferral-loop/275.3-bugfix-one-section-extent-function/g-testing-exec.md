# One section-extent function - Testing Execution
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.2
- **Review Anchor**: 6ad072b4ec87b7e4ab2a53c812af60f9168b8912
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

Run at `6ad072b4` (f- checkpoint, code as `8ca68b61`): `prove -r t/` 113 files,
2236 tests, PASS; `cwf-manage validate` OK; `backlog-manager validate --all`
clean. The R/G baseline evidence for each case is recorded per step in `f-`,
against the extracted `f0d513aa` tree.

### Functional Tests

| Cases | Where | Status | Notes |
|---|---|---|---|
| TC-1, TC-3–TC-6 | `t/markdownparser.t` | PASS | fixture corpus, `heading_of` edges, extents, refusal, `$open_idx` |
| TC-2 | git history | PASS | fixtures `95e72cc2` is an ancestor of reader change `3c099129` |
| TC-7, TC-8 | scratch D9 harness | PASS | f- S2, S4, S8: 0 non-heading matches; only difference class is fenced `#` lines in the structural map |
| TC-9, TC-10 | `t/contextinheritance.t`, `t/task-reference-template-version.t` | PASS | |
| TC-11 | `t/cwf-markdown-reader.t` | PASS | no assertion edited; one line of the exec helper changed to take `exe` for the S3 load-path probe |
| TC-12, TC-13 | `t/cwf-markdown-reader.t`, `t/lib/reader-inc-probe` | PASS | |
| TC-14 | `t/task-state.t` | PASS | |
| TC-15–TC-21 | `t/fence-converged-sites.t`, `t/checkpoint-anchor.t` | PASS | |
| TC-22 | `t/checkpoint-anchor.t`, `t/cwf-record-code-review-disposition.t`, `t/security-review-changeset.t` | PASS | |
| TC-23–TC-32 | `t/review-round-headings.t` | PASS | plus the round-1 same-level cases and the round-2 `undecidable-heading` refusal |
| TC-33, TC-34 | inspection | PASS | f- S7: 42 census hits, all classified; one new roster row (`context-manager.d/version`) |
| TC-35 | `git grep` of the seven deleted names under `.cwf`, `t` | PASS | two hits, both history in the audit doc (`cwf-markdown-reader.md:68`, `:377`) |
| TC-36–TC-47 | `t/backlog-structure.t`, `t/backlog-manager.t`, backlog-tree tests | PASS | |
| TC-48 | scratch `correct-entry-files.pl` | PASS | f- S7b: every invariant held |
| TC-49 | `t/backlog-roundtrip-live.t`, `validate --all` | PASS | the one CHANGELOG-003 that surfaced (Task 138) stopped the step and was repaired by owner decision |
| TC-50 | backlog-tree tests | PASS | |

### Non-Functional Tests
- **NFR1**: f- S8 — reader 1.26×, structural map 1.22× (≤ 2.0). The review-fix
  commits after S8 touch neither path.
- **NFR2/NFR4**: the refusal cases assert class and path, and `ZZTITLEMARK`
  never in stderr — PASS in the suite.
- **NFR3**: `git grep` for `^#{2,4}` / `^## ` section ends under `.cwf/lib` and
  `.cwf/scripts`: one hit, a comment in `Common.pm:1155`. No `section_extent` sub.
- **NFR5**: the unreadable-file tests pass unedited; suite green and validate OK
  at every exec commit (f- table).

## Test Failures

None.

## Coverage Report

Every AC in b- has at least one case above. No test disabled, skipped beyond the
root-only chmod pattern, or marked TODO.

## Review: testing-exec

### Security Review

**State**: no findings

Pass 3: changeset anchored at `6ad072b4`, 6 files, 269 lines (27 production):
the `a13ef27b` fixes plus the f- and g- records. Reports not preserved: `no
findings` has nothing to preserve. The first classify ran before the
best-practice capture landed (`missing`); re-run after its completion, both
classified `no findings`. Security noted, as process and not a finding, that
f-'s waiver rests on manual reviews whose reports were not captured.

### Best-Practice Review

**State**: no findings

## Pass 3 Results

Re-verified at `f1bca887` after the round-3 fixes in `a13ef27b`
(`undecidable-heading` message covering both causes, level1-in-block refusal
test, redundant call dropped, constant/POD formatting): `prove -r t/` 113 files,
2236 tests, PASS; `cwf-manage validate` OK. TC-23–TC-32 now also cover the
level1-in-block refusal class and message. No failures.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-50 all PASS across three passes; final re-verification at `f1bca887` and again
after the out-of-band test commit `b950f1bf`: 113 files, 2236 tests, PASS;
`cwf-manage validate` OK. No failures at any point.

## Lessons Learned
`security-review-classify` run before a reviewer's `SubagentStop` capture lands reports
`missing: <lens>`, which reads identically to a reviewer that never ran. Waiting for the
completion notification before classifying is the whole fix, and it costs a turn each
time it is forgotten.
