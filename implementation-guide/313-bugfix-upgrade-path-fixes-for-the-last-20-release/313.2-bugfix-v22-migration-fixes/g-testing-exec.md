# v2.2 migration fixes - Testing Execution
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Review Anchor**: 7858456e18a81ef8f2f12e65a042b7dc0f69aa94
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
`prove -v t/migrate-v21-to-v22.t t/io.t`: 332 assertions, all pass, none
skipped (`$HAVE_PTY` and `$PTY_EOF` true; not run as root, so the mode-000
cases ran).

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | Waiver confirmation under script(1): prompt on the terminal, not in piped stdout; stdin not a terminal; end of input; wrong answer; changes during the wait; a Cyrillic look-alike name and a name with a quote each refused before the prompt | PASS | no-controlling-terminal covered in `t/io.t` (setsid child) |
| TC-2 | `_read_line`, scalar-context croak, `no-terminal` | PASS | |
| TC-3 | Stopped run at another commit: no record at HEAD, HEAD holds a record; created-file listing; unrelated file not listed; no command printed | PASS | HEAD-unreadable branch untested (fixture cost) |
| TC-4 | Committed stopped run: revert message, nothing written | PASS | |
| TC-5 | Report after the judgement commit: unchanged, byte-identical, then `--write` with no restore; missing / undecodable / mode-000 working copy (both modes); changed plan rewritten with commit advice; unreadable committed record refused | PASS | |
| TC-6 | Reseal keeps lens detail, three forms | PASS | |

Revert check (f-): every new case fails against the original script.

### Non-Functional Tests
- **Security**: hostile tree name (ESC, U+202E, U+061C) prints escaped; U+061C
  escaped by `display`; look-alike name refused at the prompt.
- **Usability**: no printed command or `\` continuation (asserted in TC-3).
- **Regression**: `prove -rQ t/` PASS; `cwf-manage validate` OK.

### Size against plan
- **Expected size**: 150 (d-)
- **Measured size**: 259 production edit-lines (f-, a649df1..7858456)
- **Outcome**: over
- **Reason**: bought: four review rounds' fixes (unreadable record in both modes, the confirmation-name clamp, the stopped-run listing guard, round-trip record comparison)

## Test Failures
None.

## Coverage Report
By AC mapping (e-): every AC has a passing case. Untested: the stopped-run
remedy when HEAD's record is unreadable, and a git failure while listing a
stopped run's created files.

## Review: testing-exec

Run key: `a4e9716f78da-1795816828`

### Security Review

**State**: no findings

Summary: the refusal test only gains per-case labels in its assertion names; the quoted tree name still reaches rename and the script only as a path, never a shell, and script(1) gets just the repo and script paths through quoted variables

### Best-Practice Review

**State**: no findings

Summary: the refusal test's two cases now give every assertion a distinct plain-ASCII label prefix, matching the file's other loops, so a failure names the case that broke; nothing else in the change departs from the Perl or table-driven testing practice

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned cases pass; two branches untested, named above.

## Lessons Learned
*To be captured during retrospective*
