<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 351
     Window start: 321aaf4e48b244e1c7b7aa6e0bed3ff54ec38a0e   Run key: 321aaf4e48b2-1798559017
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; with improvements-1.
- robustness-2: applied — important; with best-practice-1.
- robustness-3: applied — important; the update trial goes on to the documented refusal and judges its text; the owner's waiver is not run, and is listed as not tried.
- robustness-4: applied — important; one rule for a trial that stops: follow the documented route, judge it, and mark what was not reached.
- robustness-5: applied — important; with best-practice-2.
- robustness-6: applied — minor; FR3 states the starting state, and the hook passes if it still fires.

I checked the plan against `INSTALL.md`, `scripts/install.bash`, `.cwf/scripts/cwf-manage`, the `v1.1.307` installer and the update tests. Nothing was run in a trial. The claims about behaviour come from reading the code and documents.

Scope, isolation and the "not tried" list are well stated. The gaps are in what counts as a pass, and in what happens when a trial stops early.

## Findings

1. **"Working CwF" cannot be met by the manual installs, so AC1's verdict for two of its four trials is fixed before they run**
   - Where: Definitions ("the installed version reads as the current code"), FR1, AC1.
   - Only `install.bash` and `cwf-manage update` write `.cwf/version`. No step in `INSTALL.md` Method 1 or Method 2 creates it, and nothing in `.claude/skills/cwf-init` refers to it. `read_version_file` in `cwf-manage` (line 139) dies with "No .cwf/version file found — is CWF installed?".
   - `INSTALL.md` half-acknowledges this. Under Method 2, "Update", it sends an install with no `.cwf/version` to the recovery steps.
   - Without a decision, the exec phase will either record two "not clean" results for a possibly known limitation, or quietly relax the definition.
   - Fix: decide it in the requirements. Either say that a missing version record after a manual install is a fault to record and grade (it breaks `status` and forces the next update through recovery), or give the manual installs their own version check. The other parts of "working" should still be judged separately, so this one point does not hide them.
   Grade: Correct, important

2. **FR2 does not say which install method each update starts from**
   - Where: FR2, AC2.
   - `v1.1.307` already offers both `read-tree` and `copy`, and the updater branches on the recorded `cwf_method`. Read-tree stages the laydown and copy does not, so step 3 of the upgrade differs too.
   - FR2 gives "both with the default method" as a weakness of the last rehearsal, but AC2's "two recorded updates" can be met by repeating it.
   - The existing tests cover a copy update only between synthetic versions (`t/cwf-manage-update-end-to-end.t`, TC-5), not from a real release.
   - Fix: name the starting method per trial. The low-cost option keeps two trials, one read-tree and one copy. Otherwise use the default for both, and add copy-method updates to the "not tried" list.
   Grade: Correct, important

3. **The end point stops short of the documented refusal most likely to meet an upgrading user**
   - Where: Definitions ("create a task and commit its planning phase"), FR2, Constraints.
   - `INSTALL.md` upgrade step 8 says the first task after an upgrade from a release before sealed review will have its start refused, and that the owner must run a printed waiver line. "Its planning phase" does not say which phase. If it means `a-`, which has no review round, the trial may end before this refusal and still be judged clean.
   - If the trial does reach it, the waiver is the owner's alone, and the agent's Bash hook here refuses `cwf-seal waive`. The plan has no owner step for that, so the trial would stall or be tempted into a workaround.
   - Fix: say whether step 8 is in scope. If it is, set the end point far enough to trigger the refusal, count the documented refusal as clean, and plan the owner's step within the task. If not, list it as not tried.
   Grade: Correct, important

4. **No rule for a trial that fails part-way**
   - Where: FR2 to FR4, AC3, AC4, and the constraint "Faults are recorded, not repaired".
   - FR3 and FR4 depend on the update finishing. If the `v1.1.307` update fails, AC3 and AC4 cannot be met as written, and it is unclear whether the tester may go on.
   - `INSTALL.md` gives a route for each failure (re-run, undo the uncommitted upgrade, recover). Whether that route works is exactly what a stuck user needs to know.
   - Fix: add one rule. On a failure, record the fault, follow the route the document gives for it, and judge that route as well. If the trial still cannot go on, mark the dependent criteria "not reached, because of fault N", which satisfies the criterion and goes in the answer.
   Grade: Correct, important

5. **AC4 has no pass condition**
   - Where: FR4, AC4.
   - "One recorded migration, with `validate`'s result after it" is met by any outcome, including a migration that damages the user's text. FR3's before-and-after comparison covers the update only, and the migration is the step that rewrites the user's phase files.
   - Fix: judge the migration clean or not, as for the updates. `validate` reports no v2.1 task left, except any the document says are left. Each change to the two tasks is one the migration record listed or a recorded judgement edit. The open task can still be continued.
   Grade: Correct, important

6. **The starting state needed for some FR3 items is not stated**
   - Where: FR3, AC3.
   - `INSTALL.md` step 2 tells the user to commit or stash their changes to `CLAUDE.md`, `.claude/settings.json` and `.githooks/` first, and says an existing hook is moved to `.githooks/<hook>.d/50-repo-default`. For the hook, "unchanged" therefore cannot mean same path and bytes. The useful check is that it still runs.
   - Fix: say that the user's settings, hook and `CLAUDE.md` text are committed beforehand where git tracks them, and that the hook passes if it still fires after the update.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
summary: manual installs write no version record so cannot meet the "working" definition; update trials name no starting install method, no rule for a trial that fails part-way, no pass condition for the migration, and may stop before the documented first-task refusal
```