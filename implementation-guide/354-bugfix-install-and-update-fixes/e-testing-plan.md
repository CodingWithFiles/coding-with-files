# Install and update fixes - Testing Plan
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2

## Goal
Show that the documented steps, run as written, commit all of CwF, leave a private hook out, and end in a passing `validate`.

## Test Strategy
### Test Levels
- **Automated**: the guide's and the skill's own lines, read from the text and run in scratch repositories; the changed messages of `cwf-manage`
- **Trials** (g-, by script in an isolated box with no network and an empty home): whole installs and updates from real releases
- **Reading**: the wording, against the requirement it serves

### Test Coverage Targets
- **Every changed command line in the guide and the skill**: run at least once, automated or in a trial
- **Every acceptance criterion of b-**: at least one case below
- **Regression**: the full suite, and `cwf-manage validate`

## Test Cases
### Functional Test Cases
- **TC-1** (AC1, AC2): init commits an install
  - **Given**: a fresh install and init, by the script (both methods) and by hand (both methods), with the tool-check declined, and once with it accepted
  - **When**: step 8's lines are run
  - **Then**: only the lines the skill names as allowed to fail do so; the commit holds every CwF path; `git status` then lists nothing of CwF's; a clone of it passes `fix-security` and `validate`

- **TC-2** (AC1): a moved hook stays out
  - **Given**: a project with a `pre-commit` hook in `.git/hooks`, which init moves
  - **When**: step 8's lines are run
  - **Then**: `50-repo-default` is not in the commit; the listing line names it, once for each hook; its contents are not printed

- **TC-3** (AC1): the user's own files stay out
  - **Given**: a skill, a rule and an agent of the user's own, untracked, one skill holding a file named `cwf-notes`
  - **When**: step 8's and step 3's link lines are run
  - **Then**: none of them is staged

- **TC-4** (AC3, AC4): an update is one commit
  - **Given**: a project on `v2.0.328`, and one on `v1.1.307`
  - **When**: the update and step 3's lines are run
  - **Then**: added, changed and deleted links are in the commit; `git status` lists nothing of CwF's; `validate` ends as step 6 says, and passes once the version key is set (from `v1.1.307`)

- **TC-5** (AC3): links after the uncommitted undo
  - **Given**: an update not committed; links in git, or not; a left-out moved hook
  - **When**: the undo is followed as written
  - **Then**: the links are exactly the restored release's, none dangles, the moved hook is back with its mode, and `git status` is as before the update

- **TC-6** (AC3): links after the committed undo
  - **Given**: a committed update from a release whose links git did not hold, in a project with no agent or rule of its own
  - **When**: the revert and the link lines are run
  - **Then**: the links are exactly the restored release's, though git has removed the directories; `validate` reports nothing new

- **TC-7** (AC3): both refusals give the same advice
  - **Given**: a release that fails its manifest; and, on a resumed update, one that carries a kept path
  - **When**: the update is refused
  - **Then**: each prints the save advice before the four restore lines and names the guide's section for the links; the sha256 refusal prints the advice once

- **TC-8** (AC3): Method 1's removal
  - **Given**: a project whose links git holds, with a rule of the user's own
  - **When**: the removal lines are run
  - **Then**: no CwF path is left in git or on disk among those the section removes; the user's rule stays

- **TC-9** (AC4): the missing version key
  - **Given**: a configuration with no `versioning` block, and one with the block but no key
  - **When**: step 6 is followed
  - **Then**: `validate` passes; the guide names what to check and commit

- **TC-10** (AC5): the first confirmation
  - **Given**: a fresh install, a first task whose plan is committed
  - **When**: the new step's command is run
  - **Then**: it is refused, and prints a line whose range ends before any requirements

- **TC-11** (AC6): the git version
  - **Given**: each git option the scripts use that came after git 1.7
  - **When**: its release is looked up in git's own release notes
  - **Then**: none that every install needs is newer than 2.31; the survey is recorded in g-

- **TC-12** (AC7): `fix-security`'s ending
  - **Given**: a tree with a mode to repair, and a sound one
  - **When**: it runs, live and dry
  - **Then**: the live run ends `recorded files: OK`, the dry run does not, and neither says `validate: OK`

- **TC-13** (AC8): an update with a task open
  - **Given**: a second task with its requirements round open
  - **When**: the update is committed on its branch
  - **Then**: the next round opens and sets the release's files aside; the migration's report lists the tasks of that branch

- **TC-14** (AC3): another clone with untracked links
  - **Given**: a clone from before the upgrade, its links untracked
  - **When**: it pulls the upgrade, deletes the links git names, and pulls again
  - **Then**: the first pull is refused and changes nothing; the second succeeds, and the links are there

### Non-Functional Test Cases
- **Security**: no line prints or stages a moved hook's contents (TC-2); the undo's advice has a hook read before it is put back (TC-7)
- **Usability**: the new guide lines use no pattern that the shell expands; zsh is not available here, so that is checked by reading
- **Reliability**: the four restore lines equal those `cwf-manage` prints (existing test)

## Test Environment
### Setup Requirements
- A scratch clone of this repository as the install source, with a scratch-only tag for the branch under test
- Each trial in its own directory, so that they can run at once

### Automation
- `prove -rQ -j16 t/`; core Perl modules only
- The trials are scripts kept outside the repository; g- records what each did and found

## Validation Criteria
- [x] All test cases passing
- [x] The full suite and `cwf-manage validate` pass
- [x] The survey of git options is recorded

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 354
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-14 pass.

## Lessons Learned
A trial should go on to the next thing a user does, here a code review.
