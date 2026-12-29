<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 351
     Window start: 1d4369f62e969d035cf19533e8a980e4182bf3f3   Run key: 1d4369f62e96-1798559421
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; with best-practice-1, and the next review there is expected to open with no confirmation.

I checked the plan against `INSTALL.md` (upgrade steps 1-8 and the v2.2 migration section), `.cwf/lib/CWF/Seal.pm`, the migration script, and the trees of `v1.1.257`, `v1.1.307` and `v2.0.328`. I ran no trial, so claims about behaviour come from reading the code.

Both findings from the last round are answered in the current text. The start confirmation is now defined, with a verdict for trials that stop at it. AC6 now rests on what a trial could reach, and compares only files the running session does not write. The new migration facts hold: `v1.1.257` templates make v2.1 tasks, `v1.1.307` templates make v2.2 ones, and no tag lies between them. The migration reads only `HEAD`, so tasks made in a separate scratch install are a fair input.

One gap remains, in the `v2.0.328` update.

## Findings

1. **The `v2.0.328` update will probably stop at a refusal that the trial itself causes, so the usual path for current users goes untried or is recorded as a false fault**
   - Where: Definitions ("Start confirmation"), FR2 first bullet, FR3 ("a finished task"), Constraints ("Not tried", last item), AC2.
   - `v2.0.328` already has sealed review (`Seal.pm`, `cwf-seal`). A real user of it has a previous task closed under seals, so after the update the next review should open with no confirmation. That is the outcome this trial most needs to show.
   - For that, `verify_squash` and `_verify_tip` (`Seal.pm` lines 670-710) need the finished task's checkpoints branch to carry seals that close. Those come from review rounds with every expected lens recorded, or from the owner's waivers.
   - The plan provides neither. No Claude Code session runs inside a trial, so no reviewers run, and the owner agreed to run a command only for one fresh install and the `v1.1.307` update.
   - A finished task made by the release's helpers alone would therefore be unsealed, and the start would be refused with "its checkpoints branch has no seal". The plan then says the trial "stops there, and is judged on its message".
   - Two wrong results can follow:
     - The refusal is recorded as a release fault, because `INSTALL.md` step 8 describes it only for upgrades from before sealed review, fresh clones and host squash-merges.
     - The update is judged clean on the message, and nobody notices that opening a review after a sealed release was never tried.
   - Fix:
     - Say that the finished task in the `v2.0.328` trial must be closed under sealed review before the update, and that its next review is expected to open without a confirmation. Leave the way of sealing it to the design.
     - If sealing it needs the owner's waivers, ask the owner; that extends what they agreed to.
     - If it is not done, say that a refusal caused by the unsealed test task is not a fault, and name "first review after an update from a sealed release" under "Not tried", so that it reaches the answer.
   Grade: Correct, important

```cwf-review
state: findings
findings: 1
summary: the update trial from the latest release has no way to make a finished task closed under sealed review, so its next review would be refused because of the test setup; the normal path for current users would go untried or be recorded as a false fault
```