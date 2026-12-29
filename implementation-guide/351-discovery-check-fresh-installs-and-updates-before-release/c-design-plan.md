# Check fresh installs and updates before release - Design
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2

## Goal
Say where each trial runs, what it starts from, who runs each step and what is recorded, so that a result can be trusted and repeated.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- Task 313's method stays: one scratch copy as the only source, tasks made by a release's own helpers, runtime files made by the install's own tools, one record row per step.
- Task 313's trust boundary (checks before each command the owner ran in their own shell) goes. The owner's commands now run inside the trial's box (D1), which reaches nothing of theirs.
- CwF itself: nothing changes. Faults are recorded only.

### D1: Each trial runs in a private box
- **Decision**: every command of a trial, the owner's included, runs under `bwrap`, with every namespace its own and so no network. The box starts with an empty root and holds only:
  - `/usr` and `/etc/alternatives`, read-only, with the usual links `/bin`, `/lib` and `/lib64` into `/usr`
  - its own `/dev` and `/proc`
  - a made-up `/etc/passwd` and `/etc/group`, naming one user, `user`, with home `/home/user`
  - the source copy (D2), read-only, at `/src`
  - three folders of the trial's own, at `/work`, `/home/user` and `/tmp`. `/tmp` is kept between commands, because CwF keeps a review's state there
- The host name and the git identity are made up. The environment is cleared, then set to `HOME`, `PATH`, `LANG=C.UTF-8` and, where a step needs them, the installer's variables. The umask is 022, a common default.
- **Rationale**: some CwF code finds the home directory from the user database, so setting `HOME` is not enough. Here the real home does not exist, whatever way a program looks for it. The names in the output are made up, so what is kept has no private details to remove.
- **Checked**: a probe ran this box. It showed the made-up user, host and home, and only that home under `/home`. It cannot start inside Claude Code's sandbox, which refuses a second one, so the launcher runs outside that sandbox. The box is the narrower of the two for a trial.
- **Before the first trial**, inside the box: `git` and `perl` run, a `#!/bin/sh` git hook fires, `/dev/null` opens, and `/home` and the list of mounts are printed for the record.
- **The terminal**: the agent's commands get none. The owner's shell shares theirs; the kernel here refuses a program that tries to type into its terminal, and the launcher checks that setting before it opens a shell.
- **Trade-offs**: Correct (security) over Simple: one launcher script. Lost: a user's real environment, such as a privacy scanner or their own global git config. Both go on the "not tried" list.

### D2: What is under test, and the one source
- **Decision**: the current code is `321aaf4e`, the tip of `main`; this task's branch adds only its own phase files and a backlog edit. `/src` is a clone holding `main` and the release tags, with one local tag at that commit, `v2.0.350`, the version its own configuration names. A trial names that tag, as a user would.
- **Trade-offs**: Correct over Efficient: if `main` moves before the release, the answer holds for `321aaf4e` only, and says so.

### D3: The project a trial starts from
- **Decision**: a small git repository with one commit by the made-up user: a source file, a `CLAUDE.md` with text of its own, a `.gitignore`, a `.claude/settings.json` with a `Read(...)` deny rule, a `Bash(...)` one and a small `sandbox` block of the user's own, and an executable `pre-commit` hook in `.git/hooks/` that adds a line to a log. The installs and the updates use the same one.
- **Rationale**: an install into an empty repository would miss a clash with files a user already has, and it is the same work.
- **Trade-offs**: Correct over Simple. An install that fails because of these files is run once more in a repository without them, to tell the causes apart.

### D4: The trials
| Trial | Starts from | Then |
|---|---|---|
| `script-tree` | the project | the install script, default method |
| `script-copy` | the project | the install script, file copy |
| `manual-tree` | the project | `INSTALL.md`, Method 1 |
| `manual-copy` | the project | `INSTALL.md`, Method 2 |
| `from-328` | the project with `v2.0.328`, default method | upgrade steps 1–8, without 4 and 7 |
| `from-307` | the project with `v1.1.307`, file copy | upgrade steps 1–8, without 4 |

- **After every install**: `INSTALL.md`'s "Post-Install Setup" and "Verification", in order. `/cwf-init`'s steps are read from the *installed* copy of that skill and followed. A starting release uses its own copies. The answers a user would give are the defaults, and yes to registering permissions.
- **After every install and update**: the "working" check (D6).
- **Step 4** (restart) is an allowed substitution. **Step 7** (migration) has nothing to do in `from-328`, whose tasks are already v2.2.
- **Trade-offs**: none beyond D1.

### D5: What the update trials hold beforehand, and on which branch
- **Both**: a finished task, number 1, squashed onto `main` with its checkpoints branch kept; an open task, number 2, on its own branch from `main`, on the task stack; tool-check turned on by the release's own `tool-check-seed`; and the project's own files (D3), committed where git tracks them. What the starting release did with the user's hook is part of the "before" state.
- **Two moments to update**: a user updates between tasks or in the middle of one, so each trial does both.
  - *In the middle*: a copy of the prepared project is updated with the open task's branch checked out. The user's work (D6) is compared straight after, before any switch, because a switch rebuilds the task stack and would hide its loss. The copy is then discarded.
  - *Between tasks*: everything else, as follows.
- **Branches** between tasks, the same in both trials:
  - the update runs and is committed on `main`, with a subject that does not start `Task `, which CwF would take for a task's squash
  - the new task (D6), number 3, branches from `main`, so the commit before it is the finished task's squash or the upgrade. The number is given: `next-num` sees only the checked-out tasks and would offer 2 again. What it offers, and whether a user is warned, is recorded
  - `main` is then merged into the open task's branch, which keeps the commit ids its files name. In `from-307` the migration runs there, where both tasks are present
  - **a substitution**: step 7 asks for the migration to be a task of its own. That task would need its own reviews or more of the owner's commands, so here it is not one. Whether step 7 says how to reach an open task on another branch is judged
  - after each switch or merge, `fix-security` is run before `validate` is judged, as `INSTALL.md` directs
  - whether `INSTALL.md` tells a user any of this is itself recorded
- **`from-328`**: the finished task needs the owner's one confirmation before the update. That release takes a confirmation as the tip of both review chains, and a phase then closes only if nothing has changed since. So every phase file, `j-` included, is first committed reading Finished, with any change to `CHANGELOG.md` and `BACKLOG.md`. After the confirmation come only the checkpoint commits and the squash.
  - **Read from the code, not yet run.** If a phase still refuses, the trial stops there and the owner is asked before any further command.
- **`from-307`**: the project is first installed with `v1.1.257` by file copy, and both tasks are made there with its helpers, so they are v2.1. Its own `cwf-manage update v1.1.307` then brings it to the starting release, which stays a file-copy install. That is how a real user of `v1.1.307` comes to hold v2.1 tasks, and every commit their files name is real. The open task has its `b-` phase begun and not finished.
  - A fault that `v1.1.257` could have caused is run again from a plain `v1.1.307` install: the extra run that FR2 allows. If the fault shows only after a start confirmation, it is recorded as "cause not separated", or the owner is asked first: no command is left for it.
  - If that first update fails, the tasks are fetched with git from a separate `v1.1.257` project instead. The failure is noted, but is not a fault of the current code.
- **Trade-offs**: Correct over Efficient: about half the work is preparing these two projects. A project holding only new tasks would show less than FR3 and FR4 ask.

### D6: The checks
**Working CwF**: each part in b- has one check, run every time.

| Part | Check |
|---|---|
| validates | `cwf-manage validate` exits 0 |
| files laid down | the four CwF folders are compared by content with the tagged commit, using the source-to-target mapping in `install.bash` (`CWF_PAIRS`); the files CwF makes at run time are listed apart |
| version | `cwf-manage status` names `v2.0.350` |
| protections | the hooks, with their events, and the permission rules that the release ships are listed once from its own files, without the tool that registers them; each is in `.claude/settings.json`. Only then is `cwf-claude-settings-merge` run again, and it changes nothing. Agent-scope reads as set up in `pretooluse-bash-tool-check --check` |
| real use | create a task by `/cwf-new-task`'s commands, write `a-` and commit it, write `b-`, then run the commands up to the opened round |

- **Known by reading**: the manual steps never set up agent-scope, and `INSTALL.md` does not say so. Like the missing version record, it is recorded once as a fault of those steps.
- That `--check` command says its output is not for an agent, as it can hold a project's rule text. The script keeps it in a file and passes on only the agent-scope state and the exit status.
- A refused start is judged as b- "Start confirmation" says. No reviewer is launched: an opened round is the end point.

**The user's work** (FR3), compared before the update and after it, and before any migration: content of the finished and the open task's files, with the mode as git records it, the user's settings entries, their tool-check settings, the hook (and whether it fires on a commit), their text in `CLAUDE.md`, and the task stack.

**The migration** (FR4):
- its first report lists both tasks as v2.1
- the changes it makes are compared with its own record, and any not listed there is a fault
- `validate` then passes and names no v2.1 task
- the open task goes on: its next phase is written and its review round opened, a start confirmation counting as above

**The checks themselves**: most pass by finding no difference. So each comparison is first run on a copy with a planted difference, which it must report, and on an empty list, which it must refuse.

### D7: Who runs what
- **The agent** runs everything except the start confirmation.
- **The owner** runs four at most: in `script-tree`, in `from-328` before the update, and up to two in `from-307`. For each, the agent gives one short line. It opens a shell inside that trial's box and shows the refusal CwF printed there, and the owner runs the line CwF gives. That tries the message as a user would meet it.
- **Copies around each owner step**: the trial's three folders are copied just before it and just after. An error in a script, an extra run or a fault to reproduce then starts from a copy, and the owner is not asked twice for the same thing.
- **Trade-offs**: Correct over Efficient: the owner types in their own terminal, and the trials wait for it. The runs are ordered so that all the confirmations but the one before `from-328`'s update can be done in one sitting.

### D8: Records
- `f-`: one table per trial, one row per step: the step in `INSTALL.md`, what happened, and as expected or not. Then the verdict for each part, the faults, and the answer.
- Each fault has its commands, using `<source>` and `<project>` for paths, and says how `<source>` is made: a clone, then the local tag. If the commands touch the home directory, or the box could have caused the fault, the record says so. A fault found after an owner step names that step.
- `g-`: each fault is reproduced in a fresh box from its record alone, or from the copy taken after the owner step it names. AC6 and AC7 are checked.
- Raw output stays in the task's scratch folder and is not committed.

## System Design
### Component Overview
- **Launcher**: starts a box for a named trial, for one command or as a shell. It holds D1 and nothing else.
- **Source copy** (`/src`): read-only in every box.
- **Trial scripts**: one per trial, so that the trials that need no owner step run at the same time and any of them can be run again.

### Data Flow
1. Source copy and project → a trial's `/work`.
2. Trial script → box → output in the trial's folder.
3. Output → the tables in `f-` → faults → backlog entries and the answer.

## Interface Design
None: no shipped interface changes.

## Constraints
- The start confirmation is the owner's alone. No script made for this task holds or runs it.
- The box needs `bwrap` and must start outside Claude Code's sandbox.
- **Second check of the home directory (AC6)**: names, sizes and times are listed before and after, not contents. The agent is barred from the privacy scanner's trust files, so those are left out. For them the evidence is the box alone.

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no; two concerns, as in b-
- [ ] **Risk**: no; the box contains it
- [x] **Independence**: as in b-, one method and one answer

## Validation
- [x] The box was tried
- [ ] Design review completed

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The assumption about phases closing after a confirmation held.

## Lessons Learned
A box with no real home removes the checks that a merely redirected home would need.
