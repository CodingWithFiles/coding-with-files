# Review block write keeps the wf file's UTF-8 - Testing Execution
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Review Anchor**: 0127d3ca23b1af5eb71f6caf7785980d559c0c2b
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
Run on `7ddd2718` (303.1.1–303.1.4 fast-forwarded, plus 303.1's f-), 2026-10-18. The
unit and integration cases live in the suite; the sub-subtask's own g- ran each against
its commits, and this run checks them together.

### Functional Tests

| Test ID | Delivered by | Evidence on this branch | Status |
|---------|--------------|-------------------------|--------|
| TC-1 AC1 UTF-8 kept | 303.1.1 | `t/v22-rounds.t` in the suite | PASS |
| TC-2 AC4b summary refused | 303.1.1 | `t/v22-rounds.t` in the suite | PASS |
| TC-3 empty file croaks | 303.1.1 | `t/v22-rounds.t` in the suite | PASS |
| TC-4 AC9/AC8 repair | 303.1.1 | `git grep` for `â€”`/`â€“`/`Â§` under 303: one hit, a 303.1 b- robustness report quoting the double-encoded form on purpose; `cwf-manage validate` OK (sealed records and digests verify) | PASS |
| TC-5 AC2 round trip | 303.1.2 | `t/io.t`, all three FR5 environments | PASS |
| TC-6 AC3 channels | 303.1.2 | `t/io.t` and the hook tests, three environments | PASS |
| TC-7 AC4/4a/5b git | 303.1.2 | `t/capture-git-migration.t`, `t/security-review-changeset.t` | PASS |
| TC-8 AC5/5a refusal | 303.1.2 | `t/migrate-v21-to-v22.t`, `t/v22-rounds.t` | PASS |
| TC-9 AC6 hooks deny | 303.1.2 | `t/pretooluse-planning-write-guard.t`, `t/planning-guard.t`, `t/pretooluse-changeset-review-capture.t` | PASS |
| TC-10 AC8 protections | 303.1.2 | `t/atomic-write-fchmod.t`, `t/apply-artefacts-read-failures.t`, `t/cwf-apply-artefacts.t` | PASS |
| TC-11 AC7 boundary rules | 303.1.3, 303.1.4 | `t/validate-perl-conventions.t`, `t/test-suite-io.t` (now over `t/` too) | PASS |
| TC-12 AC10 rule retired | 303.1.3 | `git grep -i PERL5OPT` over `.cwf/docs`, `.claude/skills`, `.claude/rules`: the `cwf-init` relay of the settings-merge warning and a reader note, neither a rule; `git grep check_perl5opt` over `.cwf .claude t`: none | PASS |

### Suite under the FR5 environments
| Environment | Files | Tests | Wall | Result |
|-------------|-------|-------|------|--------|
| `PERL5OPT=-CDSLA` | 169 | 3524 | 431 s | PASS |
| `PERL5OPT` unset | 169 | 3524 | 427 s | PASS |
| `PERL5OPT` unset, `LC_ALL=C` | 169 | 3524 | 416 s | PASS |

### Non-Functional Tests
- **NFR1 performance**: 416–431 s per run now. No wall time was recorded before 303.1.1,
  so the >10% comparison cannot be made; the suite also grew (303.1.4 added
  `t/test-suite-io.t`, TC-16 and more), so a raw comparison would not isolate the change.
- **NFR4 security**: TC-2, TC-9, TC-11 pass; `cwf-manage validate` OK.
- **NFR2 usability**: TC-8 and TC-11 assert the file, channel or line in the message.
- **NFR5 reliability**: TC-8 passes.
- **`pod_usage` on the oldest `Pod::Text`**: run on perl 5.38 only (303.1.2 f-);
  5.20–5.36 not available here.

## Test Failures

None.

## Coverage Report

No coverage tool (core-only Perl). Every AC maps to a case above.

## Review: testing-exec

Run key: `ec0b1c501991-1792337486`

### Security Review

**State**: no findings

Summary: wf-file updates only (test results, finished status, owner waiver of an over-cap window whose sub-subtasks each carry their own security reviews); no code or command surface

### Best-Practice Review

**State**: no findings

Summary: the testing record matches Perl testing practice: every planned case has evidence, all three environment runs passed, and the missing coverage tool and missing performance baseline are both stated openly

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-12 pass; the suite passes in all three FR5 environments; NFR1 has no baseline.

## Lessons Learned
The "TC-16" in the NFR1 note is 303.1.3's case, not this file's; left as written,
since an edit after the review round blocks closure.
