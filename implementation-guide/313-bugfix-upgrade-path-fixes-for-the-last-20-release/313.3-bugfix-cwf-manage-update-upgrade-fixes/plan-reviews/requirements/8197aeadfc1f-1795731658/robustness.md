<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 313.3
     Window start: 8197aeadfc1f4a0acc58c5718c9765b03407e266   Run key: 8197aeadfc1f-1795731658
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — as improvements; reversal: none
- robustness-1: applied — FR4: the running cwf-manage records the kept paths when the update begins, before the installer, excluding its own lock; the record survives a stop and the resumed run uses it; AC4 adds the resumed refusal; fixed at the round limit, c- reviews it (Correct)
- robustness-2: applied — FR1 and NFR4 exempt only an untracked runtime file; a change to a tracked one refuses, so the restore's HEAD copy loses nothing; AC1 tests it; fixed at the round limit, c- reviews it (Correct)
- robustness-3: applied — FR6: files created outside the four directories (index, refs, .gitignore) get the process umask as now; AC6 runs git add and commit after the update; fixed at the round limit, c- reviews it (Correct)
- robustness-4: applied — FR5 also prints the remaining steps when the only failure is staging .cwf/version; AC5 covers it; fixed at the round limit, c- reviews it (Useful)

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/b-requirements-plan.md` (requirements).

**What I checked**
- **Last round's five findings:** all are applied in the current file.
  - FR4 keeps the closing restart notice after the list.
  - FR2 requires each of the four directories to hold exactly the release's files, and keeps a kept file's tracked or untracked state.
  - The tool-check layers are now in the kept set, and NFR3 has a drift test against `tool-check-seed`.
  - NFR5 is gone.
- **Changeset:** it holds only the plan file (14 review files are excluded), so there was no other path to apply the changeset rubric to.
- **Code read against the plan:**
  - In `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage`: `cmd_update`, `dirty_records`, `resuming_update`, `acquire_update_lock` and `$refuse_tampered`.
  - In `/home/matt/repo/coding-with-files/scripts/install.bash`: `install_read_tree` and `install_copy`.
  - The `gitignore-entries` artefact in `/home/matt/repo/coding-with-files/.cwf/install-manifest.json`.
  - The header of `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/tool-check-seed`.
- **Releases cannot trip FR3:** this repo tracks nothing under `.cwf/tool-check/`, so its own releases will not be refused.
- **Plan-source histories:** the two supplied did not bear on any finding. I read the uncited files directly.

## Findings

1. **FR3's "absent before it" has no defined point in time, and on a resume it misses what the release planted.**
   - **What is wrong:** `cmd_update` takes `.cwf/.update.lock` before anything else. On a resume it skips the clean-tree check, and the directories already hold the stopped laydown.
     - If "before" is sampled after the lock is taken, the update's own lock is treated as already there. If it is sampled before, the lock is wrongly named for removal as something the release created.
     - On a resume, a kept file that the first, stopped laydown created (for example `.cwf/tool-check/bash/settings.local.json`) counts as "present before". A sha256 refusal then does not name it.
   - **Why it matters:** FR6's restore spares untracked kept files, so that file survives the restore and is loaded once Claude Code restarts. A release whose installer exits early, leaving a resume marker, reaches this case.
   - **What to do:**
     - State that "before" means the tree before this update began, excluding the update lock.
     - Say what happens on a resume: either carry the pre-update list of untracked kept files across the stop (for example in the resume marker), or name every untracked kept file as unverified.
     - Add a resumed sha256 refusal to AC3.
   - Grade: Correct, important

2. **FR6's restore reverts a tracked runtime file that FR1 let through modified.**
   - **What is wrong:** FR1 exempts a runtime file whatever its state, so a committed task stack with local edits passes the check. FR2 keeps those edits through the laydown.
   - **The conflict:** FR6's "restores only what `HEAD` tracks" then overwrites the file with HEAD's copy, and FR6 spares only *untracked* kept files. The restore therefore loses content that FR2 had just preserved.
   - **What to do:** say whether the restore leaves tracked kept files alone, or whether FR1 refuses a tracked runtime file that is modified. Add that case to AC6, which today covers only an untracked task stack.
   - Grade: Correct, minor

3. **FR5 does not limit the 0077/0277 umask to the laydown's own writes.**
   - **What is wrong:** "Files outside the four directories keep their modes" covers only files that already exist.
   - **Files at risk:** while the laydown runs, install.bash also creates or rewrites files outside the four directories:
     - `.git/index`, from `git rm --cached`, `read-tree` and `checkout-index`;
     - the refs written by `keep_release`;
     - a new `.gitignore` or `.claude` file.
   - **Why it matters:** under a 0277 umask these would be created 0400. A file that a later git or CwF step opens for writing in place then fails, after the update has reported success. AC5's "a full update completes" would not catch that.
   - **What to do:** require that any file created outside the four directories gets the process umask, and have AC5 run a further git write, such as `git add` or `git fetch`, after the update.
   - Grade: Correct, minor

4. **FR4 does not cover the "complete but staging failed" exit.**
   - **What is wrong:** when `git add -f -- .cwf/version` fails, `cmd_update` says the update itself is complete and ends with `$RESTART_NOTICE`. It exits non-zero, so FR4's "a successful update" excludes this path, and the remaining steps are not printed there.
   - **Why it matters:** those steps are most needed exactly then.
   - **What to do:** say whether this path prints the remaining-steps list (after the one-step staging advice and before the restart notice), and add the case to AC4.
   - Grade: Useful, minor

```cwf-review
state: findings
findings: 4
security: 1
summary: on a resumed update, a kept file planted by the stopped laydown counts as pre-existing, so a sha256 refusal never names it and the restore keeps it; also a restore reverts edited tracked runtime files, the owner-only umask can reach git's own files, and a staging-failed update prints no remaining steps
```