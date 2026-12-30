# Install and update fixes - Design
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Template Version**: 2.2

## Goal
Settle the commands and wording that meet FR1–FR7, using plain git commands in the guide and the skill, with no new helper.

## Key Decisions
### Existing code (from a-)
- `/cwf-init` step 8: its staging block changes; the commit, and the rest of the skill, stay
- `INSTALL.md`: update steps 2, 3, 5, 6 and 7, both undo sections, the migration section, the Git prerequisite, Method 1's remove block and the post-install steps change. The four restore lines of the uncommitted undo stay byte for byte, because `cwf-manage` prints the same lines and a test compares them
- `README.md`: one figure changes
- `.cwf/scripts/cwf-manage`: the closing line of `fix-security` changes (D9), and so does the text around the restore lines, which speaks only of deleted links and does not name a moved hook (D4, D11). The four restore lines stay
- `t/cwf-manage-fix-security.t`: the assertion that a dry run does not print the live ending follows the new wording
- `script-hashes.json`: the one entry for `cwf-manage`

### D1 — Links are named by pattern (FR1, FR2)
- **Decision**: stage the links with three quoted git patterns, `':(glob).claude/skills/cwf-*'` and the same for `rules` and `agents`. Git, not the shell, expands them, so one command takes in added, changed and deleted links. The `glob` form does not cross a `/`, so a file named `cwf-…` inside the user's own skill is not matched.
- **Not chosen**: a command that stages them. It would be a new helper to record, test and keep, for one line.
- **Trade-off**: the pattern is harder to read than a path. `cwf-*` is CwF's own namespace: the installer refuses a user's regular file there.

### D2 — One `git add` per group, and a group that is absent is skipped (FR1)
- **Decision**: init's step 8 uses the guide's rule: a `git add` that names a missing path stages nothing, so what always exists goes in one line, and what may be absent has a line of its own that may fail: `.cwf/version`, `.gitattributes`, `.githooks`, and the links where the project ignores `.claude/`. The tool-check settings need no line: they are under `.cwf/`.
- **Not chosen**: `git add -A` with exclusions. It takes in whatever else the user has in the tree.
- **Trade-off**: more lines, and an agent must not stop at an expected failure. The skill says which lines those are.

### D3 — A moved hook stays out, and git lists it (FR1, FR2)
- **Decision**: the `.githooks` line excludes `':(exclude,glob).githooks/*.d/50-repo-default'`, in the skill and in the guide. `git status --short -uall` on the same pattern then lists each moved hook that git does not hold, and the text says: read it, then commit it yourself if it holds nothing private; until then it runs only in this checkout, not in other worktrees or clones. The agent names the paths and does not print the contents.
- **Trade-off**: a hook that the user is happy to share takes one more command, and until then it no longer runs in other worktrees, where it did run from `.git/hooks/`. A moved hook that is already in git and has been changed since is left out as well; the same `git status` line shows it.

### D4 — After an undo, the links are made again (FR2)
- **Decision**: a short block in "Undoing an uncommitted upgrade" creates the three directories under `.claude/` if git has removed them, deletes the `cwf-*` links, makes one for each `cwf-*` entry that `git ls-tree HEAD` lists in the three directories, and resets those patterns in the index. "Undoing a committed upgrade" and the text `cwf-manage` prints with the restore lines point to it. It replaces "remove any link the update added, and restore any it deleted" and the false "the links are untracked".
- **Why it works in both cases**: the links are fully determined by the restored directories, and at that point `HEAD` is the restored release. Where git holds the links, the result equals `HEAD`; where it does not, they are untracked again, as before the upgrade.
- **Not chosen**: `git checkout HEAD` on the links. It restores nothing where git never held them, and that is most projects today. "Method 1"'s three loops: with a directory missing, Bash makes a dangling link and zsh stops, so each would need a guard.
- **Trade-off**: one dense line that does not look like the install steps, for one procedure without cases or shell patterns.

### D5 — Removing takes the links out of git (FR2)
- **Decision**: Method 1's remove block gains a `git rm --ignore-unmatch` on the three patterns. The `rm -f` stays for links that git does not hold.
- **Trade-off**: none beyond the line.

### D6 — `validate` and the missing version key (FR3)
- **Decision**: step 6 names the line `validate` prints and gives `cwf-version-seed --fresh` for a configuration with no `versioning` block; with a block but no key, the value is set by hand, as the message says. Then: check the value, commit the file.
- **Trade-off**: two sentences about one key, against a step that ends in an unexplained failure for every project set up on `v1.1.307` or older.

### D7 — The first confirmation (FR4)
- **Decision**: a short numbered step after `/cwf-init` in "Post-Install Setup": the first task's first review is refused until the user confirms its start once; this accepts everything committed so far without review; so confirm once the task plan is committed and before the requirements are. It gives the command that prints the line, and points to update step 8 for what to check.
- **Trade-off**: the user learns one CwF command early. The alternative is a first plan that is never reviewed.

### D8 — Git 2.31 (FR5)
- **Decision**: both files say 2.31, the release that brought `rev-parse --path-format` and `--diff-merges=<how>`. The guide's words only; the installer does not check.
- **Not chosen**: a check in the installer. It is a new refusal for a case nobody has reported.
- **Trade-off**: a user with an older git meets git's own error.

### D9 — What `fix-security` says (FR6)
- **Decision**: the closing line ends `recorded files: OK` in place of `validate: OK`. The rest of the line stays.
- **Trade-off**: one test asserts that a dry run does not print the old ending; it is changed to refuse the new one, and the live run gets an assertion of its own.

### D10 — An update with a task open (FR7)
- **Decision**: step 2 says to update between tasks, or, with a task open, to run steps 2 and 3 on that task's branch. The upgrade commit is then part of the task: its review sets the release's own files aside, and it reaches the trunk with the task's squash. The migration section says that it sees the tasks on the current branch only.
- **Not chosen**: updating on the trunk and merging it into the task's branch. The task's squash then has another parent than the start its seals record, so the next task's start is refused. A rebase has the same fault sooner.
- **Shown by a trial**: `v2.0.328` with a second task's requirements round open, updated on that task's branch. The round opened again, with 97 of the release's files set aside and only the task's own five to review.
- **Undoing it**: steps 5 and 6 are run on the task's branch, before the task closes, so a bad upgrade is reverted as its own commit. Later the upgrade is inside the task's squash, so the committed undo says to stop where the commit also holds other work.
- **Trade-off**: the trunk gets the release only when the task lands, and after that the upgrade cannot be reverted alone.

### D11 — A left-out moved hook survives an update's undo (FR2)
- **Decision**: step 2's advice to commit or stash changes to `.githooks/` excepts a moved hook that is kept out of git. The undo tells the user to save the hook parts of their own among those that `git status --short -uall -- .githooks` lists, a `50-repo-default` included, and to copy them back, with their mode, after the check line. The release's scripts have run by then, so it adds: read each part before you put it back, and compare a `50-repo-default` with `.git/hooks/<hook>.cwf-moved`; leave out what you do not recognise.
- **Where**: the guide, and `restore_block` in `cwf-manage`, the one function behind both places that print the restore lines (the sha256 refusal, and the refusal of a release that carries a kept path). The save advice moves there from the first of them, with the pointer to the link lines, so both print the same. `-uall` is needed because git otherwise names only the directory.
- **Not chosen**: an `-e` for the hook in the fixed `git clean` line. A part that a refused release planted under that name would then survive the restore unread.
- **Trade-off**: the user does it by hand. `<hook>.cwf-moved` normally survives as a second copy.

### D12 — Another checkout with links of its own (FR2)
- **Decision**: step 5 says that where git refuses a checkout, pull or merge of the upgrade because of untracked `cwf-*` links under `.claude/`, those links are to be deleted and the command repeated: the commit brings them. It adds that a branch from before the upgrade does not hold them, so CwF's skills are missing there until the upgrade reaches it.
- **To be shown in f-**: with a second clone whose links are untracked.
- **Trade-off**: two sentences for a one-time step in each clone, in exchange for links that every later clone gets from git.

## System Design
### Component Overview
- **`/cwf-init` step 8**: commits what an install and init wrote
- **`INSTALL.md`**: the same rule for updates, plus how to undo and remove
- **`cwf-manage fix-security`**: reports only what it checked

### Data Flow
1. Install → init → step 8 stages by group → `git status` lists the moved hooks → commit
2. Update → step 3 stages by group → the same list → commit → `fix-security` → `validate`
3. Undo → own hook parts saved → directories restored → parts put back → links made again → `fix-security`

## Interface Design
- `fix-security`, last line on success: `[CWF] fix-security: repaired <n> file(s); recorded files: OK`
- No new command, option, file or setting

## Constraints
- The restore lines in the guide equal those `cwf-manage` prints (`t/cwf-manage-update-steps.t`)
- Commands in the guide run in the user's own shell, Bash or zsh. A pattern that matches nothing is an error in zsh, so the new lines use none that the shell expands

## Decomposition Check
- [x] **Time**: Will this take >1 week to implement? No
- [x] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? No: one subject
- [x] **Risk**: Are there high-risk components that need isolation? No
- [x] **Independence**: Can parts be worked on separately? Not usefully

No subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, and a left-out hook may also be named in `.git/info/exclude`.

## Lessons Learned
Ask which commands read a state before making it a normal one.
