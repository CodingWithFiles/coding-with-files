# Closure gate bypassed without checkpoint commit - Testing Execution
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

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

The code tested is 172d042a: f-'s code plus the six fixes of its last review round, made here
because f- closed at the round limit. Each fix to the commit check was preceded by a test
that failed.

### Functional Tests

| Test ID | Test Case | Where | Status |
|---------|-----------|-------|--------|
| TC-1 to TC-3 | the closure judgement at a commit | `t/seal-closure.t` | PASS |
| TC-4 to TC-8 | the closed reading, and `control` | `t/phase-closed.t`, `t/workflow-manager-control.t`, `t/commit-closure.t` | PASS |
| TC-9 | the reproducing case; seen to fail first (f- Step 4) | `t/commit-closure.t` | PASS |
| TC-10 to TC-17 | checkpoint commits | `t/commit-closure.t` | PASS |
| TC-18 to TC-22 | squash commits | `t/commit-closure.t` | PASS |
| TC-23 to TC-25 | format changes | `t/commit-closure.t` | PASS |
| TC-26, TC-27 | commits left alone | `t/commit-closure.t` | PASS |
| TC-28 | the helper's options | `t/commit-closure.t` | PASS |
| TC-29 | the docs, read by eye | below | PASS |
| added | the ways past the check found by f-'s three rounds | `t/commit-closure.t` | PASS |

- **Full suite**: PASS, 194 files, 3958 tests. After it, one glossary sentence was re-wrapped
  and its hash refreshed; `cwf-manage validate` is OK on the result.
- **TC-29**: the glossary, `checkpoint-commit.md` § "Where the gate runs" and `INSTALL.md` § 4
  say where the gate runs. `checkpoint-commit.md` lists every gap in b- FR7 and in c-, and one
  found since: a checkpoint subject on a commit that does not hold the task's directory.
- **Real history**: the phases of Tasks 326 to 333 were read again on the final code. The
  result is the one in f- Step 3.
- **This task's own commits** from f- on passed through the installed part.

### Non-Functional Tests

**TC-30 (NFR1)**, medians of 5, against 823fe1db:

| Measure | Before | After | Extra | Allowed | Status |
|---------|--------|-------|-------|---------|--------|
| plain commit | 0.582 s | 0.666 s | 0.084 s | 0.2 s | PASS |
| `control` | 0.608 s | 0.727 s | 0.119 s | 0.443 s (one gate run) | PASS |
| checkpoint close | 89.242 s | 88.636 s | -0.606 s | 0.443 s | PASS |

The checkpoint close was measured twice. The first run gave 93.022 s against f-'s baseline of
87.934 s, 5 s over the limit, but the two were taken at different times. Old and new code run
alternately gave the figures above, each ranging over 6 s or more (83.6 to 90.0 and 83.8 to
95.6). That spread is far wider than the limit, so the medians cannot show a difference as
small as one gate run. A trace gives a better idea: the new code makes 54 more git calls in
about 9,500, roughly half a second at the average rate.

**TC-31 to TC-36** (failure, odd names, exit codes, the index lock): PASS, in
`t/commit-closure.t`.

### Size against plan
- **Expected size**: 310 (d-)
- **Measured size**: 708 production edit-lines (f-, 823fe1d..76b9c36)
- **Outcome**: over
- **Reason**: estimate: d- did not size the fixes from review, which also reached `CWF::TaskState`, or allow for how much code it takes to check that a commit holds what the gate reads on disk

## Test Failures

None outstanding. The first timing run looked like a failure and is explained above.

Found, not caused by this task: a checkpoint close takes about 90 s because it makes about
9,500 git calls. Recorded in `BACKLOG.md` as "Closing a phase takes about 90 seconds, mostly
repeated git calls".

## Coverage Report

Every refusal cause and accept rule in d- Step 4 has a case, as e- requires. Line coverage was
not measured.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All cases pass on the final code. The review round (security, best-practice, privacy) had no
findings.

## Lessons Learned
Time old and new code alternately when runs vary by more than the limit.
