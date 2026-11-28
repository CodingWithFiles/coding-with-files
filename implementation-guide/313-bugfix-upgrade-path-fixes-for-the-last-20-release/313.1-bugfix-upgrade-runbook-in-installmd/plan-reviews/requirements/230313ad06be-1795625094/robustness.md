<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 313.1
     Window start: 230313ad06be7a9ae28c39ef19878aa74d9f7820   Run key: 230313ad06be-1795625094
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — FR6 and AC5 require each step's failure and destination, linking existing passages (Correct)
- robustness-2: applied — repair placed after `update` (so no dirty-tree interplay with `check_clean_tree`); a sha256 or missing-file report stops, no commit (FR6, DF3) (Correct)
- robustness-3: applied — DF9 sets the floor at `v1.1.155`; FR4 sends older installs to recovery; AC1 checks commands at the floor (Correct)
- robustness-4: applied — AC3 names the passages via FR7 and is a reading check, not a grep (Correct)
- robustness-5: applied — FR2 lists the three owner-terminal steps; FR5 requires the target tag fetched in the clone (Correct)

Robustness review of the 313.1 requirements plan (/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/b-requirements-plan.md). This is the first round. The changeset holds only this task's phase-file stubs, with no code paths, so there was nothing for a changeset rubric. I checked the steps against `INSTALL.md` and `.cwf/scripts/cwf-manage`: `cmd_update`, `check_clean_tree`, `apply_exact_perms_or_die`, `resolve_source`, `cmd_fix_security` and the unfixable recovery text. I did not need the phases.md history (`plan_source_history[.cwf/docs/workflow/phases.md]`). The other input, `plan_source_history[#1]`, was refused on path shape. No finding depends on either.

The happy path is well ordered and NFR5's order matches the code: update, then restart, then validate. The gaps are the failure branches, one ordering ambiguity, the version floor and two acceptance criteria that cannot be tested as written.

## Findings

1. **The runbook has no failure branches**
   FR1 lists only the steps for when everything works. NFR4 covers one failure, a sha256 mismatch. The code has several more refusals, and an adopter needs a "stop / re-run / go to section X" for each:
   - `update` refuses a dirty tree under `.cwf*` (`check_clean_tree`).
   - `update` refuses when `.claude/` is not writable (the sandbox check).
   - `update` fails its pre-update artefact check.
   - `update` stops part-way (the resume path; `INSTALL.md` already has a passage for this).
   - An old `cwf-manage` fails across a large version gap (the existing recovery section).
   - `fix-security` exits non-zero.
   Fix: add an FR that each step names what its failure looks like and where the reader goes next, linking the existing `INSTALL.md` recovery passages rather than restating them. Add an AC that checks this.
   Grade: Correct, important

2. **Where `fix-security` goes, and what happens on content drift, is not settled**
   The parent goal says "before an old install's first validate", but FR1 puts the repair before `update`. Current `update` already enforces exact recorded permissions as its last step (`apply_exact_perms_or_die`, cwf-manage:742). So whether the pre-update repair is needed turns on what the *old* installed `cwf-manage` does, and the requirement does not say which.
   There is also a possible dead end. On an old install with any sha256 drift, `fix-security` reports the file unfixable and exits non-zero. Its own recovery text (cwf-manage:1563) says to run `cwf-manage update`. NFR4, though, says a sha mismatch stops the upgrade, and FR1 puts the repair before `update`. Read together, an adopter with a locally edited CwF file is told to stop and, at the same moment, to run the step that comes after the stop.
   Fix: state why the repair sits where it does (for the old updater, or for the first validate), check that it cannot dirty the tree `check_clean_tree` then refuses, and say what the runbook tells an old install whose `fix-security` reports content drift.
   Grade: Correct, important

3. **Old installs may lack the commands the runbook names**
   AC1 checks that each command "exists in the tree", meaning the current tree. The readers are old installs, and the commands came in at different points:
   - `fix-security` arrived in Task 120.
   - `CWF_SOURCE` for `update` arrived in Task 115.
   - `update` was converged onto `install.bash` in Task 155.
   An install older than these fails at that step with an unknown subcommand, which the runbook does not predict.
   Fix: require the runbook to state its version floor and send installs below it to the existing recovery section. Change AC1 to check commands against that floor.
   Grade: Correct, minor

4. **AC3's grep is untestable as written**
   AC3 gives no pattern. The passages that must stay will match any obvious one: the recovery section, which re-runs the bootstrap installer, and the Quick Install examples. The passages that must change (the method-table "Upgrade path" cell at line 155, Method 1 § Update at line 249, Method 2 § Update) are not named.
   Fix: either name the passages to change and the one allowed exception (recovery), or give the grep pattern and its expected matches.
   Grade: Correct, minor

5. **AC2 has no list of owner-terminal steps to check against**
   FR2 gives reasons for two steps, `update` and the migration's waiver. The doc already says the installer must run from the owner's terminal (line 72), and the recovery installer re-run is also an owner step. With no enumerated set, AC2 cannot be checked. A `file://` source that lacks the target tag fails with "Invalid ref" (cwf-manage:319). FR5's "how to give it" should say the clone must have the target tag fetched.
   Fix: list the owner-terminal steps in FR2, and add the tag precondition to FR5.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: upgrade runbook lists only the happy path; failure exits, where the permission repair sits against content drift, the old-version floor, and two untestable acceptance criteria need settling
```