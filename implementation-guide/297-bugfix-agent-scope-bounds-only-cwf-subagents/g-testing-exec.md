# agent-scope bounds only cwf subagents - Testing Execution
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.2
- **Review Anchor**: 6a1ffe7d69180d38610a6803ce99d750964df234
- **Reviewers launched**: best-practice,security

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

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | non-CwF types (`general-purpose`, `Explore`, `Plan`, `my-agent`) | abstain | abstain | PASS | AC8 1–4 |
| TC-2 | edge identities | malformed/decorated abstain; case variant deny (amended at f-) | `plugin:cwf-x`, `cwf-`, `"cwf-x\n"`, `cwf-has space` abstain; `CWF-plan-reviewer-security` **deny** | PASS (amended) | f- review response: the prefix is case-insensitive, so the case variant is now bounded |
| TC-3 | main agent | abstain | abstain | PASS | AC8 11 |
| TC-4 | `cwf-plan-reviewer-security` | deny | deny | PASS | same state and command, so each abstain is gate 1's |
| TC-5 | existing in-scope subtests | unchanged | all pass | PASS | |
| TC-6 | compose fixtures reach the plugin | pass; red when reverted | pass; `t/tool-check-compose.t:233` set back to `general-purpose` fails "a subagent call outside the allowlist is denied" (got abstain) | PASS | reverted via `git checkout` |
| TC-7 | shipped agents in scope, allowlisted tools | 10 agents pass; `Agent`/`Task` fail | 10 pass; `cwf-plan-reviewer-security` `tools:` + `Agent` → "not allowlisted: Agent"; + `Task` → "not allowlisted: Task" | PASS | real agent file edited and reverted via Edit (Bash cannot write `.claude/agents` in the sandbox); sha256 and 0400 confirmed restored. No fixture route: the test reads only the manifest-verified paths in the real tree, which is the property under test. An interrupted run would leave a sha256 violation for `validate` to catch |
| TC-8 | dispatched = shipped, both ways | pass; both red directions | pass; (a) `security-review.md:601` → `general-purpose`: "dispatched, not shipped: general-purpose"; (b) the Improvements row removed from `plan-review.md`: "shipped, not dispatched: cwf-plan-reviewer-improvements" | PASS | both reverted; `git status` clean; validate OK |
| TC-9 | stale-claim grep | none stale | hits: `tool-check-rules.md:442` (the new, correct text); "every subagent's hand-back" in `tool-check-rules.md:416`, `stop-hooks-framework.md:127`, `security-review.md:649`, `ReviewCapture.pm:263` and both capture hooks (review-capture, out of scope); "no exemption set" in `PerlConventions.pm` (unrelated); "(bounded at <n> bytes)" in the plan-reviewer agents (unrelated). A wider sweep found nothing stale | PASS | |
| TC-10 | trade-off recorded | present | § Safety posture, "What the narrow scope trades away": the exposure, the residual controls (harness permissions, other plugins), and the dispatch-free invariant pinned by the test | PASS | read |
| TC-11 | BACKLOG amended, validate | clean | amended in place, inheritance notes kept; `backlog-manager validate --all` clean | PASS | CHANGELOG at j- |

### Non-Functional Tests
- **Security**: TC-2/7/8 cover the forgery direction, malformed identities and the dispatch
  escape. The pre-verdict `incomplete` deny is untouched; the load-failure tests in
  `t/pretooluse-bash-tool-check-compose.t` pass unmodified.
- **Integrity**: `cwf-manage validate` OK, with no sha256 or permission violation.
- **Regression**: `prove -r t/`: 153 files, 3130 tests, PASS (re-run after the f- review fixes).

## Test Failures

None. Every red check failed only while the deliberate edit was in place.

## Coverage Report

Every b- AC maps to a TC above. No line-coverage tooling (core-Perl only).

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/changeset-reviews/testing-exec/6a1ffe7d6918-1791188495/best-practice.md`

Response: 1 (TC-2's Expected column was stale): applied. 2 (TC-7 edited a live agent
definition): not taken as a change; the reason is recorded in the TC-7 row. The red check
needs the real verified roster, so a copy would test something else.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-11 pass. The red checks for TC-6/7/8 were each observed, then reverted. `prove -r t/`
PASS (3130). `cwf-manage validate` OK.

## Lessons Learned
Red checks belong in the plan with their revert step; all three were observed and reverted cleanly.
