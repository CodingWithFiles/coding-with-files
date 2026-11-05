# free text quoting and backlog manager roundtrip - Testing Execution
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.2
- **Review Anchor**: d352fcdf7cf675abdf823bf80874340071471a6a
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Review Fixes Applied First
The f- exec review (`changeset-reviews/implementation-exec/493d81457f0d-1791206155/`)
was dispositioned in f-. Its fixes were applied here, so this phase's reviewers see
them:
- **Security 1**: `read_free_text_file` accepts a file only when it sits directly in
  a `task-<num>` leaf of the scratch parent. The leaf gets the same owner/no-go-w
  check as the base and parent (new TC-R15). The parent's run markers, ledger and
  capture records are no longer readable or deletable through it.
- **Exit codes**:
  - `classify_exit_code` matches only the prefix `die_path` writes, so quoted
    BACKLOG text containing `path:` no longer flips the exit to 2;
  - content refusals (one line, control characters, UTF-8, empty, oversize) exit 1,
    and location refusals exit 2. New subtest: "exit codes".
- **One line producer**: `_lines_of` is now `split /^/`, used by
  `_check_and_split`, `_file_lines_and_fence` and the canonical check.
- **Smaller fixes**:
  - bare `return` in place of `return undef`, and `grep { defined }` dropped;
  - `printable` in all three unlink warnings;
  - a stale comment fixed.
- **Tests**: `$FREE_TEXT_PROBE` and `scratch_leaf` moved into `CWFTest::Fixtures`;
  the four test files use them.
- **Docs**:
  - `cwf-new-subtask` now orders the steps mkdir → Write → create;
  - both new-task skills drop "pass `--description` raw", and Step 5 is folded into
    Step 3;
  - the backlog skill describes `--exact-title` correctly;
  - retrospective §8.1 is the one hand Edit (then validate, then normalise), and §8.3
    writes `identified-in.txt` for each item.
- Hashes refreshed for the 6 hash-tracked files these fixes touched. `fix-security`:
  0 repaired. `cwf-manage validate`: OK.

## Test Results

### Functional Tests
| Test ID | Test Case | Status | Where |
|---------|-----------|--------|-------|
| TC-R1–R14 | Shared reader: success, `0`, line rules, empty, missing, outside scratch, symlinks, levels, umask 022, non-regular, oversize, invalid UTF-8 | PASS | `t/common-read-free-text-file.t` |
| TC-R15 | Only directly in a task leaf; leaf level-checked (review fix) | PASS | same |
| TC-C1–C5 | `--description-file` literal, exclusive, one line, kept on failure, usage | PASS | `t/template-copier-description-file.t` |
| TC-K1–K5 | `--message-file` literal, early resolution leaves nothing half-closed, exclusive, unlink not tied to validate, usage | PASS | `t/checkpoint-commit-message-file.t` |
| TC-G1 | `git commit -F <path> && rm -f <path>` literal | PASS | same |
| TC-B1–B5 | `--<key>-file` forms literal; unknown key, both forms, wrong subcommand refused; `--help` reads nothing | PASS | `t/backlog-manager.t` |
| TC-B6 | Task 140 reversed: outside scratch refused, scratch accepted and removed | PASS | same |
| TC-B7–B8 | FR5 accept branch canonical; D7 refusals name the field or body line, file unchanged | PASS | same |
| TC-B9–B13 | GLOBAL-003 at the line; normalise repairs, other entries untouched; "edit line N" when not normalisable; parse error gates; mutators refuse | PASS | same |
| TC-B14–B17 | FR8: heading-tree body untouched; legacy converts with exact counts and byte sizes; per-entry count; intro reported apart | PASS | same |
| TC-B18–B20 | Missing final newline visible; ESC escaped; usage lists the file forms | PASS | same |
| exit codes | Content refusal 1; missing file 2; quoted `path:` stays 1 (review fix) | PASS | same |
| TC-A1 | `validate_read_path_allowlist` gone; `grep` in `.cwf/` and `t/` empty | PASS | `t/artefacthelpers.t` + grep |
| TC-S1 | FR3 search re-run: 10 hits, all in the kept classes recorded in f- Step 1 | PASS | — |
| TC-S2 | No `'\''` escaping instruction left in skills or docs | PASS | — |
| TC-S3 | `list-form`/`array element` only in Perl `system LIST` prose | PASS | — |
| TC-S4 | `cwf-manage validate` OK | PASS | — |
| Regression | `prove -r t/`: 156 files, 3186 tests; `t/backlog-roundtrip-live.t` unchanged | PASS | — |

### Non-Functional Tests
| NFR | Check | Result |
|-----|-------|--------|
| NFR1 | `time backlog-manager validate` on the live files | 0.12 s (< 1 s; baseline 0.17 s) |
| NFR2 | Every refusal names the file and line, or the flag, and the repair | TC-R6/R10, TC-B8/B9/B11/B12 PASS |
| NFR4 | Bounded source, no follow, owner, size, encoding, escaping | TC-R7–R15, TC-B6, TC-B19 PASS |
| NFR5 | No silent content change; live files unchanged | TC-B8/B13/B14 PASS; `normalise --dry-run` "already canonical" for both; `git diff --stat BACKLOG.md CHANGELOG.md` empty |

## Test Failures
None.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/testing-exec/d352fcdf7cf6-1791206975/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/changeset-reviews/testing-exec/d352fcdf7cf6-1791206975/best-practice.md`

### Disposition
Every finding was applied after the round; the Author Response in each report has the
detail.
- `scratch_leaf` refuses the CwF checkout.
- Content and location refusals are told apart by a classifier beside the reader,
  anchored to a reason that comes before any path. It has a test for every content
  branch and one for a path named after a reason.
- `mkdir` results are checked in TC-R15.
- One task-number `qr//`.

These are small edits on reviewed code, and no reviewer has seen them. The
retrospective records that.

## Coverage Report
Every refusal branch of `read_free_text_file` has an asserting test, as does every FR
acceptance criterion in e-testing-plan.md. The Task 140 subtests were rewritten to the
new behaviour, not deleted.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Every planned case passes.
- After the g- review fixes: `prove -r t/` 156 files, 3187 tests, PASS;
  `cwf-manage validate` OK; the live BACKLOG/CHANGELOG are canonical and unchanged.

## Lessons Learned
- Classifying errors by matching message text that embeds a caller-supplied path is
  fragile in both directions; anchor on a reason placed before any path.
