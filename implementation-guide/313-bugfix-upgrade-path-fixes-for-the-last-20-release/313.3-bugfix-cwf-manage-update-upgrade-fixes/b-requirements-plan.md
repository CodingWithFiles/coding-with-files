# cwf-manage update upgrade fixes - Requirements
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for cwf-manage update upgrade fixes.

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

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
- **Correct over Simple (FR1):** the clean-tree check must still refuse every
  uncommitted change that is not a runtime file, since the laydown destroys what it
  does not keep. A blanket exemption of untracked files would be simpler and would let
  the owner's own new files under `.cwf/` be deleted without warning.
- **Simple and Correct over reach (FR2):** kept files stay where they are through the
  laydown; they are never copied elsewhere and written back. Nothing is held outside
  the tree, so there is nothing to secure, restore or lose on a refusal. Because the
  target release's installer does the laydown, this works from the first update *into*
  a release that has it. The cost: an update to a release older than this fix (a
  downgrade) still removes them; the task stack's own errors then name
  `task-stack sync`, which rebuilds it.
- **Useful over Simple (FR2, owner decision 2026-11-26):** the kept set includes the
  project's checked-in tool-check layers, which the laydown deleted without warning.
  This widens the task slightly; it was put to and accepted by the owner.
- **Correct over Simple (FR3, FR4):** the release check runs in the target installer,
  which a tampered release controls, so the running `cwf-manage` also compares the
  kept paths before and after and names any the update created. Two checks instead of
  one, because only the second is outside the release's reach.
- **Correct over Simple (FR6):** the owner chose directories under 0077 and files under
  0277 over a single 0077 umask (2026-11-26), so files land at or below their ceilings
  by construction. It costs a pre-pass in each install method.
- **Useful over Efficient (FR5):** the steps printed are only the ones that apply to
  the install, which costs a check per conditional step; printing every step always
  would be cheaper and would teach the reader to skip the list.
- No task-specific weighting factors.

## Functional Requirements
### Core Features
- **FR1 Runtime files do not stop an update.** The **runtime files** are the paths under
  `.cwf`, `.cwf-skills`, `.cwf-rules` or `.cwf-agents` that the install manifest's
  `gitignore-entries` artefact lists: today the task stack and its lock, the update
  lock, the sandbox violation log, the changeset-review capture log, and
  `.cwf/tool-check/<one directory>/settings.local.json`. The clean-tree check ignores a
  runtime file that is untracked and a regular file, whether or not the install's
  `.gitignore` lists it. Any other uncommitted change under the four directories
  (modified, deleted, staged or untracked) still refuses, as now, and names the path.
  That includes a change to a runtime file `HEAD` tracks, a runtime path that is not a
  regular file, and a `settings.local.json` at any other depth under `tool-check/`.
- **FR2 Kept files survive the update.** The **kept files** are the runtime files and
  the project's checked-in tool-check layers: the checked-in layer the tool-check hook
  reads for each registered plugin (today `.cwf/tool-check/bash/settings.json` and
  `.cwf/tool-check/agent-scope/settings.json`). Each kept file present before an update
  is present after it, at the same path with the same content and the same tracked or
  untracked state (a tracked one stays in the index unchanged), whether the update
  succeeds, is resumed, or is refused on sha256. Apart from the kept files, each of
  the four directories holds exactly the release's files after the laydown, by each
  method.
- **FR3 A release cannot supply a kept file.** A release whose tree carries an entry at
  a kept path is refused by both install methods before the consumer's tree changes.
- **FR4 The update names kept files it created.** The running `cwf-manage` records the
  kept paths present when the update begins, before the installer runs, by looking at
  each path without following a link; the update lock it takes itself is excluded.
  The record survives a stop and is used again by the resumed run. On a sha256 refusal,
  the message names each kept path present after the laydown that the record lacks,
  with a one-line command that removes it, to be run before Claude Code is restarted.
  This catches a release whose installer skips FR3.
- **FR5 Remaining steps on success.** An update that completes, including one whose
  only failure is staging `.cwf/version`, ends by listing the upgrade steps still to
  do for that install, in the order and with the step names of `INSTALL.md`
  § "Upgrading an existing install" (review, stage and commit; restart; `fix-security`
  once committed; `validate`; migrating v2.1 phase files). It names that section. The
  migration step appears exactly when `cwf-manage validate` would report phase files to
  migrate, and also when that check cannot run (it errs towards showing the step); it
  says that its `--write` with a closure waiver runs in the owner's own terminal. After
  the list, the closing restart notice stays the last line printed.
- **FR6 Owner-only laydown.** Both install methods (`read-tree`, `copy`) lay down the
  four CwF directories so that, before any repair pass runs, no laid-down directory or
  file has a group or other permission bit, and no file has a bit its recorded
  permission (`.cwf/security/script-hashes.json`) lacks. Directories stay writable by
  the owner, so the laydown and the steps after it (artefacts, version file) complete.
  Files outside the four directories, existing or created during the update (the git
  index, refs, `.gitignore`), get their modes from the process umask as now, and the
  process umask after the laydown (completed or failed) is unchanged. The
  `fix-security` clamp in the installer and `update`'s exact-mode pass stay.
- **FR7 A restore that removes what the release added.** The sha256-refusal message
  gives a restore for the four CwF directories and `.githooks` that, followed as
  printed: unstages what the update staged; restores only what `HEAD` tracks; removes
  everything else there, files the release added included, except the untracked kept
  files; and ends with a check that must print nothing, kept files present or not.
- **FR8 The refusal says what to do around the restore.** The same message says to quit
  Claude Code first and to save the owner's own uncommitted `.githooks` parts, and
  points to `INSTALL.md` § "Undoing an uncommitted upgrade" for the files outside those
  directories.
- **FR9 Docs agree.** `INSTALL.md` describes the update as it now behaves: step 2's
  dirty-tree line no longer has to cover CwF's runtime files; the runbook names the
  remaining-steps output; § "Undoing an uncommitted upgrade" gives the same restore as
  FR7. The manual laydowns (§ "Method 1: Git read-tree", § "Method 2: File Copy") keep
  laying down under the process umask with `fix-security` as the clamp, and say so.

### User Stories
- **As an** owner upgrading an install whose `.gitignore` predates a runtime file, **I
  want** the update to start **so that** I do not commit an ignore line by hand first.
- **As an** agent working after an upgrade, **I want** the task stack and the steps left
  in front of me **so that** I do not rediscover them.
- **As an** owner with tool-check deny rules, **I want** them to survive an upgrade **so
  that** the control I set is still in force.
- **As an** owner whose update refused a release, **I want** a restore I can paste **so
  that** nothing from that release loads when I restart Claude Code.

## Non-Functional Requirements
### Usability (NFR2)
- Every printed command is one line without `\` continuations, so it pastes from a
  terminal intact.
- The remaining-steps lines name steps as `INSTALL.md` names them.

### Maintainability (NFR3)
- The paths the clean-tree check ignores are exactly the runtime files, and they equal
  the manifest's `gitignore-entries` lines under the four directories; the tool-check
  layers kept are exactly the hook's checked-in layer paths for its registered
  plugins; tests fail when either differs.
- The restore commands in the refusal message are those `INSTALL.md` gives; a test
  fails when the two differ.

### Security (NFR4)
- The exemption covers only runtime files, matched as exact paths or the one
  `tool-check` pattern limited to a single directory component; never a directory or
  a broader glob.
- A runtime path is exempt only as an untracked regular file, checked without
  following a link.
- At no point the update can stop does a kept file's content exist anywhere but its
  own path.
- The restore runs no hook from the laid-down tree.

## Constraints
- Perl per `docs/conventions/perl.md` (core modules only, I/O through `CWF::IO`) in
  `cwf-manage`; `install.bash` stays bash.
- These fixes reach an install only once it carries them (parent Risk 4): the update
  that installs them runs the old `update`. FR2, FR3 and FR6 are in the installer, so
  they apply from the first update into a release that has them.
- Hashes refreshed in the same commit for every changed recorded file.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, as in a-.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly; they share
  `cmd_update` and its tests.

One signal: no further decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1, NFR4): with each runtime file present and untracked, and a `.gitignore`
  without their lines, the update proceeds. It refuses, naming the path, with: any
  other untracked, modified, deleted or staged change under the four directories; a
  modified runtime file `HEAD` tracks; a runtime path that is a symlink or a
  directory; `.cwf/tool-check/a/b/settings.local.json`; and a sibling such as
  `.cwf/task-stack.old`.
- [ ] AC2 (FR2, NFR4): by each method, each kept file present before an update (the
  runtime files untracked; the two tool-check layers tracked) is byte-identical and in
  the same tracked state after a successful update, a resumed update and a sha256
  refusal; the four directories otherwise match the release's tree; after an update
  stopped part-way and after one completed, no copy of a kept file exists in the git
  directory, the temporary directory or anywhere else under the repository.
- [ ] AC3 (FR3): by each method, a release carrying
  `.cwf/tool-check/bash/settings.local.json` is refused with the consumer's tree
  unchanged.
- [ ] AC4 (FR4, FR7): with an installer that skips FR3 and creates a kept file, then
  exits as a sha256 failure: the message names that file with its removal line, and
  not the update lock or the owner's existing kept files. The same holds when the
  first run stopped part-way after creating it and the resumed run refuses. Following
  the printed lines removes it and keeps the owner's kept files.
- [ ] AC5 (FR5, NFR2): an update that completes prints the remaining steps in
  `INSTALL.md`'s order and with its step names, naming the section, also when staging
  `.cwf/version` fails; the migration step, with its own-terminal note, appears with
  v2.1 phase files present and when the check fails, and not otherwise; the restart
  notice is last.
- [ ] AC6 (FR6): after the laydown by each method, with the repair passes not yet run,
  every laid-down entry has no group or other bit and every recorded file is at or
  below its recorded mode; a file outside the four directories keeps its mode; a full
  update by each method then completes, and a following `git add` and `git commit`
  succeed; the process umask is unchanged after a completed and after a failed laydown.
- [ ] AC7 (FR7, FR8, NFR4): in a repo whose `.gitignore` lacks the runtime lines, with a
  task stack present, where an update laid down a release that adds files and a hook
  that would leave a mark: running the refusal message's restore lines as printed
  removes the added files, keeps the task stack, leaves no mark, and leaves the check
  line's output empty. The message names quitting Claude Code, saving `.githooks` parts
  and the `INSTALL.md` section.
- [ ] AC8 (NFR2, NFR3): every command the refusal and the remaining-steps output print is
  one line without `\`; tests fail when the ignored set differs from the manifest's
  runtime lines, the kept tool-check layers from the hook's checked-in layer paths, or
  the printed restore from `INSTALL.md`'s.
- [ ] AC9 (FR9): `INSTALL.md` describes the refusal, the dirty-tree case, the restore,
  the remaining-steps output and the manual laydowns' modes as the code now behaves.
- [ ] AC10: `prove -rQ t/` passes and `cwf-manage validate` is OK.

## Review: requirements

Run key: `8197aeadfc1f-1795731658`

### Improvements Review

**State**: findings

Summary: two trade-off bullets cite the wrong requirement numbers after renumbering, pointing the umask and remaining-steps rationale at the neighbouring requirements; otherwise the requirement set is already minimal

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/requirements/8197aeadfc1f-1795731658/improvements.md`

### Misalignment Review

**State**: findings

Summary: the kept tool-check layers are tied to tool-check-seed, which writes only the bash checked-in layer, so the agent-scope project layer would drop out of the kept set; the hook's layer_paths is the real source

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/requirements/8197aeadfc1f-1795731658/misalignment.md`

### Robustness Review

**State**: findings

Summary: on a resumed update, a kept file planted by the stopped laydown counts as pre-existing, so a sha256 refusal never names it and the restore keeps it; also a restore reverts edited tracked runtime files, the owner-only umask can reach git's own files, and a staging-failed update prints no remaining steps

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/requirements/8197aeadfc1f-1795731658/robustness.md`

### Security Review

**State**: findings

Summary: a planted kept file such as a trusted tool-check settings.local.json can survive a sha256 refusal, because the release's own installer runs the release check, the printed restore spares it, and a resumed update loses the before-update snapshot

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/requirements/8197aeadfc1f-1795731658/security.md`

### Best-Practice Review

**State**: findings

Summary: trade-off labels cite the wrong requirement numbers after renumbering, the kept-path release check is bundled with a refusal-message case it appears to rule out, and the no-copy security rule is tested only for leftovers in two directories

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/requirements/8197aeadfc1f-1795731658/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1–AC9 met (g-); AC10 suite and validate green.

## Lessons Learned
Naming the kept files by their sources (install manifest, hook plugin list) let drift tests pin them.
