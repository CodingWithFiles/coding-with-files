# Stop review-block writes double-encoding wf files - Testing Execution
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Review Anchor**: 1506ce5f3704103b5e92bdf12499088d75283d06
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
All in `t/v22-rounds.t` unless noted; Perl 5.38.2.

| Test ID | Case | Status | Notes |
|---------|------|--------|-------|
| TC-1 | AC1: non-ASCII survives a round | PASS | failed first on the unfixed code (body double-encoded, no `Summary:`), recorded in f- |
| TC-2 | FR1 line ends (CRLF; no Status, no final newline) | PASS | |
| TC-3 | AC2: five-lens round, four bad reports | PASS | U+FDD0's bytes fail the strict report decode, so that lens is refused by FR3; TC-4 covers it under FR4 |
| TC-4 | AC2: all 11 code points, direct | PASS | |
| TC-5 | AC3: `\xFF` appended before preserve | PASS | exit 3, `block-unwritable`, file byte-identical |
| TC-6 | AC3: empty, invalid, symlink, direct | PASS | each names the file; targets unchanged |
| TC-7 | existing round subtests | PASS | |
| TC-8 | 303 trees, validate, bound lines | PASS | grep lists no file (f-'s three round blocks included); validate OK; the only hash lines changed are the `script-hashes.json` entries, four not three (see below) |
| TC-9 | `prove -rQ t/` | PASS | 164 files, 3447 tests |

Added in f- beyond the plan (the owner folded security-1 in): nine mask cases in
`v22-rounds.t` (visible non-ASCII masked; U+202E, U+200B, U+0085, tab and invalid
UTF-8 not masked; qualifier strict form masked, tab and variation selector not). All
pass.

### Non-Functional Tests
- **Security**: TC-3, TC-4, TC-6 and the mask cases pass; validate OK.
- **Usability**: TC-5 and TC-6 name the file.
- **Reliability**: one bad report loses only its summary (TC-3); a bad wf file stops
  before any write (TC-5, TC-6).

## Test Failures
None.

## Coverage Report
Every changed branch has a case: the strict read (valid, empty, invalid, symlink), the
report decode (valid, invalid), `record_free_text_ok` (clean, each class), and the
mask (masked, each refusal, qualifier).

**Deviation from TC-8's wording**: four hashes changed, not three. The fold-in edited
`.cwf/docs/skills/security-review.md` (the qualifier contract), and its entry was
refreshed with it.

## Review: testing-exec

Run key: `f402a97ddcef-1792046258`

### Security Review

**State**: no findings

Summary: a rename-only change: the shared summary and qualifier check keeps the same fail-closed body under a new name, no caller of the old name remains, and the two refreshed module hashes match the files on disk

### Best-Practice Review

**State**: no findings

Summary: renaming the shared summary check to record_free_text_ok and importing it by name follows the Perl sources' snake_case, underscore-for-private and export-only-what-callers-name practices; no old name remains, and the refused characters are tested through the writer and the mask

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
