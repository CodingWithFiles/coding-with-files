<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 346
     Window start: dafa45ef11ea64401874799963f2648fbb08d4ac   Run key: 1244ef152837-1798369567
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; the checkout's own scratch directory is left out of the temp area's definition (Correct)
- step-back: no — both points are the wording of last round's additions, not a wrong shape; reversal: none

I checked the current requirements plan against the changeset, last round's robustness report, `t/lib/CWFTest/Fixtures.pm`, the tests' use of `$TMPDIR` and the scratch base, and the cited backlog entry.

All four of last round's findings are fixed in the current text:
- **Full-run check:** AC1 can now fail on a real leftover. It uses a new, empty `TMPDIR`, looks for scratch directories named after it, and fails on any entry that cannot be traced. The naming check is sound, because a scratch directory's name is built from the repository's path.
- **Failed removal:** FR1 and AC4 now cover it.
- **Shared directories:** the two temp-area directories themselves are exempt from removal.
- **Signals:** clean-up after a signal is now worded as a choice.

The cited backlog entry exists under the quoted title. Every `.t` file already references `CWFTest::Fixtures`, so one mechanism can reach the whole suite.

## Findings

1. **FR1 and the new live-scratch constraint disagree about one case**
   Where: FR1, and the second item under Constraints.
   - The checkout's own scratch directory sits inside the scratch base, so it is part of the "temp area". FR1 says nothing a test made there may remain, and that anything not removed is named and fails the test file.
   - The constraint says a test never cleans that directory, and that keeping tests from writing there is a separate task.
   - The plan therefore does not say whether a test that writes there must fail or is out of scope. No acceptance criterion settles it: AC1 looks only at entries directly in the scratch base, so it misses a file added inside the existing directory.
   - Fix: add an exception to FR1, such as "the checkout's own scratch directory excepted (see Constraints)". That keeps the scope the constraint already sets and needs no new check.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the rule that a test file leaves nothing in the temp area does not exempt the checkout's own live scratch directory, which a constraint says tests never clean, so it is unclear whether a test writing there must fail; last round's four gaps are fixed
```