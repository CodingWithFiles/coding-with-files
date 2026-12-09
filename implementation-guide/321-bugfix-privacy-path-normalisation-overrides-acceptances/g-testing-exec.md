# privacy path normalisation overrides acceptances - Testing Execution
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Review Anchor**: a8cf287513cc22f8d16f543ff0f13b3eb7414a1b
- **Reviewers launched**: best-practice,privacy,security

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
All in `t/cwf-source-home-form.t` (20 subtests, all pass) unless noted.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | writer→reader agreement: home, home itself, realpath of a symlinked home, non-ASCII, `file://` | PASS | |
| TC-2 | home glued to more name recorded as given | PASS | |
| TC-3 | dashed home, scp-style `host:` recorded as given | PASS | |
| TC-4 | `/` home: as given, exit 0, NOTE | PASS | |
| TC-5 | URL, outside path, relative, mid-string `~` unchanged | PASS | |
| TC-6 | non-UTF-8 source byte-for-byte | PASS | |
| TC-7 | `file://~/…`, `~/…`, `file://~` resolve, record and env | PASS | |
| TC-8 | six unresolvable forms stop with FR5, naming the origin | PASS | `~/x-~` became `~/x/-~` (f- round 1: `-~` counts only where the normaliser writes it) |
| TC-9 | empty, relative, `/` home stop with FR5 | PASS | |
| TC-10 | dash-led source refused before git | PASS | |
| TC-11 | ESC escaped in FR5 and `status` | PASS | |
| TC-12 | `private_locations` with `/` home warns, keeps repo/scratch; refusal details as before | PASS | |
| TC-13 | `t/report-preserve.t` unmodified | PASS | |
| TC-14 | fresh install records `file://~/upstream` | PASS | |
| TC-15 | `source-record` failing → as given, NOTE | PASS | |
| TC-16 | installer refuses `~/x`, `file://~/x`, `-x`, newline before cloning | PASS | |
| TC-17 | update from `file://~` record succeeds, record kept | PASS | |
| TC-18 | `COMMANDS.md` lists `source-record` | PASS (half) | CHANGELOG Notable is written at j- |

Added in f-'s review rounds, all PASS: second home recorded as given; old-release
fallback expands the record (not `CWF_SOURCE`), keeps it on an undecodable expansion
or an unknown home with a NOTE; the version writer refuses a newline, writes a CR.

### Non-Functional Tests
- Full suite `prove -rQ -j16 t/`: Files=194, Tests=4179, PASS.
- `cwf-manage validate`: OK.

### Size against plan
- **Expected size**: 125 (d-)
- **Measured size**: 256 production edit-lines (f-, 5149898..a8cf287)
- **Outcome**: over
- **Reason**: bought: three f- review rounds added the old-release fallback, the second-home guard, the shared `-~` and `~` rules and the version-writer refusal

## Test Failures
None at g-. In f-, `t/test-suite-io.t` caught direct `Encode`/in-memory `open` use in the
new test; fixed with `CWF::IO` helpers and a child process.

## Coverage Report
Every `source_form`, `resolve_home_form` and `source-record` branch is hit (e- target).

## Review: testing-exec

Run key: `08b2e1805be9-1796822940`

### Best-Practice Review

**State**: no findings

Summary: the carriage-return test now reads the version file back and checks the value is unchanged, so it asserts the outcome rather than only the absence of an error; nothing else in this round touches code

### Privacy Review

**State**: no findings

Summary: the testing-exec changeset adds only review summaries, a run key, repo-relative report paths and a synthetic carriage-return test value; nothing about the owner's machine, people or organisation

### Security Review

**State**: no findings

Summary: the testing-exec changes add a test that a carriage return written to the version file reads back unchanged, confirming it cannot split into a new key, plus review records in the wf file; no shell, env-var or injection surface is added

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
