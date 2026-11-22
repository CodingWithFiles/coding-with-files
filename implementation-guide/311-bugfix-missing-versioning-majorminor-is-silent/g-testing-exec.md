# Missing versioning major_minor is silent - Testing Execution
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Review Anchor**: aeeeb627e0131984c69de863cfc70160c5b4a31b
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
All cases run under `prove -rQ t/` (2026-11-22, at f- commit aeeeb627 plus this file).

| Test ID | File | Status | Notes |
|---------|------|--------|-------|
| TC-1 | `t/validate-config.t` | PASS | |
| TC-2, TC-3, TC-3a | `t/security-review-changeset.t`, `t/review-report-preserve.t` | PASS | |
| TC-3h | `t/pretooluse-changeset-review-capture.t` | PASS | Includes the round-3 strict escape (U+61C, U+200B) |
| TC-4, TC-4a | `t/cwf-version-{next,bump,tag}.t`, `t/validate-config.t` | PASS | |
| TC-5, TC-5a | `t/cwf-version-seed.t` | PASS | Includes the round-3 `"versioning": null` case |
| TC-5c | `t/cwf-version-seed.t` | PASS | Unknown argument exits 1, not the planned 2 (c- D5; recorded in f-) |
| TC-5b, TC-U | `t/versioning.t`, `t/security-review-changeset.t` | PASS | |
| TC-7 | `t/security-review-changeset.t` | PASS | |
| TC-A | `t/cwf-apply-artefacts.t` | PASS | |
| TC-R | `t/cwf-project-template.t` | PASS | |

### Non-Functional Tests
- **Security (NFR4)**: planted-byte assertions in TC-1/3/3h/4/U pass; TC-7 pins the committed-config invariant.
- **Usability (NFR2)**: read the FR3 warning ("…cwf-project.json <phrase>; review exclusions, the review line cap and directory-structure.base-path use their defaults") and the seed lines. No "token", "latch" or "FR". PASS.
- **Reliability (NFR5)**: TC-5b and the `trunk_ref` refusal tests pass unchanged.
- **Maintainability (NFR3/AC6)**: re-ran the f- audit searches. Every remaining `read_config()` call is in `phase_setting`, `next_version`, `current_version`, `bump_to`, `tag_at` or `cwf-version-{bump,tag}`, all on versioning paths. No `eval { read_config() }`. PASS.
- **AC1a**: `CWF-PROJECT-SPEC.md:49-51` and `.cwf/docs/workflow/versioning-standard.md:45,66` state that `major_minor` is required, the `\A..\z` rule, and why. PASS.
- **Owner patch**: applied in f- (see f- Blockers).

## Test Failures

None.

## Coverage Report

No coverage tool is used. Every e- TC maps to a passing test above.

## Review: testing-exec

Run key: `19d4db8c46b3-1795361307`

### Security Review

**State**: no findings

Summary: the capture warn handler now escapes every non-printable-ASCII character itself, a null versioning block is seeded only under --fresh and never overwrites data, and both refreshed hashes and modes match the files

### Best-Practice Review

**State**: no findings

Summary: the strict ASCII escape in the review-capture warn handler and the seed now treating a null versioning block as absent follow the Perl regex, comment and test practices; the new tests cover the null and invisible-character edge cases

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See j-retrospective.md (Executive Summary, Variance Analysis).

## Lessons Learned
See j-retrospective.md (Key Learnings).
