# cwf-manage update upgrade fixes - Testing Execution
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Review Anchor**: 59ee36c14160cc58771e7b0ca78350054b5c8445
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
Run on the f- checkpoint (59ee36c1); g- changes no code.

| Test ID | Test Case | Where | Status | Notes |
|---------|-----------|-------|--------|-------|
| TC-1 | clean-tree filter (AC1) | `t/cwf-manage-check-clean-tree.t` | PASS | runtime files pass; each other dirt refuses by name |
| TC-2 | kept files survive (AC2) | `t/install-bash-read-tree.t`, `t/cwf-manage-update-end-to-end.t` | PASS | both methods; resume; no copy in `$TMPDIR`, the git objects or the repo |
| TC-3 | release ships a kept path (AC3) | `t/cwf-manage-update-end-to-end.t`, `t/kept-paths.t` | PASS | exit 5, sentinel absent; resume keeps the marker and prints the restore |
| TC-4 | created kept file named (AC4) | `t/cwf-manage-update-end-to-end.t`, `t/cwf-manage-update-steps.t` | PASS | one `rm` line, run; non-ASCII and quote names go to "by hand" |
| TC-5 | remaining steps (AC5) | `t/cwf-manage-update-steps.t` | PASS | INSTALL.md order and names; step 7 cases; no late `CWF/` load; a decoy in the release lib dir never runs |
| TC-6 | owner-only laydown (AC6) | `t/install-bash-read-tree.t`, `t/cwf-laydown-prepare.t` | PASS | modes checked after the full install (f- deviation) |
| TC-7 | restore lines (AC7) | `t/cwf-manage-update-steps.t`, `t/cwf-manage-update-end-to-end.t` | PASS | run by the shell-free runner (f- deviation); check line empty |
| TC-8 | `cwf-laydown-prepare` | `t/cwf-laydown-prepare.t` | PASS | the false-valued-exception case is an ordinary failure (f- deviation); escaped error output |
| TC-9 | index save and restore | `t/install-bash-read-tree.t` | PASS | stop-and-resume; failing `update-index` dies |
| TC-10 | marker record (D7) | `t/cwf-manage-update-steps.t` | PASS | each bad shape refused |

Added in f- review: an installer exit 5 after the tree changed is an ordinary laydown
failure with the re-run advice and the marker kept (`t/cwf-manage-update-end-to-end.t`).

### Non-Functional Tests
- **Security**: TC-3, TC-5's `%INC` and decoy cases, literal pathspecs, the quoting
  fallback and escaped error output: PASS.
- **Usability (AC8)**: every printed command is one line with no `\`: PASS.
- **Drift**: checked by hand once — editing the restore line in `INSTALL.md` makes
  `t/cwf-manage-update-steps.t` fail ("same four lines"); restored, it passes.
- **Reliability**: stop-and-resume, failing `update-index`, broken tree: PASS.
- **Performance**: not tested, as planned.

### Size against plan
- **Expected size**: -
- **Measured size**: -
- **Outcome**: no comparison: d- not an integer

## Test Failures
None.

## Coverage Report
No coverage tool; every AC1–AC9 maps to a passing case above. AC10: `prove -rQ t/`
Files=183, Tests=3827, Result: PASS; `cwf-manage validate` OK.

## Review: testing-exec

Run key: `2a70ffe119f1-1795782756`

### Security Review

**State**: no findings

Summary: cwf-manage now escapes the resume-marker path and its read error before printing, with file actions unchanged; the leftover raw error and ref text cannot carry terminal escapes; recorded hash and mode match the file

### Best-Practice Review

**State**: no findings

Summary: every message in cwf-manage that prints the resume-marker path now escapes it; escaping message by message instead of in the error printer is justified because one message carries a deliberate line break

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All ten planned cases and the added exit-5 case pass on the f- checkpoint; the full
suite and validate are green. The f- deviations (no false-valued-exception injection,
modes after the full install, the shell-free runner) are recorded there.


## Lessons Learned
No defects found; the drift test was checked by hand to fail when its source changes.
