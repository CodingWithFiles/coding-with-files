# Check fresh installs and updates before release - Implementation Execution
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Answer
**Fresh installs and updates from v2.0.328 and v1.1.307 work, and the project can be used afterwards. They are not clean, and two security faults should be fixed before the release**: every install and update deletes the user's own `Read(...)` deny rules and `sandbox` settings without saying so (F1), and after a manual install, or in a fresh clone on another computer, the read-only limit on CwF's own reviewers is off (F5). F1 is not new, since the older releases do it too. CwF's release check refuses to publish while either is open.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## The trials
Code under test: `321aaf4e`, given the tag `v2.0.350` in a scratch copy only. Each trial ran in a box of its own: user `user`, home `/home/user`, host `trial`, no network, umask 022, git 2.43, Perl 5.38. The real home does not exist in a box. The project had one source file, its own `CLAUDE.md` text, a `.gitignore` line, a pre-commit hook, two deny rules (`Bash(rm -rf:*)`, `Read(./.env)`) and a `sandbox` block.

### Fresh installs

| Part of "working" | `script-tree` | `script-copy` | `manual-tree` | `manual-copy` |
|---|---|---|---|---|
| Install commands | pass | pass | pass | pass |
| `/cwf-init`'s commands | step 8 fails (F3) | step 8 fails (F3) | step 8 fails (F3) | step 8 fails (F3) |
| Files the same as the release's | 277 of 277 | 277 of 277 | 277 of 277 | 277 of 277 |
| 11 hooks, 50 permissions, 16 deny rules, none for an owner-only command | pass | pass | pass | pass |
| `validate` | OK | OK | OK | OK |
| Agent-scope, the read-only limit on CwF's reviewers | set up | set up | absent (F5) | absent (F5) |
| `cwf-manage status` | pass | pass | exit 1 (F4) | exit 1 (F4) |
| The user's own hook still runs, `CLAUDE.md` text kept | pass | pass | pass | pass |
| The user's own settings kept | 2 lost (F1) | 2 lost (F1) | 2 lost (F1) | 2 lost (F1) |
| First task, `a-` committed, `b-` review started | refused until the owner confirms (F4) | the same | the same | the same |
| Review opens after the confirmation | pass, but the `b-` already committed is waived, not reviewed (F4) | not tried | not tried | not tried |
| **Clean?** | **no** | **no** | **no** | **no** |

### Updates

| Part of "working" | `from-328` | `from-307` |
|---|---|---|
| Before | v2.0.328; task 1 closed and squashed; task 2 open in a review of `b-` | set up with v1.1.257, updated to v1.1.307; task 1 squashed; task 2 open, `b-` begun |
| Update with task 2 checked out (copy) | pass; only F1 lost | pass; only F1 lost |
| Update on `main` | pass; only F1 lost | pass; only F1 lost |
| Upgrade steps as written | pass | step 3 leaves two new links out, step 6 `validate` exits 1 (F2) |
| Files, hooks and rules as in a fresh install | pass | pass |
| Agent-scope | set up | set up |
| `main` merged into task 2's branch, `validate` | OK | OK once F2 is dealt with |
| Task 2 goes on | its round opens, no confirmation | after the migration, refused until the owner confirms, then opens |
| New task 3 from `main` | its round opens, no confirmation | refused until the owner confirms, then opens |
| **Clean?** | **no**, F1 only | **no**, F1 and F2 |

"Only F1 lost": 67 items of the user's work were compared in `from-328` and 75 in `from-307`: the task files on both branches and in the working tree, settings, tool-check settings, the hook, `CLAUDE.md`, `.gitignore` and the task stack. Two differed.

`next-num` offered 2 for the new task on `main` in `from-307`, because task 2 was on its own branch. CwF works on one open task at a time, so this is expected. The number 3 was given by hand.

The two confirmations after the update from v1.1.307 are what `INSTALL.md` step 8 announces. The control in `from-328` shows that a project already on sealed review needs none: under v2.0.328 a second task opened its round without one.

### The migration (`from-307`, on task 2's branch)
- The report listed both tasks as v2.1: 14 changes for task 1; 10 for task 2, with one item to judge, its unfinished `b-`
- `b-` was finished under v2.1 with its ordinary command, and the item was then settled
- The mechanical commit changed 22 phase and review files, and the records list exactly those 22. The changed lines are the version headers and the review headings, plus the two `blank` records
- `validate` is OK, a second run finds nothing to do, and task 2's `c-` reaches its review

### The owner's confirmations
Four, in one sitting: `script-tree`, `from-328` before its update, and `from-307` for tasks 2 and 3 (the second in a copy). Each was accepted at once, and each review then opened.

## Faults
None stops a new or updated project from being used.

| | Fault | Whom it affects | Block the release? | Backlog entry (new) |
|---|---|---|---|---|
| F1 | The user's `Read(...)` deny rules and `sandbox` block are deleted, with no message | Anyone who has either, at every install, init and update; v1.1.257, v1.1.307 and v2.0.328 too | **Yes** | "Installing or updating CwF deletes the user's own Read deny rules and sandbox settings" (security impact Medium) |
| F2 | After the upgrade steps, `validate` fails for want of `versioning.major_minor`, and new agent links are not committed | Projects set up with v1.1.307 or older | No: the message gives the fix. Worth a line in the guide first | "The upgrade steps end in a failing validate and leave new agent links uncommitted" |
| F3 | `/cwf-init` step 8 stages nothing when the tool-check is declined | Every fresh install that takes the default | No: Git's message is plain and the agent can recover. Small to fix | "cwf-init's commit step stages nothing when the tool-check is declined" |
| F4 | The first review's refusal is not in the guide, nor that the confirmation waives a `b-` already committed; the template uses a deprecated key; `status` after a manual install; "corrupt task stack" on a branch switch | New users mostly | No | "Small faults a new CwF user meets on the first day" |
| F5 | The manual steps never set up agent-scope, so CwF's reviewers can run any Bash command the session allows. Nothing says so | Every manual install and every fresh clone, on a computer where no script install or update has set it up | **Yes**: small, but the fix must reach clones too | "A manual install leaves CwF's reviewer agents without their read-only Bash limit" (security impact Medium) |

### Commands that show each fault
`<source>` is a clone of CwF with the release tag, `<tag>` that tag. In a new box each time.

- **F1**: in a new repository, commit a `.claude/settings.json` with `Read(./.env)` under `permissions.deny` and a `sandbox` block. Run `CWF_SOURCE=file://<source> CWF_REF=<tag> bash install.bash`, then `git diff .claude/settings.json`: both are gone. The same after `cwf-manage update <tag>`
- **F2**: install v1.1.307, copy `.cwf/templates/cwf-project.json.template` to `implementation-guide/cwf-project.json` as its init does, commit, run `cwf-manage update <tag>` and then steps 3, 5 and 6. `git status --short` shows two untracked links under `.claude/agents/`; `validate` exits 1
- **F3**: after any install, run init's steps without step 7b, then its step 8 `git add` line: exit 128, `.cwf/tool-check/` does not match, nothing staged
- **F4**: after an install and init's commands (init sets up the git hooks), create a first task, commit `a-`, commit `b-` with `cwf-seal work`, then `security-review-changeset --phase-stem=requirements-plan`: refused; after the confirmation it opens with the two warnings. Run with only `a-` committed, it prints the same line, so the owner can confirm before there is a `b-` to waive. `cwf-manage status` after either manual install: exit 1. With a task open, `git checkout main`: the "corrupt" message
- **F5**: after either manual install and init's commands, `.cwf/scripts/hooks/pretooluse-bash-tool-check --check` shows all three agent-scope layers as `absent`. After a script install the user-global one is `ok`. Clone that project for another user: all `absent` again, and `validate` says OK. `cwf-manage update <tag>` in the clone sets it up

### Does the guide tell a user with an open task what to do?
Two questions from the design.
- **The branch handling around an update**: no. Step 5 says only "once the upgrade commit is on your working branch". That `main` is then merged into the open task's branch came from the trial's design. The guide does say to repair modes after a later checkout
- **Reaching an open task on another branch for the migration**: no. Step 7 and the migration section do not say that the migration sees only the tasks on the branch where it runs

Both are added to the entry for F2.

## Not tried
- Rolling back, removing CwF, and the undo steps
- The user's own surroundings: the privacy scanner set up, a global git configuration that matters (hooks path, line endings, signing), another operating system, another umask
- Whole Claude Code sessions: the skills' commands were run, not the skills by an agent
- What follows the confirmation in the other three fresh installs
- The migration as a task of its own, with older or larger tasks
- Updates from releases other than these two, and through a real network source

## Step Results

### Step 1: The box and the source
- **Actual**: as planned. The start-up check shows only system folders, `/src`, `/work`, `/tmp` and `/home/user` mounted, one loopback interface, and ordinary git, Perl and hooks
- **Deviations**: the list of the real home's files was taken after the dry runs, before the recorded trials. Two files on it had changed since the first box was made: the bookkeeping of the skills that Claude Code synchronises, which a session writes itself

### Step 2: The checks, each shown to fail first
- **Actual**: laid-down files, hooks and rules: 9 planted differences, 9 reported. The user's work: 11 planted, 11 reported, and none when nothing was planted. The migration: a line taken out of a record is reported. An empty list is refused in all of them
- **Deviations**: the user's-work and migration checks were planted after the trials, not before

### Step 3: The four installs
- **Actual**: the table above
- **Deviations**: none

### Step 4: Prepare the update trials
- **Actual**: as planned. Every phase of task 1 closed under v2.0.328, and its squash verified. The control passed
- **Deviations**: none

### Step 5: The updates
- **Actual**: the tables above
- **Deviations**: `--write` was also run once while task 2's item was open. It left task 2 alone and wrote task 1, before the judgement commit; so `validate` reported task 1 until the mechanical commit. That was the trial's order, not the documented one

### Step 6: The owner's commands
- **Actual**: four, as agreed
- **Deviations**: one sitting, not two, because nothing in `from-307` depended on the first two

### Step 7: Record and answer
- **Actual**: this file, and five backlog entries
- **Deviations**: agent-scope's result was measured but first left out of this file. The review found it, and that clones are affected too, which was then tried in a new box

**Trial mistakes, corrected and run again in new boxes**: the older release's guide has no `.gitattributes` line; the task stack was not set again after the update to v1.1.307; the user's settings were put back too early in the fresh installs.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed; AC6's comparison and AC5's second run are `g-`'s
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] The faults have backlog entries. Finding them is this task; fixing them is not

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See the answer and the tables above.

## Lessons Learned
Write the tables from the checks' output, line by line. One result was measured and left out.
