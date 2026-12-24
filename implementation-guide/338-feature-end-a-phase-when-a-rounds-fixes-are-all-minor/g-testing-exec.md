# End a phase when a round's fixes are all minor - Testing Execution
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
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

## Changes made in this phase
The two fixes of f-'s third round, made after f- closed:
- When an important fix keeps a phase open, the refused commit says to apply the fixes and run a review round. It said to
  flag the findings, which were flagged, or to ask for a waiver.
- Three texts no longer say that an unreadable finding count always costs another round below the limit.

After review round 1, three findings, all applied:
- The new advice did not reach g-, where the decision gives no reason. The commit now uses the rule `control` uses.
- The three texts then said too much: that an unreadable count never closes a phase. Below the limit, a round whose flags
  are all `backlog` does close. That gap is older than this task. It is now part of the backlog entry "Agent backlog flag
  settles a security finding below the round limit".

Review round 2 had one minor finding, declined: no test covers the refused commit's advice when one reviewer has a flagged
finding and one with no flag.

## Test Results

### Functional Tests

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 | The grade of one finding | Every row as planned; also lower case, and a weight with no objective | PASS |
| TC-2 | The author's weight | As planned, and the flag helper still warns for the others | PASS |
| TC-3 | A first round closes its phase | `agent-close` in b-, c-, d- and f-; the real commit is accepted, after the failure below | PASS |
| TC-4 | A round that does not close it | Each change leaves it open with a one-line reason; a finding with no flag is named instead | PASS |
| TC-5 | The phases it does not touch | g- gives no reason; a j- finding stays the owner's | PASS |
| TC-6 | The round limit is as before | An important fix still closes at the limit | PASS |
| TC-7 | No reason where today's rule decides | As planned | PASS |
| TC-8 | What `control` says | `control`, the status walk and the commit agree | PASS |
| TC-9 | A fix made too early | The commit is refused and names another round | PASS |
| TC-10 | What the next reviewers are told | The note, and `undetermined` for the other two | PASS |
| TC-11 | The replay | No answer at the limit differs. 55 rounds newly close, against 57 counted by hand in b- | PASS |
| TC-12 | The documents | The hits for the four searches were read; none contradicts the glossary | PASS |

The full suite passes: 198 files, 4,253 tests (4,229 before the task). `cwf-manage validate` is OK.

TC-11's two closed phases whose last round now carries a reason both have a finding count that cannot be read (303.3 f- and
302.3 d-). They stay closed.

This task's own phases ran under the rule. f-'s first round stayed open for an important fix, and the second closed below
the limit until the commit was refused.

### Non-Functional Tests
- Security: TC-4's security rows pass, and a grade in a code block or an Author Response line in a report body changes
  nothing.
- Performance: the replay of every kept round takes under 3 seconds.

### Size against plan
- **Expected size**: 200 (d-)
- **Measured size**: 462 production edit-lines (f-, 4c8f241..308f4f6)
- **Outcome**: over
- **Reason**: estimate: d- did not count the documents and skills, about 170 lines here, or the reasons and descriptions
  that three review rounds added to the code

## Test Failures
**A phase could not close below the limit at a real commit** (TC-3). Found when f- itself was committed, and not by a test.
- Steps: one round with a minor applied finding, every finding flagged, then the closing commit.
- Seen: `control` said to commit the phase, and the commit was refused with `finding-unresolved, route fix`.
- Cause: the commit check loads only modules on its verified list, and `CWF::SecurityReview` was not on it.
- Fixed in f-'s third round, with a test in `t/commit-closure.t` that failed the same way first.

## Coverage Report
Every row of TC-1 to TC-10 is in the automated suite. TC-11 and TC-12 were run by hand.


## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All twelve test cases pass.

## Lessons Learned
Do not write "never" in a comment without looking for the exception.
