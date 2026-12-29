# Check fresh installs and updates before release - Requirements
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Check fresh installs and updates before release.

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
Correct over Efficient, by about 3×: a trial that ends in real use of CwF costs more than reading an exit status, and is the only kind that answers the question. Useful over completeness: two starting versions, not every tag.

Owner's strikes: none

## Definitions
- **Current code**: one commit of this repository, the same in every trial, named in the record.
- **Working CwF**, each part judged on its own, so that one failure does not hide the rest:
  - `cwf-manage validate` passes
  - the files laid down are those of the current code
  - `cwf-manage status` reports the current code's version
  - the hooks and permission rules that the current code ships are registered, and agent-scope is reported as the installer is meant to set it
  - a user can create a task, commit its `a-` phase, and open a review of its `b-` phase, directly or after the confirmation described next
- **Start confirmation**: CwF refuses to open the first review where no earlier task was closed under sealed review, and prints a command for the owner to run. This part of "working" is met if the message gives that command, the command works, and the review then opens. It is a fault if `INSTALL.md` does not describe the refusal for that situation; by reading, it does not for a new install. Where it is expected, and who runs it (the owner has agreed to these, four commands at most):
  - fresh installs: expected in all four. The owner runs the command in one; the other three stop at the refusal and are judged on its message.
  - the update from `v1.1.307`: expected for the new task, and possibly again for the older open one. The owner runs both. A second refusal is judged by the same rule as the first.
  - the update from `v2.0.328`: not expected, because that release's users have a task closed under sealed review. The trial's finished task is closed that way before the update, by one command from the owner. A refusal after the update is then a fault.
- **Cleanly**: following only what `INSTALL.md` says, in its order and with only the substitutions listed under Constraints, the user ends with a working CwF. Every command ends as the document says it will, a refusal it describes included. Each warning says what it is about and what to do, if anything.
- **Clean migration**: `validate` passes and reports no v2.1 task left, except any that the document says stay. Every change to a task is one the migration's own record lists or an edit the document asks for. The open task can be continued, a start confirmation counting as above.

## Functional Requirements
### Core Features
- **FR1 — fresh installs** (named by the owner): each documented way to install the current code into a repository that has never had CwF is tried, and judged clean or not. The ways are: the install script with its default method, the install script with file copy, and the manual steps for each of those two methods. The manual steps are known, by reading, to write no version record, so `status` fails after them; that is recorded once as a fault.
  - *Dropped — purpose*: a new user's first contact goes untried in the state it will be released; the tests check the script's steps, not the documented path to a first task. *Task*: half the question
- **FR2 — updates** (named by the owner): the documented update to the current code is tried from each of these releases, and judged clean or not. The owner chose recent releases only.
  - the latest release, `v2.0.328`, installed with the default method
  - the last 1.1 release, `v1.1.307`, as a file-copy install, reached by updating a `v1.1.257` one so that it holds FR4's tasks

  A fault that could come from either the release or the method gets one more run to tell them apart.
  - *Dropped — purpose*: existing users could be left with a broken install that the next release cannot repair, because the old updater does the work. The last rehearsal, Task 313, began only from `v2.0.308` and a later commit, both with the default method. *Task*: the other half of the question
- **FR3 — the user's work survives an update**: in each FR2 trial, these are present before the update and unchanged after it, or the change is one the document names: a finished task, an open task, the user's own settings (their own deny rule among them), a git hook of their own, their own text in `CLAUDE.md`, and the task stack. Those that git tracks are committed first, as `INSTALL.md` asks. The hook passes if it still fires.
  - *Dropped — purpose*: an update could pass every check and lose something of the user's; no existing test starts from a real older release with all of these. *Task*: "cleanly" would mean only "exits 0"
- **FR4 — old phase files migrate**: after the update from `v1.1.307`, the documented v2.1 to v2.2 migration is tried on one finished and one open v2.1 task, and judged clean or not. `v1.1.307` already makes v2.2 tasks, so these two are made with `v1.1.257`, the last tagged release that makes v2.1 ones, and are in the project before its update. They are also FR3's two tasks for that trial. A phase that is open is finished under v2.1 first, because the migration refuses a task whose reviewed phase was begun and not finished.
  - *Dropped — purpose*: an update leaves v2.1 tasks usable, so the release question can be answered without it; but Task 343 changed how the migration reads a repository, after it was last tried from end to end. *Task*: one documented upgrade step (step 7) stays untried. Cost: one more install and update, before the trial begins
- **FR5 — faults are usable**: each fault is recorded with the commands that reproduce it, whom it affects, and whether it should block the release. Each one worth fixing gets a backlog entry, or is matched to the one it already has. The record ends with a plain answer to the owner's question and a list of what was not tried.
  - *Dropped — purpose*: the owner cannot decide on a release from the raw output. *Task*: nothing to hand over

**When a trial stops part-way**: record the fault, then follow the route `INSTALL.md` gives for that failure and judge that too. If the trial still cannot go on, what depends on it is marked "not reached, because of" that fault. That meets its criterion, and goes in the answer.

### User Stories
- **As the** owner **I want** to know which install and update paths fail, and for whom, **so that** I can release or hold
- **As a** user of an older release **I want** the documented update to work the first time **so that** I need not repair my repository by hand

## Non-Functional Requirements
### Security (NFR4)
- A trial neither reads nor writes the CwF, git, Claude or privacy-scanner files of the real home directory, however a program finds that directory, and it changes nothing in this repository or in any other project. Where a read cannot be prevented, the record names it and what it could have changed.
  - *Dropped — purpose*: a check made to protect users could damage the owner's own setup. *Task*: that setup could decide a trial's result unseen. Some CwF code looks up the home directory without using `HOME`
- What is kept in the task's record holds no private details of the computer the trials ran on: user name, host name, home path, git name or email. Commands that reproduce a fault use placeholders for local paths.
  - *Dropped — purpose*: the record is published with the release. *Task*: the privacy check refuses only the terms it knows

## Constraints
Allowed substitutions, each noted in the record and none a fault in itself:
- Nothing is pushed or tagged, so a local copy of this repository stands in for the released source. A tag for the current code exists only in that copy. `INSTALL.md` asks for a released tag and no local commits
- The agent runs the steps that `INSTALL.md` gives to the user's own terminal
- The migration is not run as a task of its own, as step 7 asks: that task would need its own reviews or more of the owner's commands
- No Claude Code session runs inside a trial: the restart step is skipped, and skills are tried through the commands they run

Not tried, and named in the answer:
- the download from GitHub
- a user's own surroundings: a privacy scanner, a global git configuration, a system other than this one
- updates from releases older than `v1.1.307`, `git subtree` installs among them, and the recovery steps for the oldest, by the owner's choice
- the migration as a task of its own, which is how step 7 describes it
- rollback, removal and the undo steps, except where a trial's own failure leads to one
- what follows the start confirmation, in the three fresh installs where the owner does not run it

Other constraints:
- Faults are recorded, not repaired
- Task 313's design is the method to reuse: a scratch copy as the only source, tasks made by a release's own helpers, and a record per step

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no; two concerns
- [ ] **Risk**: no
- [x] **Independence**: installs and updates could be tried separately, but share one method and one answer

One signal, so no subtasks.

## Acceptance Criteria
- [x] AC1 (FR1): four recorded installs, each part of "working" judged, and each install judged clean or not
- [x] AC2 (FR2): two recorded updates, one by each method, judged the same way
- [x] AC3 (FR3): for each update, every listed item is compared before and after, and each difference is explained or recorded as a fault
- [x] AC4 (FR4): one recorded migration, whose own report lists both tasks as v2.1 before anything is written, judged clean or not
- [x] AC5 (FR5): each fault can be reproduced from its record alone, and says whether it blocks
- [x] AC6 (NFR4): the record shows that a trial could not reach the files NFR4 names in the real home directory, or names each it could. As a second check, those that a running Claude Code session does not itself write (settings, instructions, skills, agents, rules and hooks, and the CwF and git files; not the privacy scanner's trust files, which the agent may not read) are the same after the trials as before, and so is this repository apart from this task's own files
- [x] AC7 (NFR4): what is kept is searched for each private detail NFR4 lists before it is committed, and none is found

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1 to FR5 and AC1 to AC7 are met; see `f-` and `g-`.

## Lessons Learned
Saying what "working" and "cleanly" mean first made each verdict a comparison, not an opinion.
