<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 351
     Window start: dd340357e89c06557b8ce97f9a0dc91d315221ad   Run key: dd340357e89c-1798559836
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; D5 names the branch of each step, and the upgrade commit's subject.
- robustness-2: applied — important; a trial's folders are copied before and after each owner step.
- robustness-3: applied — important; a migration check is added, and the before-and-after comparison comes before the migration.
- robustness-4: applied — important; faults are reproduced in a fresh box, and each record includes how the source was made.
- robustness-5: applied — minor; with best-practice-2, and the made-up host name is stated.

I read the plan whole, b-, the round's changeset and `INSTALL.md`. I also read `security-review.md` ("Where a task's chain starts"), `Seal.pm` (its start derivation) and the head of the v2.0.328 `cwf-seal`. I read neither supplied source history, because no finding depends on one. I ran no box and no trial.

These parts are sound:
- The box deals with home lookups that ignore `HOME`: `Seal.pm`, `ReportPreserve.pm`, `cwf-privgrep` and `TrustFiles.pm` all use `getpwuid`.
- `v2.0.350` is the version the configuration at `321aaf4e` records.
- D5 says openly that one confirmation closing every phase is not proven, and it has a stop rule.

## Findings

1. **The branch for the update, the migration and the new task is not stated, and the results depend on it.**
   - Where: D4, D5, D6 "real use".
   - `Seal.pm` (`find_squash`) takes the newest first-parent commit below a new task's first commit whose subject starts `Task `. If that commit is not a valid squash, it refuses and never tries an older one.
   - In `from-328`, suppose the new task branches from the open task's branch, or the upgrade commit's subject starts `Task `. The start is then refused because of the test data. b- counts any refusal there as a fault, so the trial would report a false one.
   - In `from-307`, the open task sits on its own branch. A migration run on `main`, or on a new branch from it, would not see that task in the work tree. AC4 needs both tasks in the report.
   - Fix: for each update trial, name the branch at the update commit, the migration and the new task, and give the upgrade commit a subject that does not start `Task `. For `from-328`, start the new task from the trunk, with the finished task's squash as the newest `Task ` commit. For `from-307`, run the migration on a branch that holds both tasks. If `INSTALL.md` does not tell a user this, record that as a result.

   Grade: Correct, important

2. **A re-run uses up owner confirmations, and there is no way to resume.**
   - Where: D7, and System Design "Trial scripts".
   - The plan says any trial can be run again from the start. Three of the six trials need the owner, and all four agreed commands are already allotted.
   - A script error after a confirmation, or FR2's extra run to tell causes apart, would each need the owner again. So would reproducing in g- a fault that appears only after a confirmation.
   - Fix: copy the trial's three folders just before and just after each owner step, and resume or reproduce from the copy. Say that a fault found after a confirmation is reproduced that way, or that its record names the owner step.

   Grade: Correct, important

3. **The migration has no check.**
   - Where: D6, against FR4 and AC4.
   - D6 covers "Working CwF" and the FR3 before-and-after comparison. b-'s "Clean migration" also asks that every change to a task is one the migration's record lists or an edit the document asks for, that no v2.1 task is left, and that the open task can be continued. No step checks these.
   - The FR3 comparison also needs a fixed time in `from-307`. Taken after step 7, the migration's rewrites would hide a loss caused by the update.
   - Fix: take the FR3 comparison before step 7. Then add a migration row to D6: the initial report lists both tasks, the diff of the mechanical commit is matched to the record, `validate` reports no v2.1 task, and the open task's next step runs.

   Grade: Correct, important

4. **Reproducing faults outside the box breaks the isolation the design depends on.**
   - Where: D8 ("They need no box") and its `g-` step, against D1 and NFR4.
   - If g- runs the fault commands in an ordinary temporary folder, CwF finds the real home through the user database. It can then read the owner's git configuration and `~/.cwf`. NFR4 forbids that, and the owner's setup could change the result.
   - The recorded commands would also fail for another reader unless they create the local `v2.0.350` tag, which exists only in `/src`.
   - Fix: g- reproduces inside a fresh box, using only the recorded commands. Each record includes the source setup (clone, then tag `321aaf4e`). Say that a reader may run the commands without the box at their own choice. Where a fault could come from the box itself (no network, cleared environment), say so in its record.

   Grade: Correct, important

5. **The list of what is in the box is incomplete, and it is the main evidence for AC6.**
   - Where: D1 ("only these are added").
   - The list leaves out `/dev` and `/proc`, and the `/bin` and `/lib*` links. CwF opens `/dev/null` and `/dev/tty`, and scripts need `/bin/sh`, so the box that was probed presumably had more than is listed.
   - The host name is not mentioned either. An empty root does not hide it, because `bwrap` needs a separate option for that. So "no private details to remove" is not yet shown for one of the details NFR4 lists.
   - Fix: list everything the probed box contains, and set a made-up host name in the launcher.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: branch for update, migration and new task is unstated, so test data could cause a false refusal or hide the open task; re-runs use up owner confirmations; migration has no check; fault reproduction leaves the isolated box; box contents list is incomplete
```