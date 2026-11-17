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

# Overwrite an existing install
curl -fsSL <url> | CWF_FORCE=1 bash
```

| Variable | Default | Values |
|----------|---------|--------|
| `CWF_METHOD` | `read-tree` | `read-tree`, `copy` (`subtree` is deprecated and refused) |
| `CWF_REF` | `latest` | Tag, branch, commit SHA, or `latest` |
| `CWF_SOURCE` | GitHub URL | Any git URL or `file://` path |
| `CWF_FORCE` | (unset) | `1` to overwrite existing install |

### Installing from a local clone

If you have a local clone of the CWF repository (e.g. for development or air-gapped
environments), use a `file://` URL as the source:

```bash
git archive --remote=file:///path/to/coding-with-files HEAD scripts/install.bash \
  | tar -xO > /tmp/cwf-install.bash
CWF_SOURCE=file:///path/to/coding-with-files bash /tmp/cwf-install.bash
```

When `CWF_SOURCE` is a `file://` URL, `CWF_REF` defaults to `HEAD` rather than the
latest release tag. This ensures you install the current state of the repository
rather than a potentially outdated tagged release. To install a specific tag from a
local clone, set `CWF_REF` explicitly:

```bash
CWF_SOURCE=file:///path/to/coding-with-files CWF_REF=v1.1.0 bash /tmp/cwf-install.bash
```

For the download-then-inspect approach:

```bash
curl -fsSL <url> -o /tmp/cwf-install.bash
less /tmp/cwf-install.bash   # review the script
CWF_REF=v1.1.0 bash /tmp/cwf-install.bash
```

**Run the installer, and `cwf-manage update`, from your own terminal — not through
Claude Code's Bash tool.** Its sandbox makes `.claude/` read-only, so both refuse there
before changing anything; see
[sandboxing limitations](.cwf/docs/sandboxing.md#limitations-read-before-relying-on-this).

**Important**: After install, restart Claude Code (or start a new conversation) for CWF skills to register. Then run `/cwf-init` to complete project setup.

After install, use the management script for ongoing operations:

```bash
.cwf/scripts/cwf-manage status          # show installed version
.cwf/scripts/cwf-manage list-releases   # list available versions
.cwf/scripts/cwf-manage update          # update to latest
.cwf/scripts/cwf-manage update v1.1.0   # update to specific version
.cwf/scripts/cwf-manage rollback v1.0.0 # revert to previous version
```

After an update or rollback, restart Claude Code (or start a new session) so it loads the
updated skills, agents, hooks and rules.

**Reviewing an update.** When you run an update as a CwF task, the changeset review sets aside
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

For either, put the four CwF directories back as they were committed, then re-run
the update:

```bash
git checkout HEAD -- .cwf .cwf-skills .cwf-rules .cwf-agents
git clean -fd -- .cwf .cwf-skills .cwf-rules .cwf-agents
.cwf/scripts/cwf-manage update <tag>
```

The `git clean` removes only untracked files under those four directories, which
are files the stopped update laid down.

`cwf-manage update` is run by the *installed* (old) script, so a fix to the
updater only reaches installs made **after** that fix. An install predating a
given fix cannot benefit from it through `update` alone — the limitation is
forward-only. If `update` fails across a large version gap, recover by
re-running the bootstrap installer for the target version, which performs a
clean remove-then-add:

```bash
CWF_FORCE=1 CWF_REF=<tag> CWF_SOURCE=<source-url> bash install.bash
```

This is a one-time manual step; subsequent `update`s use the freshly-installed
(fixed) `cwf-manage`.

## Manual Install

Two methods are available for manual installation. **read-tree** is the default and
preferred method; **copy** is the fallback for environments where read-tree cannot run.

| Method | Best for | Merge-free | Upgrade path |
|--------|----------|------------|--------------|
| **Git read-tree** (default) | Any repo; keeps a linear history | Yes | Re-run the installer / `cwf-manage update` |
| **File copy** (fallback) | Air-gapped environments, or where `git read-tree` is unavailable | Yes | Re-copy from newer release |

> **`subtree` is deprecated and refused.** Earlier CWF releases laid the trees down with
> `git subtree add --squash`, which forces a merge commit into your history. The installer
> now refuses `CWF_METHOD=subtree`. If you have an existing subtree install, `cwf-manage
> update` migrates it onto read-tree automatically; run `cwf-manage check-merges` to see
> whether old subtree merge commits remain in your history.

## Prerequisites

- **Git** 1.7+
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
git clone <cwf-repository-url> /tmp/cwf-source
cd /tmp/cwf-source && git checkout <tag-or-branch>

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
git fetch --no-tags /tmp/cwf-source HEAD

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

Re-run the quick-install script, or use `cwf-manage update`. Both clear the staging
prefixes and re-lay the new trees with no merge commit, leaving them — and the new
`.cwf/version` — staged for you to commit. Run either from your own terminal, not
Claude Code's sandboxed Bash tool (see above). Review the CWF CHANGELOG for
breaking changes before upgrading.

#### Format v2.2: migrating phase files

From the version that introduces task-file format v2.2, `cwf-manage validate` reports how
many top-level tasks still have phase files in the deprecated v2.1 format. Ask the agent to
migrate them, in steps; each top-level task is migrated with its subtasks:

1. **Report.** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` writes, per top-level task, a migration
   record (`implementation-guide/.migrations/v2.2/<task>.md`) listing what will change and
   every judgement item, each with an empty `reason:` line. It changes nothing else.
2. **Judgement.** The agent resolves each item (finishes a phase that is still open under
   v2.1, or edits only the text the converter cannot classify, or gives a reason) and fills
   its `reason:`, or you exclude the task (`--exclude=<task>`). Commit these edits and the
   records: the judgement commit. A `closure:` item is settled only by your own committed
   reason, never the agent's: see the glossary's
   [closure waiver](.cwf/docs/glossary.md#closure-waiver-migration).
3. **Write.** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2 --write`. CwF ships no
   allowlist entry for it, so its permission prompt is your confirmation; allowing it in your
   own settings, or running in auto mode, removes that confirmation. When any `closure:`
   reason is present, run it yourself in a terminal of your own: it asks you to type a
   confirmation there, and refuses that task when it has no terminal to ask at, as in
   Claude Code's shell (a leading `!` included). It refuses a task with an open item or
   with uncommitted changes, converts review blocks and records, and writes the `2.2`
   headers last. An interrupted run resumes when re-run with `--write`, before anything
   is committed. Commit all its changes in one commit: the mechanical commit.
   `cwf-manage validate` accepts a migrated or blank review record only from that
   commit, unchanged since.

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

If `fix-security` exits non-zero, stop: remove the `cwf-*` links under `.claude/` and the
four copied trees, and do not start Claude Code in this repo until it is reinstalled from
a source you have checked. As in Method 1, it checks only the recorded files, and a pass
shows they are intact, not that the source is genuine.

This copies:
- `.cwf/` — the complete tree: scripts, templates, documentation, Perl libraries, security hashes
- `.cwf-skills/cwf-*`, `.cwf-rules/cwf-*.md`, `.cwf-agents/cwf-*.md` — skills, rules, agents
- `.claude/{skills,rules,agents}/cwf-*` — symlinks into the staging prefixes

### Update

Run the symlink check from [Install](#install-1) against the newer source first; if it
passes, run [Remove](#remove-1), then the rest of Install. Removing first would leave no
working install if the new source fails the check. Review the CWF CHANGELOG for breaking
changes before upgrading. Then migrate any v2.1 phase files as in
[Format v2.2: migrating phase files](#format-v22-migrating-phase-files).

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
- **What CwF's part does.** `post-checkout.d/10-cwf-task-stack` keeps the task stack
  in step when you switch branch (`.cwf/docs/context/state-tracking.md`, "The Task
  Stack"). If it fails, git keeps the checkout and the part names `task-stack sync` as
  the repair. Between commits of a branch that predate CwF's hooks it does not run, so
  run `task-stack sync` after switching there.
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
