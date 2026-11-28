# cwf-manage update upgrade fixes - Design
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Review Anchor**: acaa819f8bb61e9b7367674f033cbf7b53da9f81
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for cwf-manage update upgrade fixes.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `cwf-manage` `dirty_records`: changes — filters untracked runtime files out of its
  porcelain records instead of one `:(exclude)` for the update lock (D2). Correct over
  Simple: a filter that checks type and tracked state, not a pathspec.
- `cwf-manage` `cmd_update`: changes — records kept paths before the installer (D3),
  prints the remaining steps on completion (D6). The resume marker gains the record.
- `cwf-manage` `$refuse_tampered`: changes — prints the kept files the update created
  (D3) and the restore from `INSTALL.md` (D5) as separate lines.
- `scripts/install.bash` `install_read_tree`, `install_copy`: change — the clear spares
  kept files, directories are made 0700 first, files are written under umask 0277 (D4).
  The copy method's `chmod u+rx` raise goes: `cp` keeps the source's execute bits
  (POSIX), so under 0277 a script lands 0500 without it. The comment above the clear
  ("`read-tree --prefix` refuses to overlay an existing prefix") stays true for the
  design: the prefix is still emptied from the index before `read-tree`, and tracked
  kept entries are put back afterwards (D4). A new exit code, 5, means "the release
  carries a kept path" (1 is `die`, 2 a missing prerequisite, 3 "already installed",
  4 the release fails its manifest); the helper and `install.bash` both use it.
- `post_install`'s `fix-security` clamp and `update`'s exact-mode pass: stay (FR6).
- `INSTALL.md`: changes — FR9.

### Architecture Choice
- **Decision**: one new library module, `CWF::KeptPaths`, is the single statement of
  which paths are kept. `cwf-manage` (the running, trusted copy) uses it for the
  clean-tree filter and the before/after record. A new Perl helper,
  `cwf-laydown-prepare`, shipped in the release and run by its `install.bash`, uses the
  release's copy of the module for the release check, the clear and the directory
  pass. `install.bash` keeps orchestrating git.
- **Rationale**: the paths come from two existing sources (the manifest's
  `gitignore-entries`, the tool-check hook's checked-in layers), and both programs
  need the same answer. Bash cannot read the manifest's JSON; Perl can, and the helper
  lets `install.bash` stay the orchestrator it is.
- **Trade-offs**: Simple over Efficient — one more helper file and one module, rather
  than inline bash with a hard-coded list (≈3× less code, but a third copy of the list,
  which is the drift FR1 fixes). Correct over Simple for the tool-check layers: the
  module holds the plugin directory list (`bash`, `agent-scope`) as a constant, and a
  test asserts it equals the hook's `PLUGINS` mapped through `plugin_dir`, rather than
  moving `PLUGINS` out of the hook (which would touch a hashed hook for no behaviour
  change).

### Technology Stack
- **cwf-manage, cwf-laydown-prepare, CWF::KeptPaths**: core Perl, I/O through `CWF::IO`
  (`docs/conventions/perl.md`).
- **install.bash**: bash, as now; works on bash 3.2 (no `mapfile`).
- **git**: nothing depends on how a git version treats `read-tree --prefix` over a
  populated prefix. The tracked kept entries are saved with `git ls-files -s -z`,
  removed with the rest of the prefix, and put back with
  `git update-index -z --index-info` after `checkout-index` (D4). The release check
  (FR3) guarantees no release entry collides with them.

## System Design
### Component Overview
- **D1 `CWF::KeptPaths`** (`.cwf/lib/CWF/KeptPaths.pm`, new).
  - `runtime_matchers($manifest_text)`: takes the manifest's *content*, never a path,
    so each caller decides which copy it trusts. The `gitignore-entries` lines under
    one of the four destination directories, taken from `CWF::Upstream::source_pairs`
    (already pinned equal to `install.bash`'s `CWF_PAIRS` by `t/upstream-pins.t`), not
    a fresh list. Each component must match
    `[A-Za-z0-9._-]+`, or be exactly `*`; `.`, `..` and empty components die, as does
    any other character (quote, `$`, space, glob characters, `**`). The manifest is
    release-controlled input, and these strings end up in paste-ready commands (D3,
    D5), so only these shapes are accepted. `*` stands for exactly one component.
  - `layer_paths()`: `.cwf/tool-check/<dir>/settings.json` for each `<dir>` in the
    constant plugin-directory list.
  - `present($root, $matchers)`: every kept path that exists, as path → type
    (`file`, `link`, `dir`, `other`). Each leading component is checked with `lstat`
    too: at the first one that is a link or not a directory, that component is
    reported (as `link` or `other`) instead of the path below it, and nothing under it
    is looked at. A `*` component is expanded by reading that one directory.
  - `is_runtime($path, $matchers)`: whether a repo-relative path matches a runtime
    file.
- **D2 Clean-tree filter** (`dirty_records`): the porcelain `-z` records as now, minus
  each `??` record whose path `is_runtime` and whose `lstat` is a regular file. Every
  other record stays, so a tracked runtime file with changes, a symlink, a directory
  (listed by its files with `--untracked-files=all`, or as itself when empty) and a
  nested `settings.local.json` still refuse. The `:(exclude)` of the update lock goes;
  the lock is a runtime file. A manifest that cannot be parsed fails the check closed.
- **D2a Which manifest** (`cmd_update`): the matchers are parsed **once**, before the
  installer runs, and held in memory for D2, D3 and D5.
  - **Resume check**: `resuming_update` also calls `dirty_records`, to see whether the
    stopped laydown is on disk. Once the marker's `HEAD` matches, it parses `HEAD`'s
    committed manifest (`head_blob`) and uses that parse for its own dirty check and
    for the rest of the run. A `HEAD` with no committed manifest fails closed: "cannot
    resume: .cwf/install-manifest.json is not committed", with the bootstrap reinstall
    line the resume branch already gives for a missing `.cwf/version`.
  - **Ordinary update**: the installed manifest's bytes are read once, passed to
    `validate_install_manifest_sha` through its existing content argument, and those
    same bytes are parsed. When that check has nothing to compare (no recorded sha), the
    bytes are parsed unverified, as the rest of the update already trusts them. With no
    manifest file at all (an install older than the manifest), the matchers are just
    the update lock, which is today's behaviour, and a NOTE says runtime files are not
    exempt on this install.
  Nothing after the installer starts reads the laid-down manifest or loads code from
  the laid-down tree; only `cwf-laydown-prepare` reads the release's own copy, for the
  release's own laydown. On a fresh install with no `HEAD` there is no marker, and the
  record lives in memory only.
- **D3 Before/after record** (`cmd_update`): after the lock and before the installer,
  `present()` over the in-memory matchers and layer paths, minus the update lock, is
  the *before* set. The run that took it uses that in-memory copy; it also writes it
  into the resume marker (D7) for a later resume. `$refuse_tampered` takes `present()`
  again with the same in-memory matchers and, for each path not in the record, prints
  a removal line: `rm -f -- '<path>'` for a file or link, `rm -rf -- '<path>'`
  otherwise, single-quoted. Matcher validation (D1) means a recorded or found path can
  hold a quote or control character only in a `*`-expanded component read from disk;
  such a path is printed through `display()` with "remove it by hand" instead of a
  command. If the after-set itself fails, the message says "cannot list kept files;
  inspect `.cwf/tool-check/` and the runtime paths by hand" and still prints the
  restore. A marker with no record (written by an older `cwf-manage`) names every
  untracked kept file present as "cannot tell whether this update created it".
- **D3a Boundary of the backstop**: the release's installer and helper run as the
  owner, so a hostile installer can write anywhere the owner can, the resume marker
  included. The before/after check catches a release whose installer skips FR3 (a
  broken or partly tampered release), not a hostile installer. On a first run the
  record is in memory, out of the installer's reach. On a resume it comes from the
  marker the stopped run's installer could have rewritten: an accepted residual, as
  the rest of a resume already trusts that stopped laydown. The present/absent
  comparison cannot see a kept file the release *overwrote*; that case is closed
  before anything changes by the trusted release check in D3b, not by this backstop.
  The record's entries are
  not checked against the matchers (owner decision, 2026-11-26): it is only subtracted
  from a set of kept paths, so a non-kept entry changes nothing printed, and D7's shape
  checks refuse a corrupt marker.
- **D3b Trusted release check** (`cmd_update`): in the existing pre-update check step,
  after the clone is checked out and before the marker is written or the installer
  runs, the running `cwf-manage` runs the FR3 check itself against `$clone_dir`, with
  its own `CWF::KeptPaths` and in-memory matchers (`lstat` on each leading component,
  paths mapped through `CWF::Upstream::source_of`). A hit refuses with the exit-5
  wording (nothing changed, do not re-run against this release). This is trusted code
  reading untrusted data before any change, so it covers a kept file the release
  would create *or overwrite*; the release's own check in D4.1 stays as defence in
  depth for a fresh install, which has no `cwf-manage` running.
- **D4 `cwf-laydown-prepare`** (`.cwf/scripts/command-helpers/`, new; run by the
  release's `install.bash` from its own clone, so it is the target's code like the
  rest of the laydown). `--source=<clone> [--list-kept=<file>] <src>:<dest>...`, run in
  the consumer root:
  1. **Release check (FR3)**: refuses, exit 5, naming the path, when the source holds
     any entry (`lstat`, each leading component too) at a kept path mapped back to its
     source directory through the `<src>:<dest>` arguments it is given. Nothing has
     changed yet. `install.bash` prints the full advice itself before passing 5 on
     (the release carries a kept path, nothing in the tree changed, do not re-run
     against this release), so an older `cwf-manage`, which reads 5 as a failed
     laydown, still shows it. A new `cmd_update` maps 5 to its own message. On an
     ordinary update it says nothing changed, removes the marker and prints no re-run
     banner. On a resume it keeps the marker, says the stopped laydown is still on
     disk, and prints the D5 restore.
  2. **Clear**: under each `<dest>`, removes every entry except kept paths and the
     directories that lead to them; never follows a link; a link where a directory is
     expected is removed as a link.
  3. **Directories (FR6)**: creates every directory of the source tree under `<dest>`
     with mode 0700 (set explicitly, so the umask cannot widen or narrow it), and sets
     an existing release directory to 0700. Directories that hold only kept files are
     left alone. It creates them with `mkdir` and checks each existing one with `lstat`
     (a link refuses), rather than `CWF::DirWalk::in_dir`: that walks one path by
     `chdir` with a dev:ino check per step, built for a single deep path under an
     attacker-writable root, and a whole-tree pass over the owner's own directory
     needs only the no-link check.
  4. Only when `--list-kept` is given (the read-tree method): writes the kept paths
     present as `file` or `link` leaves, NUL-separated, never a reported leading
     component. `install.bash` passes a path inside its private `$TMPDIR_CWF`
     (`mktemp -d`, removed by its EXIT trap); the helper writes it with
     `CWF::IO::write_bytes` at mode 0600 (temp file and rename, so a planted link is
     replaced, not written through), per `docs/conventions/perl.md` (owner decision,
     2026-11-26, over a raw `O_EXCL` `sysopen`).
  Exit 0 done, 5 release refused, 1 any other failure. The body runs as
  `eval { ...; 1 } or do { my $err = $@; ...; exit 1 }`, keyed on the block's return
  value rather than on `$@`, so a false-valued exception cannot read as success and
  only the release check can produce 5. `install.bash` captures the status in an
  errexit-safe form, as it does for `fix-security`.
- **D4 `install.bash`**:
  - `install_read_tree`: after the symlink guard and fetch, runs the helper with
    `--list-kept`. When the list is non-empty it saves the tracked entries of the
    listed paths, taken from `HEAD` when there is one
    (`git --literal-pathspecs ls-tree -r -z HEAD -- <listed paths>`, a format
    `update-index --index-info` accepts), else from the index
    (`git --literal-pathspecs ls-files -s -z -- <listed paths>`), into
    `"$TMPDIR_CWF/kept-index"`. Taking them from `HEAD` means a resumed run, whose
    stopped predecessor already removed them from the index, still finds them. Then
    `git rm -r --cached` of the prefixes as now, `read-tree` as now,
    `( umask 0277; git ls-files -z -- <dests> | git checkout-index -f -z --stdin )`,
    and, only when the save is non-empty,
    `git update-index -z --index-info < "$TMPDIR_CWF/kept-index"`, whose failure
    dies. An empty list skips both the save and the restore, so no empty pathspec
    ever reaches git. `--literal-pathspecs` stops a name read from disk (a `*`
    expansion) acting as a glob. The tracked kept files are never in the index while
    `checkout-index` runs, so it cannot overwrite them. The list is read with
    `while IFS= read -r -d ''`, into an array used only when non-empty (bash 3.2
    under `set -u`). The `rm -rf -- "$dest"` goes.
  - `install_copy`: runs the helper without `--list-kept` (no index steps), then
    `( umask 0277; cp -R "$src/." "$dest/" )` per pair; the forced `rm -rf` and the
    `chmod u+rx` raise go.
  - The umask is set only inside those subshells, so refs, `.gitignore` and everything
    after the laydown get the process umask (FR6). One exception: `checkout-index`
    records stat data and rewrites `.git/index` inside the subshell, so the index
    briefly lands 0400. The `update-index --index-info` that follows runs outside it
    and rewrites the index (by lockfile and rename) with the process umask; in the copy
    method the index is never written.
- **D5 Restore text** (FR7): one function in `cwf-manage` renders the four lines from
  the runtime matchers:
  1. `git -c core.hooksPath=/dev/null reset -q HEAD -- <dirs> .githooks`
  2. `git ls-tree -z --name-only HEAD -- <dirs> .githooks | xargs -0 git -c core.hooksPath=/dev/null checkout HEAD --`
  3. `git -c core.hooksPath=/dev/null clean -fd -e '/<runtime>' ... -- <dirs> .githooks`
     (`-e` adds an ignore rule, so `clean` without `-x` leaves those files;
     `/.cwf/tool-check/*/settings.local.json` matches one component, as gitignore does)
  4. `git status --short -- <dirs> .githooks ':(exclude,literal)<runtime>' ... ':(exclude,glob).cwf/tool-check/*/settings.local.json'`
  `INSTALL.md` § "Undoing an uncommitted upgrade" carries the same four lines; a test
  renders them from the repo's manifest and compares.
- **D6 Remaining steps** (`print_remaining_steps`), printed after "Updated to …" and
  before the restart notice, and on the staging-failure exit before its advice:
  ```
  [CWF] Upgrade steps left (INSTALL.md, "Upgrading an existing install"):
  [CWF]   3. Review what it changed, stage it and commit it (step 3 lists the files).
  [CWF]   4. Restart Claude Code (see the last line).
  [CWF]   5. Once the upgrade is committed: .cwf/scripts/cwf-manage fix-security
  [CWF]   6. .cwf/scripts/cwf-manage validate, and act on each line it reports.
  [CWF]   7. Migrate v2.1 phase files in a task of their own; its --write with a closure waiver runs in your own terminal.
  ```
  Line 7 is printed when validate's unmigrated check (the code behind
  `CWF::Validate::Workflow::unmigrated_tasks`) reports a task, and when that check
  dies. The step numbers and names are `INSTALL.md`'s; a test compares them.
- **D7 Resume marker**: `resume_head=<sha>\n`, then one `kept=<hex>\n` per before
  path (hex of the bytes, so a name cannot break the format), then `kept_end\n`. At
  most 64 `kept=` lines and 255 bytes per path; more, or longer, refuses the update
  before the laydown with "too many or too long kept paths under .cwf/tool-check/
  (<n>): remove the ones you do not need, then re-run". The read limit follows from
  those bounds (64 × (5 + 510 + 1) bytes plus the two framing lines, under 33 KiB).
  The parse accepts this shape or the old one-line shape (no record); anything else
  is refused as now.

### Data Flow
1. `cmd_update`: lock → resume check (marker; if it applies, `HEAD`'s manifest parsed
   into the matchers, dirty check with them, record read back) → otherwise the
   installed manifest read, checked and parsed into the matchers (D2a) → clean-tree
   check (D2) → clone and pre-check as now, plus the trusted release check (D3b) →
   before set (D3, in memory) → marker with record (D7) → installer.
2. Release `install.bash` → `cwf-laydown-prepare` (D4: release check, clear, 0700
   directories, tracked-kept list) → git index steps or `cp` under umask 0277 →
   `post_install` as now (links, `fix-security` clamp, settings, seed, version).
3. Back in `cmd_update`: exit 5 → the release-refused message (D4.1); exit 4 or a sha
   mismatch → `$refuse_tampered` (D3 removal lines and D5 restore, both from the
   in-memory matchers and record; FR8 lines); otherwise artefacts, settings, exact
   modes, version file, marker removed, staging, remaining steps (D6), restart notice.

## Interface Design
### API Endpoints
- `cwf-laydown-prepare --source=<clone-dir> [--list-kept=<file>] <src>:<dest>...` — exit
  0 / 1 / 5 as in D4. Run with cwd = the consumer's root.
- `CWF::KeptPaths::runtime_matchers($manifest_text)`, `layer_paths()`,
  `present($root, $m)`, `is_runtime($path, $m)`.

### Data Models
```
matcher   { path: '.cwf/task-stack' }                 # exact
          { glob: '.cwf/tool-check/*/settings.local.json', re: qr{...[^/]+...} }
present   { '<repo-relative path>' => 'file' | 'link' | 'dir' | 'other' }
marker    resume_head=<40|64 hex>\n (kept=<hex>\n){0,64} kept_end\n
```

## Constraints
- The fixes in `install.bash` and the helper reach an install from the first update
  into a release carrying them (the target's installer runs); the `cwf-manage` fixes
  from the update after that (b- Constraints).
- `cp -R "$src/." "$dest/"` onto an existing directory is checked on Linux in g-; BSD
  `cp` behaviour on existing directories is read from its manual, not run.
- `cwf-manage`, the new helper and the new module are registered in
  `.cwf/security/script-hashes.json`, with hashes refreshed in the same commit.
  `scripts/install.bash` has no entry there (it lives outside the laid-down trees) and
  stays unregistered.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, as in a-.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly; D1 underlies D2–D5.

One signal: no further decomposition.

## Validation
- [ ] Design review completed (three rounds at most)
- [ ] Each FR and NFR in b- maps to a D-item: FR1→D2; FR2→D4; FR3→D3b, D4.1; FR4→D3, D7;
  FR5→D6; FR6→D4; FR7→D5; FR8→D3/`$refuse_tampered`; FR9→`INSTALL.md`;
  NFR2→D5, D6 (a test renders every printed command and refuses any `\` continuation;
  D6's step names are compared with `INSTALL.md`); NFR3→D1, D5, D6 tests;
  NFR4→D1, D2, D2a, D3a, D4.2.
- [ ] Integration points verified: `read-tree --prefix` with existing entries (probed)

## Review: design

Run key: `f783a42f4026-1795734056`

### Improvements Review

**State**: findings

Summary: the copy install method still makes the new laydown helper write a kept-path list file that only the read-tree method's index steps read; making that output optional removes an unread artefact and a failure path

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/design/f783a42f4026-1795734056/improvements.md`

### Misalignment Review

**State**: findings

Summary: the laydown helper's kept-path list is written by a raw O_EXCL sysopen, which the Perl I/O rule forbids and which an earlier helper already replaced with CWF::IO's symlink-safe atomic write; use write_bytes at 0600 instead

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/design/f783a42f4026-1795734056/misalignment.md`

### Robustness Review

**State**: findings

Summary: the installer's save-and-restore of kept index entries runs git ls-files with an empty or directory pathspec when no kept file is present, restoring the old release's whole index over the new one; and on a resumed laydown it saves from an index the stopped run already emptied, so tracked kept files end up staged for deletion

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/design/f783a42f4026-1795734056/robustness.md`

### Security Review

**State**: findings

Summary: only the release's own installer refuses a release that ships a kept path, and the before/after record compares presence only, so an overwritten owner tool-check layer goes unnamed; kept paths also reach git as glob rather than literal pathspecs

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/design/f783a42f4026-1795734056/security.md`

### Best-Practice Review

**State**: findings

Summary: the laydown helper promises any exception exits 1, but an eval tested on the error variable reads a false-valued exception as success and exits 0 over a half-prepared tree; key success on the eval block returning true

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/design/f783a42f4026-1795734056/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, plus D3b (trusted check, exit 5) and, from f- review, the release lib dir dropped from `@INC` while the steps print.

## Lessons Learned
A guard on a module-name prefix is not a guard on a directory.
