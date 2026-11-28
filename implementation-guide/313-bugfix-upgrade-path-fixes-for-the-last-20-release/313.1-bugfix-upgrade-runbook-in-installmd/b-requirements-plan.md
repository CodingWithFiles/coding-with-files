# upgrade runbook in INSTALL.md - Requirements
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Give `INSTALL.md` one ordered upgrade runbook for an existing install (a- Goal), covering
the three items of parent 313's group 1: the runbook's docs half, `update` as the only
route for an existing install (with `file://` a valid source), and `fix-security` before
an old install's first validate.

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
Useful over Simple, about 3×: the runbook adds a section rather than only correcting the
existing two-line Update paragraph, because both known upgrades needed the full order. Correct
over Efficient: each step rests on a fact checked against the code (Domain Facts), not copied
from the backlog entry. No task-specific factors.

## Domain Facts
Facts about the system the requirements rely on, each with where it was confirmed. A
requirement that cites one is wrong if the fact is.
- **DF1**: from `v1.1.307`, `update` refuses before changing anything when `.claude/` is
  not writable, as in Claude Code's sandbox (`cwf-manage` 596–602, added by Task 292,
  `git log -S claude_targets_unwritable`). An older updater has no such check and can fail
  part-way.
- **DF2**: `update` applies the non-script artefacts (`.gitignore` lines, the `CLAUDE.md`
  preamble, the rules links, the `post-checkout` hook) through `cwf-apply-artefacts`;
  `scripts/install.bash` does not (`cwf-manage` 731–735).
- **DF3**: from `v1.1.155`, `update` sets every recorded file to its exact recorded mode
  and refuses a sha256 mismatch as its last laydown step (`apply_exact_perms_or_die`,
  `cwf-manage` 740–742; added by Task 155, `git log -S apply_exact_perms_or_die`). An
  install laid down by an installer that set no modes (before Task 292, `7eff1a89`,
  `install_copy` only ran `chmod u+rx` and `post_install` did not call `fix-security`) and
  not since updated fails its first `validate` on permissions. Any later `git checkout` or
  fast-forward rewrites the files it touches with the process umask, above their recorded
  ceilings (seen on this repository, 2026-11-25: 17 permission-only violations after a
  fast-forward). `fix-security` only lowers modes; it exits 3 on a sha256 or missing-file
  failure, and 1 when the manifest is missing or unreadable (no sha256 check ran) or a
  `chmod` failed (`cmd_fix_security`, `cwf-manage` 1743–1781). `update`'s own sha256
  refusal prints the restore it needs (`$refuse_tampered`, `cwf-manage` 712–725): the four
  trees back to `HEAD`, deleted `cwf-*` links back, and its changes to `CLAUDE.md`,
  `.gitignore` and `.claude/settings.json` reverted.
- **DF4**: `update` takes its source from `CWF_SOURCE`, else `cwf_source` in
  `.cwf/version` (`resolve_source`, `cwf-manage` 169–176); a source lacking the target
  ref fails "Invalid ref" (`cwf-manage` 319). The manifest check proves a release is
  consistent with itself, not where it came from.
- **DF5**: `update` refuses a dirty tree under the CwF directories (`check_clean_tree`).
  From `v1.1.307` an update that stops part-way is finished by re-running it
  (`resume_marker_path`, added by Task 292); an older one is not, and needs the restore
  steps (`INSTALL.md` 109–129).
- **DF6**: skills, agents and hooks load at session start, so a restart comes after
  `update` and before anything that uses the new skills (`cwf-manage` `$RESTART_NOTICE`).
- **DF7**: `validate` names each config change, the phase-set backfill and the backlog
  layout fix in its own fix lines (`CWF::Validate::Config`; `cwf-manage` 1209;
  `CWF::Backlog`).
- **DF8**: the v2.2 converter refuses a task with an open item (`INSTALL.md` 275–276), and
  an upgrade task's own reviewed phases are open while it runs, so the migration runs in
  its own task after the upgrade's task closes; its waiver confirmation needs a terminal
  (`INSTALL.md` 272–275; `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` 235).
- **DF9**: `update` follows `install.bash` from Task 155 (`cfe1a6e9`), `CWF_SOURCE` from
  Task 115 and `fix-security` from Task 120 (CHANGELOG entries for those tasks), so the
  first release carrying all three is `v1.1.155`.
- **DF10**: `validate` and `fix-security` check only files the manifest records; an
  unrecorded file passes both (`INSTALL.md` 236–240).
- **DF11**: `update` needs `.cwf/version` (`read_version_file`, `cwf-manage` 138), which only
  `scripts/install.bash` writes (`install.bash` 422–437); the manual Install steps do not
  create it. It clones its source with `git clone` (`cwf-manage` 622), so the source must
  be a git repository.

## Functional Requirements
### Core Features
- **FR1**: `INSTALL.md` gives one ordered list of the steps to upgrade an existing install,
  in this order: read the CHANGELOG; run `cwf-manage update <tag>` (DF1, DF2), whose own
  sha256 refusal is the upgrade's integrity gate (DF3); review what it staged, linking the
  existing "Reviewing an update" text, then commit; restart Claude Code (DF6); once the
  upgrade commit is on the working branch, run `cwf-manage fix-security` to repair the
  modes a checkout or fast-forward rewrote (DF3); run `cwf-manage validate` and act on each
  line it reports (DF7); migrate v2.1 phase files in a task of their own (DF8), linking
  `#### Format v2.2: migrating phase files` as the single home of those steps. It also
  says to run `fix-security` after any later checkout that leaves permission violations,
  and before `validate` on an install not yet upgraded (DF3).
- **FR2**: The owner-terminal steps are named as such, with the reason: `update` (DF1), a
  forced re-install in the recovery case (DF1), and the migration's `--write` when a
  closure waiver is present (DF8).
- **FR3**: No passage presents a re-install as a way to update an existing install: neither
  the quick installer nor Method 2's manual re-copy. The doc says `cwf-manage update` is
  the route, and that a re-install does not apply `update`'s non-script artefacts, naming
  the current ones as examples (DF2).
- **FR4**: The recovery case re-runs the installer once, reviews and commits what it
  staged (`update` refuses a dirty tree, DF5), then runs `cwf-manage update <tag>` so the
  artefacts are applied. It applies to an install stuck on an old `cwf-manage`, one
  older than `v1.1.155` (DF9), and a manual install with no `.cwf/version` (DF11). The
  installer it runs and its `CWF_SOURCE` meet FR5's source conditions, and `install.bash`
  is taken from the same tag.
- **FR5**: The doc says a `file://` clone is a valid source for `update`, given through
  `CWF_SOURCE` and linking the existing § "Installing from a local clone" (DF4). It states
  the conditions: a git clone of the upstream repository (DF11), at a released tag it has
  fetched, with no local commits; and that the manifest check does not prove where a source
  came from. An unpacked release that is not a git repository is not a valid source: an
  air-gapped host carries a git clone instead (owner decision, 2026-11-25, robustness-3 of
  round 2).
- **FR6**: Each step names what its failure looks like and where the reader goes next,
  linking the existing passages rather than restating them: a dirty tree (DF5); a part-way
  stop, re-run from `v1.1.307` and the restore steps before it (DF5); an unwritable
  `.claude/` from `v1.1.307`, and before it a part-way stop (DF1); `update`'s sha256
  refusal (stop, do not commit or restart, and restore as its message says, DF3); a
  `fix-security` exit 3 (sha256 or missing file: stop and restore to `HEAD` with the
  existing restore steps, `INSTALL.md` 122–129, not the fresh-install teardown, DF3); a
  `fix-security` exit 1 (stop; re-run once the manifest or the named file is readable, and
  treat a missing manifest as exit 3; not the exec-bit troubleshooting entry, DF3); and an
  updater too old to run the runbook (the recovery section, DF9, DF11).
- **FR7**: Both methods' Update sections, the method table's "Upgrade path" cells, Quick
  Install's management and restart paragraphs (`INSTALL.md` 79–90), and Quick Install's
  overwrite example and `CWF_FORCE` table row (`INSTALL.md` 33–34, 42) point at the runbook
  or are limited to the recovery case. No step is stated in two places.

### User Stories
- **As an** adopter's agent upgrading an install **I want** one ordered list **so that** I
  do not write my own upgrade scripts or pick a route that drops artefacts.
- **As an** owner **I want** the steps I must run myself named up front **so that** the
  upgrade does not stall on a refusal I was not warned about.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: documentation only.

### Usability (NFR2)
- Each step is one action with its command; a command fits on one line.
- Config changes are pointed at `validate`'s own fix lines, with any keys named marked as
  examples, so the doc does not become a second, stale copy of them.

### Maintainability (NFR3)
- Covered by FR7.

### Security (NFR4)
- The runbook does not tell anyone to bypass an integrity check: a sha256 mismatch, from
  `update` or `fix-security`, stops the upgrade; only permission drift is repaired with
  `fix-security`, and any non-zero `fix-security` exit stops before the next step.
- The runbook does not present a clean `validate` as proof that files outside the manifest
  are intact (DF10); the staged update is reviewed before commit (FR1).

### Reliability (NFR5)
- Covered by FR1's order and FR6's failure exits.

## Constraints
- `INSTALL.md` only; no code or installer change (owner accepted the docs fix,
  2026-11-25). Laying the CwF trees down under a umask that cannot exceed the recorded
  ceilings is code, and goes to 313.3 (owner, 2026-11-25).

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one doc.
- [ ] **Risk**: High-risk components? No.
- [ ] **Independence**: Separable parts? No.

## Acceptance Criteria
- [ ] AC1 (FR1): the runbook's steps appear in FR1's order, with `update`'s refusal named as
  the integrity gate and `fix-security` after the upgrade commit is on the working branch
  and before `validate`; each step's stated reason matches the Domain Fact it cites; each
  command it names exists in `v1.1.155` and in the current tree.
- [ ] AC2 (FR2): each of the three owner-terminal steps FR2 lists says so and why.
- [ ] AC3 (FR3, FR4): the only remaining installer re-run is the recovery section; it names
  its three triggers and commits before its follow-up `cwf-manage update <tag>`. The doc
  says a re-install does not apply `update`'s non-script artefacts, with the current ones
  as examples. Checked by reading, not by a grep.
- [ ] AC4 (FR4, FR5): the `file://` source is stated for `update` with `CWF_SOURCE`, a link
  to § "Installing from a local clone", the three source conditions, that the manifest
  check does not prove origin, and that an unpacked non-git release is not a valid
  source; the recovery re-install is held to the same conditions with `install.bash`
  from the same tag.
- [ ] AC5 (FR6): each runbook step that can fail names its failure and a destination; the
  sha256 destinations restore to `HEAD`, never the fresh-install teardown; `fix-security`
  exit 1 stops and never routes to the exec-bit troubleshooting entry.
- [ ] AC6 (FR7): each passage FR7 lists links to the runbook and states no step of its own.
- [ ] AC7 (NFR2): each runbook step is one action; each command is on one line; config
  changes are sent to `validate`'s output, and any key named is marked as an example.
- [ ] AC8 (NFR4): the runbook says a sha256 failure stops the upgrade, names `fix-security`
  for permissions only, says any non-zero `fix-security` exit stops, and does not call a
  clean `validate` an integrity guarantee.
- [ ] AC9: `cwf-manage validate` passes (section-citation checks included).

## Review: requirements

Run key: `acb4767dec90-1795629058`

### Improvements Review

**State**: findings

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/requirements/acb4767dec90-1795629058/improvements.md`

### Misalignment Review

**State**: findings

Summary: the upgrade runbook sends a tamper failure to install-only cleanup that deletes the committed install instead of the existing restore-to-HEAD steps, and sends a permission-clamp or unreadable-manifest failure to an unrelated exec-bit fix

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/requirements/acb4767dec90-1795629058/misalignment.md`

### Robustness Review

**State**: findings

Summary: the recovery re-install is followed by an update that a dirty tree always refuses, and the tamper exit sends an upgrader to fresh-install teardown text that deletes the prior install and leaves settings hooks unreverted

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/requirements/acb4767dec90-1795629058/robustness.md`

### Security Review

**State**: findings

Summary: the runbook reads fix-security exit 1 as a mere chmod failure and sends it to a permission fix, but exit 1 also means the hash manifest is missing or unreadable, so an upgrade with no integrity check at all would continue to commit and restart

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/requirements/acb4767dec90-1795629058/security.md`

### Best-Practice Review

**State**: findings

Summary: the statement that a re-install drops update's non-script artefacts, and the local-source provenance caveat and non-git exclusion, have no acceptance check; the old installer's no-modes premise still rests on a backlog entry, not code history

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/requirements/acb4767dec90-1795629058/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1–AC9 all met; see g- for the case per AC. AC5's "restore to HEAD" follows c-'s recorded departure.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

improvements report omits its findings: count; its one finding is applied and design reviews the round-3 fixes

```text
round acb4767dec90-1795629058 digest-of-round 08b7b6492b87
superseded re-review
digest 1f13a53c70d8
```
