# release polish adopter friction - Testing Execution
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.2
- **Review Anchor**: b7bca511a5f3b18506c57eee040e01a6de4ead07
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
Run with `prove -v` on the ten owning files at `b7bca511`.

| Test ID | Test Case | Where | Status | Notes |
|---------|-----------|-------|--------|-------|
| TC-A1 | valid attribution is the sole final paragraph | checkpoint-commit-attribution.t | PASS | |
| TC-A1b | `…[1m]` and `name@date` ids accepted | same | PASS | added at f review |
| TC-A2 | option before positionals, `=` and spaced | same | PASS | |
| TC-A3 | 13 refusals exit 1; Status, stack, HEAD unchanged | same | PASS | |
| TC-A4 | `- bullet` why-text stays positional | same | PASS | |
| TC-A5 | `--` ends options | same | PASS | |
| TC-A6 | wrap cases (a)–(g), incl. trailer forgery | same | PASS | |
| TC-A7 | no `Co-Authored-By:` or model-named trailer shipped | same | PASS | AC1 grep |
| TC-A8 | `LC_ALL=C`: no double encode, character wrap | same | PASS | added at f review |
| TC-A9 | `POSIXLY_CORRECT` keeps option after positionals | same | PASS | added at f review |
| TC-T1 | no pool template ships a verdict token | status-terminality.t | PASS | |
| TC-R1 | shared rules carry the no-file section | reviewer-report-contract.t | PASS | inside TC-C2 |
| TC-E1 | wide string refused, nothing left behind | artefacthelpers.t | PASS | |
| TC-E2/E3 | octets and ASCII written exactly | same | PASS | |
| TC-E4/E5 | `atomic_write_json` UTF-8; ASCII byte-identical | same | PASS | |
| TC-E6 | best-practice-resolve non-ASCII | best-practice-resolve.t | PASS | |
| TC-E7 | plan-mechanical-check non-ASCII regression | plan-mechanical-check.t | PASS | TC-R12 |
| TC-U1b | settings-merge raw UTF-8 and `—` round trip | cwf-claude-settings-merge.t | PASS | added at f review |
| TC-S1–S4 | `status_percent` undef vs 0; MIN never rises | task-state.t | PASS | |
| TC-17 | no recognised status gives undef, no shim | same | PASS | |
| TC-S5 | `status_to_percent` gone | workflowfiles.t, `git grep` | PASS | grep empty |
| TC-S6 | configured 0% and terminal status draw no warning | status-aggregator-walker.t | PASS | |
| TC-S7 | aggregator output unchanged for recognised statuses | same (TC-1) | PASS | |

### Non-Functional Tests
- **Security:** TC-A3, TC-A6g and TC-E1 pass. `git diff 879ae074 -- .claude/agents
  .claude/settings.json` is empty: no `tools:` or allow change.
- **Smoke test on real output:** this task's own phase-f commit (`b7bca511`) was made by
  the new helper. Its body wraps at 72 and it ends `Co-developed-by: Claude Opus 5.5
  claude-opus-5-5` as the sole final paragraph.
- **Whole suite:** `prove -r t/` green after the last code change (151 files, 3092
  tests). `cwf-manage validate` OK.

## Test Failures

None. The red runs before each fix are recorded in `f-implementation-exec.md`. TC-A1b,
A8, A9 and U1b were added with their review fixes. U1b was seen red first. A1b, A8 and A9
were checked by mutation after the testing-exec review asked for it: with the `@[]` id
characters, the `@ARGV` decode and `permute` each reverted in the helper, all three went
red and the other seven stayed green. The helper was restored from `b7bca511`, at its
recorded mode, and `cwf-manage validate` was OK.

## Review: testing-exec

### Security Review

**State**: no findings

The harness neutralised one instruction-shaped pattern (`settings-json`) in the report.
It is the reviewer's quotation of the `git diff … .claude/settings.json` check, not a
directive.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/294-bugfix-release-polish-adopter-friction/changeset-reviews/testing-exec/b7bca511a5f3-1791123015/best-practice.md`

## Coverage Report

Every FR has at least one TC above. No coverage tool is used in this repo.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Committed `a4109869`; all TCs pass, mutation check on A1b, A8, A9 done.

## Lessons Learned
Writing a test expectation by hand (TC-A6c column count) produced a false red; derive expected wraps from a constructed input.
