# pre-release clean-up and version bump - Testing Execution
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Review Anchor**: 4ccb0979302e949fc856410b5e55c2e9f5ede9e2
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

Run on the task branch at `4ccb0979` (f- checkpoint), against baseline `967db700`.
The checks are in the scratch script `tc.sh`.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 (AC1) | CHANGELOG headings | 313/311/310 equal FR1; diff only those lines | the three headings equal FR1; the diff is those three lines only | PASS | 314's heading is checked at j- |
| TC-2 (AC2) | "next minor" with AC2 exclusions | every line also at `967db700` and exempt | 15 lines now (27 at base); `comm -23` now-vs-base is empty; all 15 are on FR2's exempt list | PASS | every FR2 file has `v2.1`; `v2.0.314` is in the six full-form sites only |
| TC-3 (AC3) | README example | `v2.0` / `v2.0.313` | `"major_minor": "v2.0"`, `"last_released": "v2.0.313"` | PASS | |
| TC-4 (AC4) | backlog entries | 306 alias title kept; body names v2.1 and v2.0.314; FR4b listed | `list --all-items` shows both titles; BACKLOG.md:11394 names v2.1 / `v2.0.314`; FR4b body names `resolve_task_title_from_dir` | PASS | |
| TC-5 (AC6) | retitle re-run | file unchanged | `backlog-manager` reports "already reads that way (no change)"; `cmp` equal | PASS | |

### Non-Functional Tests
- **Security (NFR4, AC5)**: the manifest diff against `967db700` changes 9 `sha256`
  lines and nothing else (no path or permission line); `cwf-manage validate` OK. The
  pre-edit validate and per-file `git log` results are in f- Step 1. PASS.
- **Reliability (NFR5)**: `prove -rQ t/` on `4ccb0979`: Files=183, Tests=3832,
  Result: PASS.
- **Usability (NFR2)**: the `cwf-manage` message is one sentence, still containing
  "(reported, not a violation)"; `git diff --numstat` shows 1/1 for each of the six
  help sites. PASS.
- **Version (AC5, FR5)**: checked at j-, after `cwf-version-bump`.

### Size against plan
- **Expected size**: 14 (d-)
- **Measured size**: 92 production edit-lines (f-, 10d5d26..4ccb097)
- **Outcome**: over
- **Reason**: estimate: d- counted the 14 planned edit sites, not edit-lines. The
  measure also counts the manifest, CHANGELOG, README and BACKLOG lines and the
  rewraps that spread one wording change over several lines. Nothing beyond the
  plan was built.

## Test Failures

None in the gate run. One earlier `prove` started during f- (before the review
rounds) failed in `cwf-manage-update-end-to-end.t`, `install-bash-read-tree.t` and
`install-bash-reinstall.t`. Those tests install from a copy of the live working
tree, and the f- fix rounds edited `glossary.md` and `security-review.md` while it
ran. The installed copy then failed its own manifest (`fix-security: UNFIXABLE`, a
sha256 mismatch between file and manifest, captured mid-edit). The run on the
settled `4ccb0979` passes; the mismatch was transient, not a defect.

## Coverage Report

No code behaviour changed; coverage is one check per acceptance criterion (TC-1 to
TC-5) plus the existing suite.

## Review: testing-exec

Run key: `47d8bb3eba81-1795872825`

### Security Review

**State**: no findings

Summary: test-results record and review-status update only; validate passes now, no manifest, mode or code change, and the deleted dotfiles are empty sandbox placeholders captured in the credited snapshot, not tracked in HEAD

### Best-Practice Review

**State**: no findings

Summary: the testing record names its baseline, gives expected and observed results for every acceptance criterion, and explains the one transient suite failure (tests copied the working tree mid-edit) with a clean gate run behind it; nothing diverges from the cited sources

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
