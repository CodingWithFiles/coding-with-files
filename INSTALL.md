# Installing CWF

This guide covers how to install Coding with Files (CWF) into your own repository.

## Quick Install (Script)

The install script automates the full setup. It works for both humans and agents with zero interaction.

### GitHub

```bash
curl -fsSL https://raw.githubusercontent.com/CodingWithFiles/coding-with-files/main/scripts/install.bash | bash
```

### GitLab, Gitea, Forgejo, self-hosted

```bash
git archive --remote=<cwf-repo-url> HEAD scripts/install.bash | tar -xO | bash
```

Override defaults with environment variables:

```bash
# Use file copy instead of the default read-tree laydown
curl -fsSL <url> | CWF_METHOD=copy bash

# Install a specific version
curl -fsSL <url> | CWF_REF=v1.1.0 bash

# Install from a local clone or mirror
curl -fsSL <url> | CWF_SOURCE=file:///path/to/cwf-repo bash
```

Overwriting an existing install is a recovery step, not an upgrade: use the tag-pinned
form in [Recovering an install stuck on an old `cwf-manage`](#recovering-an-install-stuck-on-an-old-cwf-manage).
To upgrade, see [Upgrading an existing install](#upgrading-an-existing-install).

| Variable | Default | Values |
|----------|---------|--------|
| `CWF_METHOD` | `read-tree` | `read-tree`, `copy` (`subtree` is deprecated and refused) |
| `CWF_REF` | `latest` | Tag, branch, commit SHA, or `latest` |
| `CWF_SOURCE` | GitHub URL | Any git URL or `file://` path |
| `CWF_FORCE` | (unset) | `1` to overwrite an existing install; recovery only, see [Recovering an install](#recovering-an-install-stuck-on-an-old-cwf-manage) |

### Installing from a local clone

If you have a local clone of the CWF repository (e.g. for development or air-gapped
environments), use a `file://` URL as the source:

```bash
SRC=file:///path/to/coding-with-files
F=$(mktemp)
git archive --remote="$SRC" HEAD scripts/install.bash | tar -xO > "$F"
[ -s "$F" ] && CWF_SOURCE="$SRC" bash "$F"
```

When `CWF_SOURCE` is a `file://` URL, `CWF_REF` defaults to `HEAD` rather than the
latest release tag. This ensures you install the current state of the repository
rather than a potentially outdated tagged release. To install a specific tag from a
local clone, set `CWF_REF` explicitly:

```bash
CWF_SOURCE="$SRC" CWF_REF=v1.1.0 bash "$F"
```

`cwf-manage update <tag>` takes the same source: run it with
`CWF_SOURCE=file:///path/to/coding-with-files`. For an update, and for a recovery
re-install, the clone must be:
- a git clone of the upstream repository (an unpacked release archive is not a valid
  source);
- at a released tag it has fetched;
- free of local commits.

A local source must also be a repository whose content and git config you trust:
installing and updating run its scripts, and `git` (in `cwf-manage list-releases` too)
runs in it, where its config can start programs.

For the download-then-inspect approach, fetch and read the script:

```bash
F=$(mktemp)
curl -fsSL <url> -o "$F"
less "$F"
```

Then, if it reads as expected:

```bash
[ -s "$F" ] && CWF_REF=v1.1.0 bash "$F"
```

**Run the installer, and `cwf-manage update`, from your own terminal — not through
Claude Code's Bash tool.** Step 2 of
[Upgrading an existing install](#upgrading-an-existing-install) says why.

**Important**: After install, restart Claude Code (or start a new conversation) for CWF skills to register. Then run `/cwf-init` to complete project setup.

After install, use the management script for ongoing operations:

```bash
.cwf/scripts/cwf-manage status          # show installed version
.cwf/scripts/cwf-manage list-releases   # list available versions
.cwf/scripts/cwf-manage update          # update to latest
.cwf/scripts/cwf-manage update v1.1.0   # update to specific version
.cwf/scripts/cwf-manage rollback v1.0.0 # revert to previous version
```

`rollback` runs the installed `cwf-manage`, so it is not a recovery route after a
failed integrity check. To upgrade, follow
[Upgrading an existing install](#upgrading-an-existing-install), which includes the
restart.

## Upgrading an existing install

These steps upgrade an install made by either method. `cwf-manage update` is the only
update route: re-running the installer does not apply `update`'s non-script artefacts
(for example the `post-checkout` hook, the CwF preamble in `CLAUDE.md`, the `.gitignore`
lines). Each step that can fail says where to go if it does.

1. Read the CwF CHANGELOG for the target release, and run
   `.cwf/scripts/cwf-manage status` to see the installed version; the lines below that
   name a version read it. No `.cwf/version` → [Recovering an install](#recovering-an-install-stuck-on-an-old-cwf-manage).
2. Run the update **in your own terminal**: Claude Code's sandbox makes parts of
   `.claude/` read-only, so the update, and the installer, refuse there before changing
   anything ([sandboxing limitations](.cwf/docs/sandboxing.md#limitations-read-before-relying-on-this)).
   For a `file://` source, see [Installing from a local clone](#installing-from-a-local-clone).
   Its sha256 refusal comes after the release's own scripts have run, so it catches a
   release that disagrees with its own manifest, not a hostile one. The only check on
   where a release came from is its source: the conditions in
   [Installing from a local clone](#installing-from-a-local-clone), or the GitHub URL at
   the tag. Make sure they hold before you run it.

   ```bash
   .cwf/scripts/cwf-manage update <tag>
   ```

   Update between tasks if you can. With a task open, run this step and step 3 on that
   task's branch: its review sets the release's own files aside, and the upgrade reaches
   your main branch with the task. Do not update on the main branch and then merge or
   rebase it into an open task: the next task's start would be refused.

   First commit or stash your own changes to `CLAUDE.md`, `.gitignore`, `.gitattributes`,
   `.claude/settings.json` and `.githooks/`: `update` changes them too but does not
   check them, and step 3 stages them whole. A `50-repo-default` that you keep private
   (step 3) can stay as it is. Your own `Read(...)` rules and `sandbox`
   settings in `.claude/settings.json` are kept
   ([What is yours and what is CwF's](.cwf/docs/sandboxing.md#what-is-yours-and-what-is-cwfs)).

   It does not count CwF's own untracked runtime files (the task stack, its logs and
   lock, `.cwf/tool-check/*/settings.local.json`) as changes, and it keeps them and
   your tool-check settings in place. When it completes it prints the steps below that
   are left.

   If it fails:
   - dirty working tree → commit or stash your own changes, then re-run. An older
     `update` also lists CwF's runtime files named above, which `git stash` leaves
     alone. When those are the only paths left under `.cwf`, set them aside for the
     update and put them back after it:

     ```bash
     git stash push -u -- .cwf ':(exclude).cwf/.update.lock'
     .cwf/scripts/cwf-manage update <tag>
     git stash pop
     ```

     Leave the lock out: the update writes it again, and `git stash pop` will not
     restore over it. Name no other path: a missing one makes `git stash` stop after
     saving, leaving the file both stashed and in place. If the first line prints
     `No local changes to save`, skip the `pop`: it would apply your own last stash.
     If the update line fails, follow its item in this list first and `pop` after it,
     before you stash anything else;
   - a release that carries a file at a path CwF keeps (exit 5) → nothing has changed;
     do not re-run against that release, and check its source;
   - "Invalid ref" or a failed clone → fetch the tag into the source, or correct
     `CWF_SOURCE`, then re-run; nothing has changed yet;
   - stopped part-way → see the opening of
     [Recovering an install](#recovering-an-install-stuck-on-an-old-cwf-manage);
   - `.claude/` not writable → you ran it inside Claude Code; run it in your own
     terminal. On an updater older than `v1.1.307`, treat this as a stop part-way;
   - sha256 refusal → quit Claude Code, do not commit, and
     [undo the uncommitted upgrade](#undoing-an-uncommitted-upgrade): the refusal prints
     the lines to run;
   - an installed version older than `v1.1.155` →
     [Recovering an install](#recovering-an-install-stuck-on-an-old-cwf-manage).
3. Review what it changed ([Reviewing an update](#reviewing-an-update)), stage it, and
   commit it. `update` stages only the laid-down CwF directories (read-tree installs)
   and `.cwf/version`; stage the rest yourself, so the upgrade is one commit. These are
   **the files an upgrade changes**, which both undo sections below refer to:

   ```bash
   git add -- .cwf .cwf-skills .cwf-rules .cwf-agents
   git add -- CLAUDE.md .gitignore .gitattributes .claude/settings.json
   git add -f -- .cwf/version
   git add -- ':(glob).claude/skills/cwf-*'
   git add -- ':(glob).claude/rules/cwf-*'
   git add -- ':(glob).claude/agents/cwf-*'
   git add -- .githooks ':(exclude,glob).githooks/*.d/50-repo-default'
   git status --short -uall -- ':(glob).githooks/*.d/50-repo-default'
   ```

   If you changed the `sandbox` block of `implementation-guide/cwf-project.json`, commit
   that file with `.claude/settings.json`: a merge tells its own sandbox settings from
   yours by the last commit of the two. It is your file, not one an upgrade changes.

   ```bash
   git add -- implementation-guide/cwf-project.json
   ```

   A line that reports a path as not matching stages nothing: re-run it without that
   path. The three link lines stage only CwF's links, not your own skills, rules and
   agents; they are refused if your project ignores `.claude/`, and then the links stay
   out of git.

   The last line lists each hook of yours that CwF moved out of `.git/hooks/` and that is
   not in git as it stands. It may hold things you do not want committed, so the line
   before leaves it out. Read it, then choose before the next code review, because CwF
   refuses to review while an untracked file is there:
   - it holds nothing private → commit it yourself;
   - you want to keep it private → add its path, with a `/` before it, to
     `.git/info/exclude`. It then runs only in this checkout, not in your other worktrees
     or clones (see "Commit `.githooks/`" under [4. Git hooks](#4-git-hooks)).

   If a review names the file and suggests `cwf-seal work --add`, do not let the agent run
   that: it would commit the file.

   If it fails:
   - a change you did not expect → do not commit;
     [undo the uncommitted upgrade](#undoing-an-uncommitted-upgrade);
   - `note upstream-unavailable` → nothing was set aside, so review every CwF file in
     full. Its remedy (usually re-running `update`) cannot run until this upgrade is
     committed; apply it before the next update.
4. Restart Claude Code (or start a new session) so it loads the updated skills, agents,
   hooks and rules.
5. Once the upgrade commit is on your working branch, repair file modes: a checkout or a
   fast-forward writes modes from your umask.

   ```bash
   .cwf/scripts/cwf-manage fix-security
   ```

   If you upgraded on an open task's branch, do this step and step 6 before the task
   closes: until then the upgrade is a commit of its own, which can be reverted alone.

   Another checkout may hold the `cwf-*` links under `.claude/` untracked. Git then
   refuses the checkout, pull or merge that brings the upgrade: delete all of CwF's
   untracked links there, not only those git names, and repeat the command. A branch from
   before the upgrade may not hold the links, so CwF's skills are missing there until the
   upgrade reaches it.

   If it fails:
   - exit 3 (a sha256 or missing-file failure) →
     [undo the committed upgrade](#undoing-a-committed-upgrade);
   - exit 1 → read each `UNFIXABLE — <path>` block. If every block's `Note:` reads
     `chmod failed`, stop, fix what the reason names (usually the file's owner, or a
     read-only filesystem; adding write bits does not help), then re-run. Any other
     block, including a missing or unreadable `script-hashes.json`, means nothing was
     checked or a file failed its check →
     [undo the committed upgrade](#undoing-a-committed-upgrade). Lines outside an
     `UNFIXABLE` block are repairs and the summary, not failures.
6. Check the install:

   ```bash
   .cwf/scripts/cwf-manage validate
   ```

   Act on each config, phase-set and backlog line it reports; any key it names is an
   example of its kind. A project set up on `v1.1.307` or older has no
   `versioning.major_minor` in `implementation-guide/cwf-project.json`, and `validate`
   fails until it does. If the file has no `versioning` block, run:

   ```bash
   .cwf/scripts/command-helpers/cwf-version-seed --fresh
   ```

   If it has the block without that key, add the key by hand, as the message says. Either
   way, check that the value is the version you want your next task to carry, and commit
   the file.

   If it fails: a sha256 or missing-file line →
   [undo the committed upgrade](#undoing-a-committed-upgrade). Only permission lines are
   repaired, and only with `fix-security`; never re-record hashes.
7. Migrate v2.1 phase files in a task of their own, after the upgrade's task closes:
   see [Format v2.2: migrating phase files](#format-v22-migrating-phase-files).
8. Expect the first task after an upgrade from a release before sealed review to have
   its start refused: the previous task's checkpoints branch has no seal (made before
   seals). A fresh clone or a squash-merge on the host refuses the same way. The refusal
   prints a `!` line for you; run that line, never a `--start`/`--end` you compose. It
   accepts the range it names **without review**, so first check that the proposed start
   is the previous task's squash commit (or, after a clone or squash-merge, the base you
   expect), not an earlier one, and read the commit count and paths it lists. See
   [Where a task's chain starts](.cwf/docs/skills/security-review.md#where-a-tasks-chain-starts).
   To require signed seals, see
   [Seal signing](.cwf/docs/skills/security-review.md#seal-signing) (`cwf.reviewSigning`).

Run `fix-security` again after any later checkout that leaves permission violations,
and before `validate` on an install not yet upgraded; step 5's failure lines apply to
those runs too. A clean `validate` checks only the files its manifest records: it does
not show that anything else is intact.

### Undoing an uncommitted upgrade

Use this before the upgrade is committed: `update` refused or stopped, the review found
a change you did not expect, or a recovery re-install failed.

After a sha256 refusal, a rejected review or a failed re-install, first **quit Claude
Code**: its hooks run scripts from the tree just laid down. Start it again only once
the restore is done.

Whenever the update ran, check `.git/config` first (for example `core.fsmonitor`,
filter drivers, `cwf.previousHooksPath`), and run `git status` across the whole
repository: the release's own scripts ran before any refusal or review. Any hooks path
you restore below must be one you recognise.

The restore below discards uncommitted changes under `.githooks/`, which `update`'s
clean-tree check does not cover. First save any hook parts of your own that
`git status --short -uall -- .githooks` lists. Then put the CwF directories and `.githooks`
back as `HEAD` has them, with git hooks off so nothing from the laid-down tree runs:

```bash
git -c core.hooksPath=/dev/null reset -q HEAD -- .cwf .cwf-skills .cwf-rules .cwf-agents .githooks
git ls-tree -z --name-only HEAD -- .cwf .cwf-skills .cwf-rules .cwf-agents .githooks | xargs -0 git -c core.hooksPath=/dev/null checkout HEAD --
git -c core.hooksPath=/dev/null clean -fd -e '/.cwf/task-stack' -e '/.cwf/task-stack.lock' -e '/.cwf/.update.lock' -e '/.cwf/sandbox-violations.log' -e '/.cwf/changeset-review-capture.log' -e '/.cwf/tool-check/*/settings.local.json' -e '/.cwf/tool-check/bash/settings.json' -e '/.cwf/tool-check/agent-scope/settings.json' -- .cwf .cwf-skills .cwf-rules .cwf-agents .githooks
git status --short -- .cwf .cwf-skills .cwf-rules .cwf-agents .githooks ':(exclude,literal).cwf/task-stack' ':(exclude,literal).cwf/task-stack.lock' ':(exclude,literal).cwf/.update.lock' ':(exclude,literal).cwf/sandbox-violations.log' ':(exclude,literal).cwf/changeset-review-capture.log' ':(exclude,glob).cwf/tool-check/*/settings.local.json' ':(exclude,literal).cwf/tool-check/bash/settings.json' ':(exclude,literal).cwf/tool-check/agent-scope/settings.json'
```

The `reset` unstages what the update staged, so files the release added become
untracked; the `checkout` line restores only the directories `HEAD` tracks; `clean` then
removes everything untracked under them except the files CwF keeps (the task stack, its
logs and lock, and your tool-check settings), which each `-e` names. The last line must
print nothing before you go on. A sha256 refusal prints these same lines, preceded by an
`rm` line for any kept file the update itself created; run those too.

Then copy back the hook parts you saved, with their mode (`cp -p`). The release's scripts
ran before you saved them, so read each one first, and leave out any you do not recognise.
Compare every `50-repo-default` with `.git/hooks/<hook>.cwf-moved`, one you keep private
included: the restore does not touch a file that `.git/info/exclude` names.

Make CwF's links under `.claude/` again, so that they are those of the restored release,
whether or not git holds them:

```bash
mkdir -p .claude/skills .claude/rules .claude/agents
find .claude/skills .claude/rules .claude/agents -maxdepth 1 -type l -name 'cwf-*' -exec rm -f {} +
git ls-tree --name-only HEAD -- .cwf-skills/ .cwf-rules/ .cwf-agents/ | grep '/cwf-' | while IFS= read -r p; do ln -s "../../$p" ".claude/${p#.cwf-}"; done
git -c core.hooksPath=/dev/null reset -q HEAD -- ':(glob).claude/skills/cwf-*' ':(glob).claude/rules/cwf-*' ':(glob).claude/agents/cwf-*'
```

Then revert the update's changes to the rest of the files an upgrade changes (step 3):
`CLAUDE.md`, `.gitignore`, `.gitattributes` and `.claude/settings.json`. If `HEAD` has no
`.githooks` and `git config core.hooksPath` reads `.githooks`, follow steps 1, 2 and 4
of **Removing it** under [4. Git hooks](#4-git-hooks): they restore your previous hooks
path and bring back hooks the update moved aside. Otherwise leave `core.hooksPath`
alone. This does not re-run `update`.

### Undoing a committed upgrade

Use this after the upgrade is committed: `fix-security` exit 3, a missing or unreadable
`script-hashes.json`, or a sha256 line from `validate`.

1. **Quit Claude Code**: its hooks run the flagged files. Check `.git/config` as in
   [Undoing an uncommitted upgrade](#undoing-an-uncommitted-upgrade). The `checkout`
   and `revert` below run with `-c core.hooksPath=/dev/null`, so CwF's git hooks, which
   may be flagged too, do not run.
2. For each path `fix-security` names, check whether it differs from `HEAD`:

   ```bash
   git diff HEAD -- <path>
   ```

   - If it does, restore it: `git -c core.hooksPath=/dev/null checkout HEAD -- <path>`.
     The other files an upgrade changes (step 3), which `fix-security` never names, are
     left alone, so edits made since the commit are kept.
   - If it does not, the upgrade commit is the one that last changed `.cwf/version`
     (`git log -1 --format=%H -- .cwf/version`). Check that it is also the last commit
     to change each such path (`git log -1 --format=%H -- <path>`), then revert it once:
     `git -c core.hooksPath=/dev/null revert <commit>`. A revert undoes the whole
     upgrade, every file an upgrade changes (step 3) included, so the install is back on
     its previous release. Then make CwF's links again with the link lines of
     [Undoing an uncommitted upgrade](#undoing-an-uncommitted-upgrade): git may not have
     held them before the upgrade. If `HEAD` now has no
     `.githooks` and `git config core.hooksPath` reads `.githooks`, follow steps 1, 2
     and 4 of **Removing it** under [4. Git hooks](#4-git-hooks).
   - If a path's last commit is not the upgrade commit, the revert conflicts, the commit
     is a merge or also holds other work (an upgrade made inside a task that has since
     closed), or no commit is found → stop, keep Claude Code closed, and check the
     source.
3. Re-run `.cwf/scripts/cwf-manage fix-security`. Restart Claude Code only on exit 0. On
   any other exit, stop and check the source; do not loop.

Do not use `cwf-manage update` or `cwf-manage rollback` here: both run the installed
`cwf-manage`, which may be one of the flagged files. The `Recovery:` hint `fix-security`
prints does not apply during an upgrade; this section does.

### Reviewing an update

When you run an update as a CwF task, the changeset review sets aside
each CwF file (under `.cwf/`, `.cwf-skills/`, `.cwf-rules/`, `.cwf-agents/`) that is exactly what
the release lays down, matched by object id against the release commit `.cwf/version` names. The
review then covers what you changed, and what the update changed outside those trees, without the
laydown breaching the review cap. This needs an install that was already in place when the task
started, and the release commit in your repository: the installer keeps it under
`refs/cwf/install/release`. `.cwf/version` and the two hash records are always reviewed.

The match trusts the release commit in your repository. A commit that shares history with your
branch is refused, but an orphan commit made locally (`git checkout --orphan` and an ordinary
commit are enough) and named by `.cwf/version` would be trusted, and the review says so on every
run that sets files aside. If the review prints
`note upstream-unavailable <cause>`, nothing was set aside and every CwF file is reviewed in full;
the remedy for each cause is in
[The changeset context block](.cwf/docs/skills/security-review.md#the-changeset-context-block)
(usually: re-run `cwf-manage update`).

### Recovering an install stuck on an old `cwf-manage`

**An update that stops part-way is finished by re-running it.** Before
`cwf-manage update` changes anything, it checks the target version's artefacts
against your tree (for example, the CwF markers in `CLAUDE.md`). If that check
refuses, nothing was changed. If a later step fails, fix the cause the error names
and run the same `cwf-manage update` command again: it recognises the update it
left unfinished and redoes it from the laydown.

Two cases cannot re-run that way:
- an update driven by a `cwf-manage` older than this behaviour;
- an update that stopped before `cwf-manage` itself was laid down again.

For either, [undo the uncommitted upgrade](#undoing-an-uncommitted-upgrade), then run
the same `cwf-manage update <tag>` again.

`cwf-manage update` is run by the *installed* (old) script, so a fix to the
updater only reaches installs made **after** that fix. An install predating a
given fix cannot benefit from it through `update` alone — the limitation is
forward-only. Re-run the bootstrap installer for the target version, which performs
a clean remove-then-add, when:
- `update` fails across a large version gap and is stuck on an old `cwf-manage`;
- the installed version is older than `v1.1.155`;
- there is no `.cwf/version`.

Run it **in your own terminal** (step 2 of
[Upgrading an existing install](#upgrading-an-existing-install) says why), and commit
or stash your own changes first: the re-install has no clean-tree check, and undoing it
cleans the four CwF directories. Fetch `install.bash` pinned to the same tag, never
from the untagged Quick Install URL, and read it before you run it. For GitHub:

```bash
F=$(mktemp)
curl -fsSL https://raw.githubusercontent.com/CodingWithFiles/coding-with-files/<tag>/scripts/install.bash -o "$F"
less "$F"
```

Then, only if it reads as expected:

```bash
[ -s "$F" ] && CWF_FORCE=1 CWF_REF=<tag> bash "$F"
```

The `[ -s "$F" ]` stops an empty download (a mistyped tag, say) from running as an
empty script that exits 0.

For other hosts and `file://` clones, fetch it as
[Installing from a local clone](#installing-from-a-local-clone) shows, with `<tag>` in
place of `HEAD`, and set `CWF_FORCE=1 CWF_REF=<tag>`. The source must meet the conditions
listed there.

If the installer exits non-zero → stop, do not commit, do not start Claude Code,
[undo the uncommitted upgrade](#undoing-an-uncommitted-upgrade), and re-install only
from a source you have checked. On exit 0, review and commit what it staged, then run
`.cwf/scripts/cwf-manage update <tag>` and rejoin
[Upgrading an existing install](#upgrading-an-existing-install) at step 3 for what that
`update` staged. Later `update`s use the freshly installed (fixed) `cwf-manage`.

## Manual Install

Two methods are available for manual installation. **read-tree** is the default and
preferred method; **copy** is the fallback for environments where read-tree cannot run.

| Method | Best for | Merge-free | Upgrade path |
|--------|----------|------------|--------------|
| **Git read-tree** (default) | Any repo; keeps a linear history | Yes | [`cwf-manage update`](#upgrading-an-existing-install) |
| **File copy** (fallback) | Air-gapped environments, or where `git read-tree` is unavailable | Yes | [`cwf-manage update`](#upgrading-an-existing-install) |

> **`subtree` is deprecated and refused.** Earlier CWF releases laid the trees down with
> `git subtree add --squash`, which forces a merge commit into your history. The installer
> now refuses `CWF_METHOD=subtree`. If you have an existing subtree install, `cwf-manage
> update` migrates it onto read-tree automatically; run `cwf-manage check-merges` to see
> whether old subtree merge commits remain in your history.

## Prerequisites

- **Git** 2.31+
- **Perl** 5.20+ (helper scripts)
- **Bash** 4+ (helper scripts)
- **Claude Code** (for slash commands / skills)

Check your versions:

```bash
git --version
perl -v | head -2
bash --version | head -1
```

## Method 1: Git read-tree

`git read-tree` lays each CWF tree into your repo at a staging prefix using git's native
plumbing. Unlike `git subtree add --squash`, it creates **no merge commit** — the laydown
is staged into the index and you commit it as an ordinary single-parent commit, so your
history stays linear. The four trees map: `.cwf` → `.cwf/`, `.claude/skills` →
`.cwf-skills/`, `.claude/rules` → `.cwf-rules/`, `.claude/agents` → `.cwf-agents/`. The
staging prefixes are then symlinked into `.claude/` so CWF skills, rules, and agents
coexist with any you already have.

### Install

```bash
# Clone the CWF repo locally and check out the ref you want
D=$(mktemp -d)
git clone <cwf-repository-url> "$D"
cd "$D" && git checkout <tag-or-branch>

# Refuse a source tree holding a symlink whose target path leads outside it (targets
# are compared as text, so a chain of links through another link is not caught)
.cwf/scripts/command-helpers/cwf-check-tree-symlinks .cwf .claude/skills .claude/rules .claude/agents
```

If the check exits non-zero, stop here. It skips a root that does not exist, so copy the
four paths exactly. Then:

```bash
# Switch to your project repo
cd /path/to/your/repo

# Bring the CWF objects into your repo's object store (local, no network)
git fetch --no-tags "$D" HEAD

# Lay each tree at its staging prefix (read-tree refuses to overlay an existing
# prefix — if reinstalling, `git rm -r --cached <prefix>` first)
git read-tree --prefix=.cwf/        "$(git rev-parse FETCH_HEAD:.cwf)"
git read-tree --prefix=.cwf-skills/ "$(git rev-parse FETCH_HEAD:.claude/skills)"
git read-tree --prefix=.cwf-rules/  "$(git rev-parse FETCH_HEAD:.claude/rules)"
git read-tree --prefix=.cwf-agents/ "$(git rev-parse FETCH_HEAD:.claude/agents)"

# Materialise the staged trees into the working tree
git ls-files -z -- .cwf .cwf-skills .cwf-rules .cwf-agents | git checkout-index -f -z --stdin

# Create symlinks into .claude/ (skills, rules, agents)
mkdir -p .claude/skills .claude/rules .claude/agents
for d in .cwf-skills/cwf-*/;  do ln -s "../../.cwf-skills/$(basename "$d")"  ".claude/skills/$(basename "$d")"; done
for f in .cwf-rules/cwf-*.md;  do ln -s "../../.cwf-rules/$(basename "$f")"  ".claude/rules/$(basename "$f")";  done
for f in .cwf-agents/cwf-*.md; do ln -s "../../.cwf-agents/$(basename "$f")" ".claude/agents/$(basename "$f")"; done

# Clamp every recorded file to its recorded permission ceiling (checkout-index
# applies git's modes, which exceed it) and check each recorded file's sha256;
# commit only if it passes — an ordinary single-parent commit, no merge
.cwf/scripts/cwf-manage fix-security && git commit -m "Add CWF"
```

These steps lay files down under your shell's umask, so files and directories may get
group or other bits; `fix-security` clamps only the files its manifest records.
`install.bash` and `cwf-manage update` instead write the four directories owner-only.

If `fix-security` exits non-zero, stop: remove the `cwf-*` links under `.claude/`, unstage
and delete the laid-down trees (`git rm -r -f -q .cwf .cwf-skills .cwf-rules .cwf-agents`),
and do not start Claude Code in this repo until it is reinstalled from a source you have
checked. It checks only the files its manifest records: most of `.cwf/` and the
`.claude/agents/` links. Unrecorded files under `.cwf/`, extra files, skills and rules are
not checked. The manifest and both checks ship with the source, so a pass shows the
recorded files are intact, not that the source is genuine: install from a tag or commit
you trust.

This installs:
- `.cwf/` — scripts, templates, documentation, Perl libraries, security hashes
- `.cwf-skills/cwf-*`, `.cwf-rules/cwf-*.md`, `.cwf-agents/cwf-*.md` — skills, rules, agents
- `.claude/{skills,rules,agents}/cwf-*` — symlinks into the staging prefixes

### Update

Upgrade with `cwf-manage update`: see [Upgrading an existing install](#upgrading-an-existing-install).

#### Format v2.2: migrating phase files

From the version that introduces task-file format v2.2, `cwf-manage validate` reports how
many top-level tasks still have phase files in the deprecated v2.1 format. Ask the agent to
migrate them, in steps; each top-level task is migrated with its subtasks. It sees only the
tasks on the branch you run it on, so close open tasks, or merge them, first:

1. **Report.** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` writes, per top-level task, a migration
   record (`implementation-guide/.migrations/v2.2/<task>.md`) listing what will change and
   every judgement item, each with an empty `reason:` line. It changes nothing else.
2. **Judgement.** The agent resolves each item (finishes a phase that is still open under
   v2.1, or edits only the text the converter cannot classify, or gives a reason) and fills
   its `reason:`, or you exclude the task (`--exclude=<task>`). Commit these edits and the
   records: the judgement commit.
3. **Write.** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2 --write`. CwF ships no
   allowlist entry for it, so its permission prompt is your confirmation; allowing it in your
   own settings, or running in auto mode, removes that confirmation. It refuses a task with an open item or
   with uncommitted changes, converts review blocks and records, and writes the `2.2`
   headers last. An interrupted run resumes when re-run with `--write`, before anything
   is committed. Commit all its changes in one commit: the mechanical commit.
   `cwf-manage validate` accepts a migrated or blank review record only from that
   commit, unchanged since.

A task that holds a submodule, or a file that a filter or a line-ending conversion changes
on checkout, is refused: leave it out with `--exclude=<task>`. In a partial clone that lacks
an object the migration needs, it stops and names the task: run it in a full clone. It does
not use the git config of the repository it migrates; git commands you run there yourself do.

Finished tasks are migrated too. Subtasks still at v1.0 are left as they are and listed;
a task with the old v2.0 phase-file names is listed as unsupported and left as it is (see
[Format v2.0 is no longer read](#format-v20-is-no-longer-read)).

#### Format v2.0 is no longer read

From `v2.0.x`, CwF does not read a task with the old v2.0 phase-file names (`a-plan.md` …
`h-retrospective.md`). A command naming one stops with exit 66 and says so; sweeps such as
`cwf-manage validate` and `workflow-manager status` list it and carry on. There is no
migration from v2.0. Keep such a task as history, read it with CwF `v1.1.307` (the last
release that reads it), or remove its directory with `git rm -r`.

### Remove

```bash
git rm -r .cwf .cwf-skills .cwf-rules .cwf-agents
rm -f .claude/skills/cwf-* .claude/rules/cwf-*.md .claude/agents/cwf-*.md  # remove symlinks
git rm -q --ignore-unmatch -- ':(glob).claude/skills/cwf-*' ':(glob).claude/rules/cwf-*' ':(glob).claude/agents/cwf-*'
git commit -m "Remove CWF"
```

## Method 2: File Copy

Copy the CWF files directly into your repo. This gives you full control over when and how you upgrade.

### Install

```bash
# Refuse a source tree holding a symlink whose target path leads outside it (cp -r
# would copy it verbatim); as in Method 1, a chain of links is not caught
<cwf-source-path>/.cwf/scripts/command-helpers/cwf-check-tree-symlinks \
    <cwf-source-path>/.cwf <cwf-source-path>/.claude/skills \
    <cwf-source-path>/.claude/rules <cwf-source-path>/.claude/agents
```

If the check exits non-zero, stop here. As in Method 1, it skips a root that does not
exist. Then:

```bash
# Copy the four directory trees:
cp -r <cwf-source-path>/.cwf .cwf                     # scripts, templates, docs, libraries
cp -r <cwf-source-path>/.claude/skills .cwf-skills    # skills, to their staging prefix
cp -r <cwf-source-path>/.claude/rules  .cwf-rules     # rules
cp -r <cwf-source-path>/.claude/agents .cwf-agents    # agents

# Raise the exec bit cp -r may have dropped; fix-security clamps it back below
find .cwf/scripts -type f -exec chmod u+rx {} \;

# Create symlinks into .claude/ (skills, rules, agents)
mkdir -p .claude/skills .claude/rules .claude/agents
for d in .cwf-skills/cwf-*/;  do ln -s "../../.cwf-skills/$(basename "$d")"  ".claude/skills/$(basename "$d")"; done
for f in .cwf-rules/cwf-*.md;  do ln -s "../../.cwf-rules/$(basename "$f")"  ".claude/rules/$(basename "$f")";  done
for f in .cwf-agents/cwf-*.md; do ln -s "../../.cwf-agents/$(basename "$f")" ".claude/agents/$(basename "$f")"; done

# Clamp every recorded file to its recorded permission ceiling and check each
# recorded file's sha256
.cwf/scripts/cwf-manage fix-security
```

As in Method 1, these copies take your shell's umask, and `fix-security` clamps only the
recorded files.

If `fix-security` exits non-zero, stop: remove the `cwf-*` links under `.claude/` and the
four copied trees, and do not start Claude Code in this repo until it is reinstalled from
a source you have checked. As in Method 1, it checks only the recorded files, and a pass
shows they are intact, not that the source is genuine.

This copies:
- `.cwf/` — the complete tree: scripts, templates, documentation, Perl libraries, security hashes
- `.cwf-skills/cwf-*`, `.cwf-rules/cwf-*.md`, `.cwf-agents/cwf-*.md` — skills, rules, agents
- `.claude/{skills,rules,agents}/cwf-*` — symlinks into the staging prefixes

### Update

A copy install updates with `cwf-manage update` too: see
[Upgrading an existing install](#upgrading-an-existing-install). With no `.cwf/version`,
start from [Recovering an install](#recovering-an-install-stuck-on-an-old-cwf-manage).

### Remove

```bash
rm -rf .cwf .cwf-skills .cwf-rules .cwf-agents
rm -f .claude/skills/cwf-* .claude/rules/cwf-*.md .claude/agents/cwf-*.md  # remove symlinks
# Also remove implementation-guide/ if you no longer need task history
```

## Post-Install Setup

After installing with either method, complete these steps:

### 1. Initialise your project

Run the `/cwf-init` slash command in Claude Code. This creates:
- `implementation-guide/` directory structure
- `implementation-guide/cwf-project.json` project configuration
- Navigation index in `implementation-guide/README.md`

Before your first task's requirements, see
[6. Confirm your first task's start](#6-confirm-your-first-tasks-start).

### 2. Configure .gitignore

Add the task stack file (user-specific workspace state) to your `.gitignore`:

```bash
echo '.cwf/task-stack' >> .gitignore
```

### 3. Unicode support

No setup is needed. CwF's Perl helpers decode their standard streams and `@ARGV`
as UTF-8 themselves (`CWF::IO::init_script`), so non-ASCII text, such as a `→` on
the command line, arrives as the characters you typed.

Earlier CwF versions set `env.PERL5OPT=-CDSLA` in the project's
`.claude/settings.json`. That value is harmless and you may remove it. For any
other value, `cwf-claude-settings-merge` prints a warning asking you to review it:
a `-M`, `-I` or `-d` in `PERL5OPT` loads code into every Perl run in a tool call.

### 4. Git hooks

`/cwf-init` and `cwf-manage update` point git at `.githooks/` (the `git-hooks`
artefact), so CwF and your project can each run hooks without replacing the other's.

- **How it runs.** `.githooks/<hook>` is a three-line stub that runs
  `.cwf/scripts/command-helpers/cwf-git-hook-dispatch <hook>`. The dispatcher runs every
  executable in `.githooks/<hook>.d/` named `NN-name`, in order, each with the hook's
  arguments and input. Every part runs. If any fails, the hook fails and each failure is
  named. Slots `10`–`19` named `1N-cwf-*` are CwF's: each runs only if it matches the
  recorded hash of its template under `.cwf/templates/install/githooks/`. Your own parts
  are not checked. `cwf-manage validate` checks CwF's copies in `.githooks/`: each one
  its manifest records must be there and match, so a missing copy is reported (run
  `cwf-manage update`), and a differing one is reported for you to review before
  restoring it.
- **What CwF's parts do.** `post-checkout.d/10-cwf-task-stack` keeps the task stack
  in step when you switch branch (`.cwf/docs/context/state-tracking.md`, "The Task
  Stack"). If it fails, git keeps the checkout and the part names `task-stack sync` as
  the repair. Between commits of a branch that predate CwF's hooks it does not run, so
  run `task-stack sync` after switching there.
  `pre-commit.d/15-cwf-privacy` and `commit-msg.d/15-cwf-privacy` run the privacy
  check (`cwf-privacy-check`) on the staged changes and on the commit message, when a
  privacy scanner is configured; with none they pass. A refusal names each finding
  and its fix. A finding that is generic is yours to accept. In Claude Code the agent asks
  you, and your answer is the acceptance: `Always fine` (in every file and commit message),
  `Just this once` (this file, or this one commit message) or `No`. Elsewhere, run
  `.cwf/scripts/command-helpers/cwf-privacy-accept` in your own terminal after the refusal:
  it goes through the findings, shows the whole list, and you confirm it once. Either
  way the answer is recorded in `.privgrep-allow` and in this repository's ledger under `~/.cwf/privacy/`
  (one directory per repository, named as Claude Code names its project directories).
  `cwf-privacy-accept --revoke=<id>` takes an acceptance back out of that ledger.
  `commit-msg.d/16-cwf-closure` runs the closure gate (`cwf-commit-closure-check`): it
  refuses a commit that would close a reviewed phase over unreviewed work or unresolved
  findings, a task's squash that does not match its reviewed checkpoints branch, and a
  change that takes a v2.2 task out of review. Every other commit passes. A refusal
  prints its cause and what to do; CwF has no option to skip it.
  `pre-push.d/17-cwf-release` runs the release check (`cwf-release-check`) for each pushed
  tag named `v<n>.<n>.<n>`; every other push passes untouched. It refuses the push when the
  released backlog has a security issue of medium or high impact. It asks you to type
  `yes` when there are low-impact ones to disclose, or when an issue was marked down or
  dropped since the last release. To do so it reads the remote's tags, so a key with a
  passphrase and no agent asks twice. The levels are the glossary's
  [security impact](.cwf/docs/glossary.md#security-impact).
- **What the release check does not do.** It guards against releasing by mistake, and it
  knows only what `BACKLOG.md` records. These pass it by: `git push --no-verify`; a release
  or tag made on the hosting site; a push from a clone where git does not run CwF's hooks;
  and a tag with another form of name. Projects that name releases another way can run it
  by hand (`COMMANDS.md`). The agent's Bash tool is denied `git push --no-verify` in its
  plain form; your own terminal is not. The typed confirmation does not prove that a person
  answered: an agent session can make a terminal of its own.
- **Told at session start.** Each time an agent session starts (or resumes, clears,
  compacts or forks), you are shown a note if git here would not run CwF's hooks: no
  hooks path, an override, CwF's copies missing, differing or displaced, or hooks of
  yours left in `.git/hooks/` that git no longer runs. The agent is told the note was
  shown to you, and does not act on it. Nothing is said where a hook manager owns the
  hooks, or where the check cannot tell.
- **What the hash check does not do.** The stub, the dispatcher, the parts and the
  recorded hashes are all read from the work tree git runs the hook in. So a branch you
  check out, merge or rebase onto runs *its* versions of them, in `post-checkout`,
  `post-merge` and `post-rewrite`, with no prompt. A branch that changes a part, its
  template and the recorded hash together passes. The check catches a copy that has
  drifted within one tree, not a hostile tree. Review changes to `.githooks/` and
  `.cwf/` before checking out or merging a ref you do not trust, as you would for any
  repository that keeps its hooks in git. A session that can write the work tree can
  also add a part, and that part runs on your next git command.
- **Commit `.githooks/`.** `core.hooksPath` is shared by every worktree of the
  repository, but `.githooks/` is read from each work tree. Until it is committed, other
  worktrees and clones run none of it, and `git clean` or `git stash -u` can remove it,
  after which git runs no hooks at all and says nothing. The install warns while it is
  uncommitted. Review each `50-repo-default` before committing it, because it came from
  your private `.git/hooks/`; the install names each one.
- **Your existing hooks.** Each executable hook is moved to `.githooks/<hook>.d/50-repo-default`
  and still runs. Once git is confirmed to be using `.githooks/`, the original is renamed
  `<hook>.cwf-moved`, which git never runs, so a copy survives if `.githooks/` is lost.
  A hook tracked in git is kept, and git no longer runs it, so delete it in a commit.
  Samples, disabled (non-executable) hooks and non-hook files are left where they are.
  A moved hook that uses `$0` now sees `50-repo-default` as its name (you get a warning).
  Once `core.hooksPath` is already `.githooks` (set by an earlier install or by hand),
  each run of `cwf-manage update` still moves any hook left in `.git/hooks/`, because git
  no longer runs it there. A hook it cannot move (one of the kinds below, a differing
  `50-repo-default`, a `.githooks/<hook>` of your own, an earlier `.cwf-moved`) is named
  in a warning and left, and the rest of the step still runs. A `.githooks/<hook>` of
  your own is left as it is, and CwF's parts for that hook run only once it calls them
  with the line under "Hook managers" below; until then the update warns.
- **When the step is skipped.** On a first install (the path is not yet `.githooks`),
  nothing changes, and the warning says why. This happens when:
  - a hook is a dangling link, or links to something other than a file;
  - a `.githooks/<hook>` that is not CwF's stub is already there;
  - a `50-repo-default` already there differs from the hook it would replace;
  - a `<hook>.cwf-moved` from an earlier install is still there;
  - `core.hooksPath` names a directory whose parent does not exist;
  - `.githooks/` or a `.d` is a symlink;
  - a `GIT_CONFIG*` override in the environment changes `core.hooksPath` (overrides of
    other keys, such as the `safe.directory` one Claude Code sets, do not stop it);
  - you have a `proc-receive`, `fsmonitor-watchman`, `pre-receive`, `update`,
    `post-receive`, `post-update`, `push-to-checkout`, `reference-transaction` or
    `pre-auto-gc` hook. The first two speak a protocol one part must own. The others
    run, at least when this repository receives a push, with the git directory as their
    working directory, where a relative `.githooks` is not found.
- **Hook managers.** If husky, the pre-commit framework, or a hooks directory outside the
  repository owns your hooks, CwF leaves them and your git config as they are. It still
  writes its parts to `.githooks/`. To run them, add this line to the manager's hook of
  the same name:
  `.cwf/scripts/command-helpers/cwf-git-hook-dispatch <hook> "$@"`
- **Adding a hook of your own.** Put it in `.githooks/<hook>.d/` with a two-digit
  slot, other than `10`–`19`. If `<hook>` has no stub yet, re-run
  `cwf-manage update`, which writes one.
- **Fresh clones.** `core.hooksPath` is per clone. Until a clone sets it, git runs
  none of `.githooks/`. To activate a clone, run `cwf-manage update`. Setting the path
  with `git config` alone would leave any hooks of yours in that clone's `.git/hooks/`
  silently unrun; the update moves them, and reports each one.
- **Removing it.**
  1. Restore your previous path: `git config core.hooksPath "$(git config cwf.previousHooksPath)"`,
     or run `git config --unset core.hooksPath` if the previous path was never set.
  2. Move each `50-repo-default` back to `.git/hooks/<hook>`, or rename each
     `<hook>.cwf-moved` back to `<hook>`.
  3. Delete `.githooks/`.
  4. Run `git config --unset cwf.previousHooksPath`. A later install records only an
     unset key.

### 5. CwF's reviewers

CwF's own review agents may run only a short list of read-only Bash commands. That holds for every
install method, needs no file, and starts once CwF's hooks are registered: `/cwf-init` registers
them, or `.cwf/scripts/command-helpers/cwf-claude-settings-merge` does so by itself. Then start a new
Claude Code session. To see the list in force, run this in your own terminal:

```bash
.cwf/scripts/hooks/pretooluse-bash-tool-check --check
```

To change the list or switch the limit off, see `.cwf/docs/tool-check-rules.md`.

### 6. Confirm your first task's start

CwF refuses the first review of your first task until you confirm once where the task
starts, because there is no earlier task to take it from. Your confirmation accepts
everything committed so far **without review**. So give it once the task plan
(`a-task-plan.md`) is committed and before the requirements are: later, it would skip the
review of those too. This prints the line to run:

```bash
.cwf/scripts/command-helpers/security-review-changeset --phase-stem=requirements-plan
```

Check it as step 8 of [Upgrading an existing install](#upgrading-an-existing-install)
says, then run it yourself. Later tasks start where the one before them closed.

## Verification

After installation, verify everything is in place:

```bash
# Check .cwf directory exists with expected structure
ls .cwf/scripts/command-helpers/context-manager

# Check skills are installed (symlinks resolve)
ls -la .claude/skills/cwf-init  # should show symlink to ../../.cwf-skills/cwf-init
cat .claude/skills/cwf-init/SKILL.md

# Check helper scripts are executable
.cwf/scripts/command-helpers/context-manager location
```

All three commands should succeed without errors. If `context-manager location` prints your git root path, CWF is installed correctly.

## Troubleshooting

### Permission denied on helper scripts

CWF scripts require execute permission. Fix with:

```bash
find .cwf/scripts -type f -exec chmod u+rx {} \;
```

### Perl module not found

Ensure your working directory is the git root (where `.cwf/` lives). Helper scripts use `FindBin` to resolve paths relative to themselves.

### Skills not appearing in Claude Code

Skills must be in `.claude/skills/cwf-*/SKILL.md` relative to your git root. Verify the directory structure:

```bash
ls .claude/skills/cwf-*/SKILL.md | wc -l
# Should list one SKILL.md per installed cwf-* skill (non-zero)
```

If skills still don't appear, restart Claude Code to pick up new skill definitions.

### Unicode warnings from Perl scripts

CwF's helpers do not depend on `PERL5OPT` (see Post-Install Setup step 3). A helper that prints mojibake or a `Wide character` warning is a defect in that helper: please report it.
