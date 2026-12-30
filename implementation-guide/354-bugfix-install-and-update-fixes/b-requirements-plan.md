# Install and update fixes - Requirements
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Install and update fixes.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

**A solution no more complex than its problem.** State the problem, constraints included; a solution more complex than that is probably wrong. Precedent does not change this. We keep doing things the way we have (code, data and record shapes, conventions, and the methods we work by, CwF's own included) only while the evidence supports it. Evidence against includes code that exists only to manage a pattern's own side effects, repeated defects of one class, and cost that grows with each new instance. Consistency is a benefit weighed under Simple, never a substitute for judging the pattern.

## Trade-offs
Correct over Efficient, by about 3×: the commit steps name more paths, one by one, so that a path that is not there cannot lose the others. Simple bounds the guide: each fact goes at the one step where the user meets it, and replaces text where it can. Useful leaves out what Task 351 found but the owner was not told of here (the "corrupt task stack" message, the deprecated template key, `status` after a manual install).

Owner's strikes: none

## Definitions
- **The guide**: `INSTALL.md`.
- **CwF's files**: what an install, `/cwf-init` or an update writes, changes or removes in the project and git does not ignore: the four laid-down directories, the `cwf-*` links under `.claude/`, `.githooks/`, `CLAUDE.md`, `.gitignore`, `.gitattributes`, `.claude/settings.json` and, for init, `implementation-guide/`.
- **A moved hook**: a hook of the user's own that CwF moved out of the private `.git/hooks/` to `.githooks/<hook>.d/50-repo-default`. It is the user's file, not CwF's, and may hold things that must not be published.

## Functional Requirements
### Core Features
- **FR1 — init commits everything it should** (named by the owner; security): `/cwf-init`'s commit step commits all of CwF's files, whichever way CwF was installed and whether or not the tool-check was accepted. A file that this project does not have does not stop the others. It stages none of the user's own files under `.claude/`. It leaves out each moved hook that git does not hold, names it, and says that the user can commit it after reading it.
  - *Dropped — purpose*: a new project's first commit is empty or lacks the hooks and agents, and a clone of it does not work. *Task*: the smallest of the fixes
- **FR2 — the update steps commit everything they should, and can still be undone** (named by the owner; security): the guide's staging step takes in links that an update added or removed under `.claude/`, and none of the user's own files there. It leaves out each moved hook that git does not hold, also one from an earlier install or update, and the guide keeps its advice to read a moved hook before committing it. In projects set up so far the links are mostly not in git, so the next upgrade commit adds them all, and what depends on that changes too:
  - after either undo (of an uncommitted or a committed upgrade), the links are the ones that the restored release has, whether or not git held them before the upgrade
  - the remove steps of "Method 1" take the links out of git as well as off the disk
  - a moved hook that stays out of git is not covered by the advice to commit or stash changes to `.githooks/` before an update, and the undo of an uncommitted upgrade names it among the parts to save and put back
  - *Dropped — purpose*: a release that adds an agent leaves it out of the commit, and other clones report it missing. *Task*: a line, and three corrected passages
- **FR3 — a known `validate` failure is explained where it appears** (named by the owner): the guide's `validate` step names the missing `versioning.major_minor` that projects set up on old releases meet, and says how to fix it: a command where the configuration has no `versioning` block, a value set by hand where it has one without the key. It says to check the value and commit the file, since the upgrade is already committed.
  - *Dropped — purpose*: little; the message itself gives the fix. The user has just followed every step and is told their install is wrong. *Task*: two sentences
- **FR4 — a new user knows about the first confirmation** (named by the owner): the guide says, for a fresh install, that the first task's review start is refused until the user confirms it once, that this accepts everything committed so far without review, and how to give it while only the task plan is committed. For the rest it points to the upgrade step that explains the refusal already.
  - *Dropped — purpose*: the first review of every new project stops on an unexplained refusal, and the first plan can go unreviewed. *Task*: a short paragraph
- **FR5 — the stated git version is true** (named by the owner): `README.md` and the guide state the oldest git on which CwF works: the newest of the releases in which the options that its scripts use arrived. An option without which CwF still works, only with less, does not count; one example is `--no-lazy-fetch`, used only in a partial clone, where an older git means that an update is reviewed in full.
  - *Dropped — purpose*: a user on the stated minimum gets failures that the guide says cannot happen. *Task*: two lines, and the survey
- **FR6 — `fix-security` claims only what it checked** (from the backlog entry behind FR2 and FR3): its closing line no longer says `validate: OK`, since it checks recorded files and not the rest of what `validate` does.
  - *Dropped — purpose*: a user reads "validate: OK" and then sees `validate` fail in the next step. FR3 softens that. *Task*: one line of code, its test and a recorded hash
- **FR7 — an update with a task open is covered** (from the same entry): the guide says to bring the upgrade commit into the open task's branch, and that the migration sees only the tasks on the branch where it runs.
  - *Dropped — purpose*: a user with a task open is left to work it out; CwF expects one open task at a time, so this is common. *Task*: two sentences

The fifth issue the owner named, that old script installs need `fix-security` before `validate`, needs no change: the update steps already put `fix-security` first, and the guide already says to run it "before `validate` on an install not yet upgraded". Its backlog entry is closed with that reason.

## Non-Functional Requirements
None.

## Constraints
- The update leaves an existing configuration alone on purpose; that stays
- The guide's commands work when pasted into an ordinary shell

## Backlog
This task closes "The upgrade steps end in a failing validate and leave new agent links uncommitted", "cwf-init's commit step stages nothing when the tool-check is declined", "README and INSTALL ask for Git 1.7+, which is older than CwF can run on" and "Old script installs fail validate on permissions with no documented fix". "Small faults a new CwF user meets on the first day" stays open without its first item (FR4). Method 1's own install commit leaves the links out, as the first of these entries says; init's commit, which follows it, takes them in, so that command stays as it is.

## Decomposition Check
No signal triggered: one guide, one skill and one message.

## Acceptance Criteria
- [x] AC1 (FR1): in a new repository, after each of the script install by both methods and the two manual methods, following init's steps with the tool-check declined, and once with it accepted, leaves `git status` with none of CwF's files. A skill, an agent and a rule of the user's own under `.claude/` stay unstaged. With a private hook in `.git/hooks/`, the moved hook is not in the commit, init's steps name it, and the rest is in the commit
- [x] AC2 (FR1): a clone of that commit passes `fix-security` and holds every `cwf-*` link
- [x] AC3 (FR2): after an update that adds one agent and removes one skill, the staging step leaves `git status` with none of CwF's files, and an uncommitted skill, agent and rule of the user's own stay unstaged, and so does a moved hook that init left out. From an install whose links git does not hold, and from one whose links it does, each undo leaves exactly the links of the release before, and `fix-security` passes; a left-out moved hook is in place afterwards. After Method 1's remove steps, git holds no `cwf-*` link
- [x] AC4 (FR3): what the step says, done in a project with no `versioning` block and in one whose block lacks `major_minor`, makes that `validate` line go away, and the step says to check the value and commit the file
- [x] AC5 (FR4): the command that the guide gives, run in a fresh project with only `a-` committed, prints the line for the user to run; the text states the refusal and that the confirmation skips review
- [x] AC6 (FR5): `g-` lists each version-dependent git option in the scripts with its release, from git's release notes, and why any later than the stated figure does not count
- [x] AC7 (FR6): `fix-security` on a tree with nothing to repair, in a project whose `validate` fails, does not print `validate: OK`, and its closing line names what it checked
- [x] AC8 (FR7): the guide's update steps name the open task's branch, and its migration section says which tasks it sees

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The acceptance criteria are met; see `g-`.

## Lessons Learned
Committing a file that was untracked changes the undo and removal steps too.
