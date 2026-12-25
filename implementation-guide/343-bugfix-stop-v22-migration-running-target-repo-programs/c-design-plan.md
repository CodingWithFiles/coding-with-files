# Stop v2.2 migration running target repo programs - Design
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Stop v2.2 migration running target repo programs.

## Key Decisions
### Existing code (from a-)
- `migrate-v2.1-to-v2.2`: changes. Its git calls go through a private git directory (D1), its
  dirty check covers every tracked file (D2), and an unreadable object ends the run (D3).
- `CWF::Common::status_records`: changes. A caller may say how submodules are treated; the
  default stays, so its other callers see no difference.
- `CWF::Common::pinned_git`, `CWF::Common::paths_differing_from_head`: stay, and are reused.
- `CWF::PhaseSetHistory`: stays. `record-phase-sets --base-dir`, the one command that could have
  pointed it at another repository, runs no git.
- `cwf-history-scrub`: only its help changes (D4).

### D1: git reads the target from a private git directory
- **Decision**: at its start the migration makes a private git directory in a temporary
  directory, removed at exit. Every later git call that reads objects, the index or files uses it
  as `GIT_DIR`, and borrows three things from the target by environment variable: its work tree,
  its objects directory and its index file. Git then reads the private config, never the target's.
- **What it holds**: a `config` of a few fixed lines, `HEAD` with the target's commit id, an empty
  `refs`, and a link to the target's `info/exclude`. The script writes them itself. `git init`
  would take its hash and ref formats, and its hooks, from the operator's defaults. The config turns
  the file monitor off, because a relative monitor path in the operator's own config would start a file in the target.
- **Environment**: the script first deletes every inherited variable in
  `@CWF::Common::GIT_LOCATION_VARS`, as `cwf-history-scrub` does. An inherited `GIT_COMMON_DIR` would
  otherwise bring the target's config back: a probe confirmed it. The four variables are then set only
  for the calls that go through the private directory. The shared helpers find the project's own config by
  asking git from the current directory, and with the variables set they would answer for the target.
  They are set in the process environment, not passed to a helper, so the helpers keep
  their own settings, such as the one that stops `git status` from rewriting the index.
- **What still runs in the target**: `rev-parse` only, to find the repository, those paths and
  the commit id that `HEAD` names, and to ask for that id again where the script checks that `HEAD` has
  not moved. It does not open the commit. The private directory does that, and a missing commit stops
  the run as an unusable `HEAD` does today.
- If the private directory cannot be made, the run stops before any tree, with the cause.
- **Rationale**: git config can start a program in many ways, and new versions add more. Blocking
  each one failed three times in this design: a transport list of `none` let a remote named
  `none::x` run an alias, an empty list let `::x` do so, and an unguessable list was passed by
  `fetch.bundleURI`, which git follows before it looks at a transport. With no target config
  there is nothing to block, now or in a later git.
- **Rejected**: overriding `core.fsmonitor`, filters, transports and bundles one by one, for that reason.
  Also rejected: checking the target's config first, which FR1 rules out.
- **Details**:
  - The link keeps ignored files ignored. An ignore file that only the target's own config names is
    not read: a file it ignores counts as untracked and is refused. That is the safe direction.
  - A commit id of 64 digits means the target uses SHA-256, and the private config says so.
- **Trade-offs**: about 25 lines of setup, against one flag per known route. `Correct` over
  `Efficient`.

### D2: keep `git status`, and compare every tracked file's bytes
- **Decision**: `changed_paths` keeps its `git status` call, now through D1. Submodules are set to
  `dirty`: git compares the recorded commit only and does not enter the submodule. This departs from
  `docs/conventions/perl.md`, which asks a `status` call that feeds a refusal for `none`; that rule gets
  the exception, for a repository that is not trusted, and the call's comment gives the reason.
  Five changes meet FR4's table:
  - every regular file HEAD holds is compared by its bytes, not only phase and review files, so
    neither an index flag nor a line-ending conversion can hide a difference;
  - a symlink HEAD holds outside the phase and review files is compared by `readlink` with its
    object, because an index flag can hide its change too;
  - a regular file that HEAD holds, whose status is an unstaged change, is judged by its bytes
    alone, so a changed executable bit is accepted;
  - a submodule that HEAD holds is refused by name, whatever its state;
  - a file that cannot be opened is refused by name, before the files are hashed as a batch.
- A filter driver named in the attributes has no command in the private config, so git compares the
  file unfiltered and lists it as changed.
- **Unchanged**: staged and untracked files, renames, git's warnings, and the undo of a stopped
  run. If the operator staged that run's output, the undo restores the files and the check
  after it then refuses the tree for what is staged, as today.
- **Trade-offs**: a task directory holding a filtered or converted file is refused outside the
  phase and review files too. It can be excluded; no known CwF task directory holds one.
- A filter in the operator's own config can still run, as `git status` runs it for them anywhere. It is not a target
  program.

### D3: an unreadable object ends the run
- **Decision**: when `cat-file` fails, `at_head` asks `ls-tree` whether HEAD lists the path. Not
  listed is absent, as now. If it is listed, or `ls-tree` itself fails, one small sub prints the tree's
  refusal with its cause and exits with the status for a tree not written. `head_paths` does the same
  when its listing fails.
- `record_state` then needs neither its own `ls-tree` nor its `git-failed` state, and both go.
- **Message**: git cannot read the path (or the tree) from HEAD, its object is missing from this
  repository or damaged, and to migrate it in a full clone (one made without `--filter`).
- **Rationale**: an exit cannot be lost. `plan_tree` turns an exception from a task's plan into an open
  item with a success status, and returns early in places where a check at its end would be missed.
  Every object is read before a tree's first write, and before an undo touches a file, so the tree is unchanged.
- **Trade-offs**: later trees are not reached in that run, as today when a listing fails. A
  missing object nearly always means a partial clone, where every tree has the same remedy, and
  `--exclude` skips the tree.

### D4: `cwf-history-scrub` says that its repositories must be trusted
- **Decision**: its help says that `ORIGIN` and `DEST` must be repositories whose git config the
  operator trusts, and why: `verify` runs git in `DEST`, where the config can start a file-system
  monitor or a fetch, and on a git without the fix for CVE-2024-32465 the clone can start a fetch in `ORIGIN`.
- **Rationale**: it is an owner's tool for the owner's own repository, and `DEST` is a clone it made.
  `verify` reads refs and runs `fsck` and the privacy scanner there, so D1 would need the refs copied too.
- **Rejected**: turning off only the monitor. It would look like protection and leave the fetch open.
- **Trade-offs**: `Simple` over a wider `Correct`; FR3 allows this verdict.

### D5: messages do not send the operator to diagnose with git in the target
- **Decision**: no refusal suggests `git status`, `git ls-files` or `git check-attr`: in the target
  they would start what this task stops. The existing steps to commit, restore or revert stay; the
  help says that git commands run by hand in an untrusted repository can start its programs.

## Routes (AC1)
**Basis**: the git calls were logged by a wrapper while the migration's own tests ran, and
checked against the source. Each route was tried with a marker program on git 2.43, before and
after D1.

| Route | Call it reaches before the fix | Verdict |
|---|---|---|
| `core.fsmonitor` | `status` | closed by D1 |
| clean filter, `clean` or `process` | `status` | closed by D1 |
| a submodule's config | `status` | closed by D2: git does not enter it |
| fetch of a missing object: `uploadpack`, `core.sshCommand`, `core.gitProxy`, `credential.helper`, `ext::`, a transport run through an alias, `fetch.bundleURI` | `cat-file`, `ls-tree`, `status` | closed by D1: with no promisor remote configured, git does not fetch |
| hooks | none | closed by D1 also: the private directory has none, and no call writes the target's index or refs |
| `diff.*` programs, `gpg.program`, pager, editor | none | unreachable: no call shows a diff or a commit, and output is a pipe |
| any of these from `rev-parse` in the target | none | unreachable: it reads config and refs, and no object, index or work tree |

**Oldest git**: `GIT_DIR`, `GIT_WORK_TREE`, `GIT_OBJECT_DIRECTORY` and `GIT_INDEX_FILE` are all
older than 2.11, as are `rev-parse --git-path` and `--ignore-submodules=dirty`. `rev-parse` gives relative paths, which the migration
resolves itself, because the option for absolute ones is newer. SHA-256 needs a git that already reads the target.
A split index was tried on 2.43 only. A git that cannot find its second file fails the status
call, and nothing is written.

No route is left open in the migration, so FR2 asks for no warning there.

## Survey (AC4)
**How the list was made**: every shipped script, `install.bash` included, was searched for options,
positional arguments and environment variables that name a directory or repository. Each hit's git calls were
then logged or read.

| Command | Told of | Verdict |
|---|---|---|
| `migrate-v2.1-to-v2.2` | `--base-dir` | fixed here (D1–D3) |
| `cwf-history-scrub verify` | `DEST` | trust required, documented in its help (D4): `fsck`, `ls-files` and `diff-index` started the monitor in a probe |
| `cwf-history-scrub rewrite`, the clone | `ORIGIN` | trust required, documented in its help (D4). A patched git refuses the fetch: the probe printed "lazy fetching disabled" |
| `cwf-history-scrub rewrite`, other reads of `ORIGIN` | `ORIGIN` | safe: `symbolic-ref` and `rev-parse` only, which start nothing |
| `cwf-history-scrub rewrite`, `DEST` | `DEST` | safe: the script made it, so its config is git's own |
| `install.bash`, `cwf-manage update` | `CWF_SOURCE` | trust required, to be documented in `INSTALL.md`: they run the source's own scripts, so its config adds nothing |
| `cwf-manage list-releases` | `CWF_SOURCE` | trust required, to be documented in the same place: for a local source, git's server side runs in that repository under its config, as for the clone of `ORIGIN` |
| `cwf-laydown-prepare`, `cwf-apply-artefacts` | a source directory | safe: no git call is made in it |
| `record-phase-sets` | `--base-dir` | safe: with that option it runs no git |
| `cwf-check-tree-symlinks`, `security-review-classify`, `template-copier-v2.1`, `cwf-privgrep --config` | a directory | safe: no git call is made in it |

Ruled out by FR3: every other command, which works only in the repository it is run from.

## System Design
### Component Overview
- **The private git directory** (the migration): the only place git's config comes from.
- **`changed_paths`** (the migration): one list of a tree's differences from HEAD.
- **The unreadable refusal** (the migration): the one exit for an object git cannot read.

### Data Flow
1. `rev-parse` in the target gives its top directory, paths and commit; the private directory is made.
2. For each tree, the committed migration record is read, then `plan_tree` reads HEAD's objects and
   plans. An unreadable object ends the run here.
3. On `--write`, `changed_paths` compares HEAD, index and disk. Any difference ends it here.
4. Only then does it write.

## Interface Design
- `changed_paths` keeps its arguments and its three results.
- What a path's line in the refusal can add:
  - the existing note for a difference `git status` does not show. Its opening words, "git status shows
    it unchanged: an index flag", stay, because an existing test matches them and they state a fact.
    Its pointers to `git ls-files` and `git check-attr` go;
  - the path is a submodule: exclude the task;
  - the path cannot be read.
- When a regular file's bytes on disk are not HEAD's, one last line says that this is an edit, or a filter or
  line-ending conversion set by the repository's attributes, and that a task with a conversion
  must be excluded. The migration cannot tell the two apart without running the filter.
- `--help` and `INSTALL.md` describe the new refusals. Exit statuses do not change.
- `INSTALL.md`, "Installing from a local clone", says that a local source must be a repository whose
  content and git config the operator trusts, because installing runs its scripts and git runs in it.

## Constraints
- A path is shown only through `display`, as now: the target controls its name.
- The existing dirty-tree and clean-tree tests must pass unchanged (AC5).
- The changed scripts, module and docs that are hashed files get their recorded sums in the same commit.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [ ] Design review completed
- [x] D1 tried against a hostile target: monitor, filters, submodule, missing object with a bundle,
  SHA-1, SHA-256, split and sparse index. Nothing started, each status was right, and the index was unchanged

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The scope of the environment variables was changed in d-.

## Lessons Learned
Leaving the target's config out is simpler than overriding what it says, and it covers settings that nobody listed.
