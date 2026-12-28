# Make privacy acceptance quick and lasting - Testing Execution
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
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

### Functional Tests
The whole suite passes (206 files, 4421 tests), and `cwf-manage validate` reports OK.

| Test ID | Test Case | Where | Status |
|---------|-----------|-------|--------|
| TC-1, 2, 4 | What each scope covers, old entries included | `t/cwf-privgrep.t` | PASS |
| TC-3 | Just this once, for one message | `t/cwf-privgrep.t` | PASS |
| TC-5, 6 | `places`, `place` and `once` | `t/cwf-privgrep.t`, `t/privacy.t` | PASS |
| TC-7, 8 | The note and the wording | `t/privacy.t` | PASS |
| TC-9, 10 | Recording, and a write cut short | `t/privacy.t`, `t/privacy-commit.t` | PASS |
| TC-11, 13 | At the terminal, and the baseline form | `t/privacy-commit.t` | PASS |
| TC-12 | Each refusal; one bad answer records none | `t/privacy-commit.t` | PASS |
| TC-14 | The three asks | `t/privacy-commit.t`, `t/privacy-round.t` | PASS |
| TC-15 | History rewrite | `t/history-scrub.t` | PASS |
| TC-16 | The form of the question | `t/owner-tap.t` | PASS |
| TC-17 | The hook | `t/posttooluse-owner-tap.t`, `t/privacy-commit.t` | PASS |
| TC-18 | The agent's own call is denied | `t/trust-files.t` | PASS |
| TC-19 | An added acceptance and the review checks | `t/seal-closure.t`, `t/commit-closure.t`, `t/retrospective-round.t` | PASS |
| TC-20 | Every commit route | `t/privacy-commit.t`, `t/commit-closure.t` | PASS; the round after an answer is shown with TC-23 |

The eight fixes of f-'s second round are in `28b99d39`. Four of this task's guards were removed one at a time in a
clone: input and output both a terminal, a record that does not parse, the ledger for a past squash, and the limit on
a reason. Each time its test failed.

### Non-Functional Tests
- **TC-21 Speed**: PASS. Four findings through the whole hook took 1.17, 1.04 and 1.04 s; the limit is 4 s
- **TC-22 Reviewers**: PASS. Three trials of each privacy reviewer on a planted, made-up fact: all six located it,
  and no report held the text or the fact. The agents may have been loaded before their text changed, in which case
  the trials show the shared rules, which are read at each run, and not the new agent text
- **TC-23 Live** (owner step): PASS. A commit whose message held a made-up home path was refused; the question was
  put once, the owner tapped `Just this once`, the real hook recorded it, and the same commit went through
  (`40ab5b27`). The review round then opened with the acceptance in its window (TC-20)
- **TC-24 The docs**: PASS. What the search still finds is about other commands, or is true

### Size against plan
- **Expected size**: 1000 (d-)
- **Measured size**: 1625 production edit-lines (f-, 173eda9..c8505f1)
- **Outcome**: over
- **Reason**: estimate: the owner's tapped answer as the acceptance, and accepted lines that do not count as
  unreviewed work, each reached more files than d- counted

## Test Failures
None in the planned cases. Two assertions in `t/privacy-commit.t` pinned messages that f-'s first fix round reworded;
they now check the new text.

### Reviews
- **Round 1**: security and privacy found nothing; three minor best-practice findings, all applied in `6c545926`. One
  was a real fault: a new terminal case failed, where it should skip, on a machine without `script`
- **Round 2**: no findings from any lens

## Coverage Report
Each acceptance criterion has a case, and each refusal in c- has its own.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned cases pass, the live answer included, and the last round has no findings.

## Lessons Learned
Removing a guard and seeing a test fail found nothing missing here, and took under a minute.
