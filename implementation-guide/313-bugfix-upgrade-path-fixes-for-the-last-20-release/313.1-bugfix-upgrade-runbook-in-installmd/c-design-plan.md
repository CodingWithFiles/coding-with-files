# upgrade runbook in INSTALL.md - Design
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Review Anchor**: fb4d2727b316eae41ced6b6199f9f6fb0471ef28
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Lay out the upgrade runbook in `INSTALL.md` and the edits to the passages that now point
at it, meeting b- FR1–FR7, NFR2 and NFR4 (b- Domain Facts DF1–DF11 are the evidence each
step cites).

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `INSTALL.md` § Quick Install, overwrite example and `CWF_FORCE` row (33–34, 42):
  changes — relabelled as recovery only, linking the recovery section (FR7). Simple:
  one clause each.
- `INSTALL.md` § Quick Install, management block and restart line (79–90): changes — the
  command list stays as a reference (it names commands, not an order), with `rollback`
  marked as not a recovery route after a failed integrity check; the restart line
  is replaced by a link to the runbook, which owns the restart step (FR7).
- `INSTALL.md` own-terminal paragraph (72–75): stays as the one home of the sandbox
  reason; runbook step 2 and the recovery re-install link it rather than restate it (FR2,
  FR7).
- `INSTALL.md` "Reviewing an update" paragraphs (92–107): move, unchanged in text, under
  the new section as `### Reviewing an update` (the bold lead-in becomes the heading, so
  it gains an anchor it lacks today) (FR1). Restating it would make two copies.
- `INSTALL.md` § "Recovering an install stuck on an old `cwf-manage`" (109–146): moves
  under the new section with its heading text unchanged (`cwf-manage` 70 and 585 name
  it), and gains the three triggers, a tag-pinned `install.bash`, the source conditions by
  link, an "If it fails" line, and the review-and-commit before the follow-up `update`
  (FR4). Its restore block (122–129) is replaced by a link to the new
  `### Undoing an uncommitted upgrade` block; its "re-run the update" line stays as a
  separate sentence for the part-way-stop case (FR6).
- `INSTALL.md` § "Installing from a local clone" (44–62): changes — gains one paragraph
  saying `cwf-manage update <tag>` takes the same `CWF_SOURCE`, with FR5's conditions,
  next to the `CWF_REF` defaults-to-`HEAD` note it overrides for an update (FR5). Its
  `\`-continued `git archive` command (50–51) is rewritten in the split form below, since
  the recovery section reuses it. One home for the source conditions and the fetch
  command, no new subsection.
- `INSTALL.md` method table "Upgrade path" cells (155–156): change to a link (FR7).
- `INSTALL.md` Method 1 § Update (247–253): changes — its paragraph becomes one line
  linking the runbook. Its `#### Format v2.2` and `#### Format v2.0` subsections stay where
  they are, so the anchor `README.md` 222 links and the heading text code messages name
  (`cwf-manage` 1218, `template-copier-v2.1` 344, `migrate-v2.1-to-v2.2` 690) keep
  working; the runbook links the v2.2 one as the single home of the migration steps
  (FR1).
- `INSTALL.md` Method 2 § Update (350–356): changes — the re-copy procedure goes; the
  section links the runbook and says a copy install updates with `update` too, or through
  recovery if it has no `.cwf/version` (FR3, FR4, DF11). Removing the route is within the
  owner's accepted "update is the only route" and the owner's git-source decision.
- Fresh-install teardown text (233–240, 340–343): stays, and is not linked from the
  runbook (b- AC5).
- **Departure from b- FR6 and AC5, recorded here.** FR6 says a `fix-security` exit 3
  restores "to `HEAD`". Once the upgrade is committed, `HEAD` may be the faulty upgrade, so
  the design splits the case (`### Undoing a committed upgrade` below): restore the named
  files to `HEAD` when they differ from it, else revert the commit that last changed them.
  g- checks AC5 against this design, not FR6's wording. Correct over Simple.

### Architecture Choice
- **Decision**: one new top-level section, `## Upgrading an existing install`, placed
  between `## Quick Install (Script)` and `## Manual Install`, since it covers installs
  made either way. It holds a numbered list, one step per item, each with its command and
  an "If it fails" line; two restore blocks, `### Undoing an uncommitted upgrade` and
  `### Undoing a committed upgrade`, which every failure line links rather than restating;
  then the moved `### Reviewing an update` and recovery subsections. Quick Install then covers installing only. Every other passage links to it
  by its anchor.
- **Rationale**: a- Open Decision ("one new section, or inside Method 1 § Update?"). Inside
  Method 1 would make copy-install readers go to another method's section; the same
  argument moves the review and recovery text out of Quick Install.
- **Trade-offs**: Simple over Efficient, about 3×: one more top-level heading and about 55
  moved lines (review confirms them unchanged), in return for one place holding the whole
  upgrade. Correct is unaffected.

### Technology Stack
- Markdown only. Links are markdown links to in-file anchors, the form the
  cross-doc-references convention favours. `validate`'s section-citation check does not
  cover them (`CWF::Validate::SectionRefs` scans CwF-owned docs only and skips the
  `[text](#anchor)` form), so the check is a comparison: every `](#…)` target in
  `INSTALL.md`, and `README.md` 222, against `cwf-markdown-reader sections INSTALL.md`.

## System Design
### Component Overview
- **Runbook** (`## Upgrading an existing install`): the steps, in b- FR1's order:
  1. Read the CHANGELOG for the target release, and run `.cwf/scripts/cwf-manage status`
     to see the installed version; the version-gated lines below read it. No
     `.cwf/version` → the recovery section (DF11).
  2. `.cwf/scripts/cwf-manage update <tag>`, **in your own terminal** (link to 72–75 for
     why, DF1). It is the only update route: a re-install does not apply `update`'s
     non-script artefacts (for example the `post-checkout` hook, the `CLAUDE.md` preamble,
     the `.gitignore` lines) (FR3, DF2). Its sha256 refusal is the upgrade's integrity
     gate (DF3). A `file://` source: [Installing from a local clone](#installing-from-a-local-clone).
  3. Review what it staged ([Reviewing an update](#reviewing-an-update)), then commit.
  4. Restart Claude Code (DF6).
  5. Once the upgrade commit is on your working branch, `cwf-manage fix-security`: a
     checkout or fast-forward rewrites modes (DF3).
  6. `cwf-manage validate`, and act on each config, phase-set and backlog line it reports;
     names a few current keys as examples only (DF7, NFR2).
  7. Migrate v2.1 phase files in a task of their own after the upgrade's task closes,
     linking [Format v2.2](#format-v22-migrating-phase-files) (DF8); its `--write` with
     a closure waiver runs **in your own terminal**.
  Then two standing notes: run `fix-security` after any later checkout that leaves
  permission violations, and before `validate` on an install not yet upgraded, with step
  5's failure line applying to those runs too; a clean `validate` does not show that
  files outside the manifest are intact (DF10).
- **`### Undoing an uncommitted upgrade`** (before the commit: `update` refused or stopped,
  the review rejected it, or a recovery re-install failed): after a sha256 refusal, a
  rejected review or a failed re-install, first **quit Claude Code** (its hooks run
  scripts from the laid-down tree) and start it again only once the restore is done. Then
  `git checkout HEAD --` and
  `git clean -fd --` on the four trees; revert the update's own changes to `CLAUDE.md`,
  `.gitignore` and `.claude/settings.json`, keeping any edits of yours; restore any
  deleted `cwf-*` link. It does not re-run `update`. This is the one list `update`'s own
  refusal message prints (`cwf-manage` 712–725).
- **`### Undoing a committed upgrade`** (after the commit: `fix-security` exit 3, a
  missing or unreadable manifest, or a sha256 line from `validate`): **quit Claude Code**
  (its hooks run the flagged files). For each path `fix-security` names: if it differs
  from `HEAD` (`git diff HEAD -- <path>`), `git checkout HEAD -- <path>`; files
  `fix-security` never names (`CLAUDE.md`, `.gitignore`, `.claude/settings.json`) are left
  alone on this branch, so edits made since the commit are kept. Otherwise find the commit
  that last changed the named paths (`git log -1 -- <path>`, usually the upgrade commit)
  and `git revert` it once, however many named paths it covers. A revert undoes the whole
  upgrade, including its changes to `CLAUDE.md`, `.gitignore`, `.claude/settings.json` and
  `.cwf/version`, so the install is back on its previous release; restore any `cwf-*`
  link it changed (the links are untracked, so a revert does not bring them back). If the
  revert conflicts, the paths lead to more than one commit, the commit is a merge, or no
  commit is found → stop, keep Claude Code closed, and check the source. Then re-run
  `fix-security`, and restart Claude Code only on exit 0; on exit 3 again, stop and check
  the source, do not loop. Do not use `cwf-manage update` or `cwf-manage rollback` here:
  both run the installed `cwf-manage`, which may be one of the flagged files. The
  `Recovery:` hint `fix-security` prints ("re-run `cwf-manage update`") does not apply
  during an upgrade; this block does.
- **"If it fails" lines** (FR6), one per step that can fail, each linking a block above:
  - step 2: dirty tree → commit or stash your own changes first (DF5); "Invalid ref" or a
    failed clone → fetch the tag into the source or correct `CWF_SOURCE`, then re-run;
    nothing has changed yet (DF4); stopped part-way → the recovery section's opening
    paragraph (`INSTALL.md` 111–120, the one home of the re-run rule, which `cwf-manage`'s
    part-way banner already links), whose two cases that cannot re-run now go to the
    uncommitted undo and then the re-run (DF5); unwritable `.claude/` → run it in your own
    terminal, and on an updater older than `v1.1.307` treat it as a part-way stop (DF1);
    sha256 refusal → quit Claude Code, do not commit, undo the uncommitted upgrade (DF3);
    an updater older than `v1.1.155` → the recovery section (DF9).
  - step 3: the review finds a change you did not expect → do not commit; undo the
    uncommitted upgrade. A `note upstream-unavailable` → the review's own remedy (the
    linked text).
  - step 5: exit 3 → undo the committed upgrade, not the `Recovery:` hint it prints. Exit 1 → if a reported line says the
    manifest is missing or unreadable, nothing was checked: undo the committed upgrade as
    for exit 3; if every reported line is a `chmod` failure, stop and re-run once the named
    file is writable (DF3). Never the exec-bit troubleshooting entry.
  - step 6: a sha256 or missing-file line → undo the committed upgrade; only permission
    lines are repaired, and only with `fix-security`; never re-record hashes (NFR4).
- **Local-clone conditions** (in § "Installing from a local clone"): `update` takes the
  same `CWF_SOURCE=file:///path/to/clone`; the clone must be a git clone of the upstream
  repository, at a released tag it has fetched, with no local commits; an unpacked release
  is not a valid source; the manifest check proves a release is consistent with itself,
  not where it came from (FR5, DF4, DF11).
- **Recovery section additions** (FR4): triggers (stuck on an old `cwf-manage`; older than
  `v1.1.155`; no `.cwf/version`); run **in your own terminal** (link to 72–75); commit or
  stash your own changes first, since the re-install has no clean-tree check and its undo
  cleans the four trees (`install.bash` 266–267); fetch
  `install.bash` pinned to the tag — the raw URL with `<tag>` in its path for GitHub, or,
  for other hosts and `file://` clones, as § "Installing from a local clone" shows with
  `<tag>` in place of `HEAD`; never the untagged Quick Install URL; source conditions by
  link to that section. If the installer exits non-zero → stop, do not commit, do not
  start Claude Code, undo the uncommitted upgrade, and re-install only from a source you
  have checked. On exit 0 → review and commit what
  it staged, then `cwf-manage update <tag>`, then rejoin the runbook at step 3 for what
  that `update` staged.

### Data Flow
1. A reader reaches the runbook from any of the linking passages (FR7).
2. Each step either succeeds and the reader goes to the next, or names its failure and a
   destination: the recovery section, one of the two undo blocks, or a stop.
3. The recovery section, on success, ends with its own `update` and returns the reader to
   runbook step 3 to review and commit what that `update` staged.

## Interface Design
### API Endpoints
- None: documentation. The interface is the set of anchors: the new
  `#upgrading-an-existing-install`, `#undoing-an-uncommitted-upgrade`,
  `#undoing-a-committed-upgrade` and `#reviewing-an-update`, plus the existing headings
  it links (`#installing-from-a-local-clone`, `#format-v22-migrating-phase-files`, the
  recovery section). Existing anchors and the heading text named by code messages are kept
  unchanged.

### Data Models
- None.

## Constraints
- `INSTALL.md` only (b- Constraints). No command line wraps and none uses a `\`
  continuation (NFR2): a long one is split into a variable assignment on its own line
  (for example `SRC=file:///path/to/coding-with-files`) and a command that uses it.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one doc.
- [ ] **Risk**: High-risk components? No.
- [ ] **Independence**: Separable parts? No.

## Validation
- [ ] Design review completed
- [ ] Each step and failure line traced to a b- FR and DF
- [ ] Every `](#…)` target in `INSTALL.md` and `README.md` 222 resolves against
  `cwf-markdown-reader sections INSTALL.md`; the headings named by `cwf-manage` 70, 585 and
  1218, `template-copier-v2.1` 344 and `migrate-v2.1-to-v2.2` 690 are unchanged

## Review: design

Run key: `e1a424abfabb-1795642523`

### Improvements Review

**State**: findings

Summary: the part-way-stop re-run rule is written both in the runbook's update step and in the recovery paragraph the code's banner links, and the post-commit undo claims to leave CLAUDE.md, .gitignore and settings.json alone though its revert branch reverses the whole upgrade commit, once per path

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/design/e1a424abfabb-1795642523/improvements.md`

### Misalignment Review

**State**: findings

Summary: the post-commit tamper undo never says not to use cwf-manage rollback, which runs the flagged updater; its whole-commit git revert also resets the CLAUDE.md, .gitignore and settings.json changes it claims to leave alone

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/design/e1a424abfabb-1795642523/misalignment.md`

### Robustness Review

**State**: findings

Summary: the recovery re-install has no clean-tree precondition so its undo can discard owner edits; the pre-commit undo never says quit Claude Code after a tamper signal; the committed revert also undoes the config files and version and has no conflict path; fix-security's printed hint says re-run update, contradicting the runbook

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/design/e1a424abfabb-1795642523/robustness.md`

### Security Review

**State**: findings

Summary: after update refuses a release that fails its own hash manifest, the runbook tells the reader not to restart Claude Code but not to quit the session already open, which keeps running hooks on the tampered files laid down in the tree

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/design/e1a424abfabb-1795642523/security.md`

### Best-Practice Review

**State**: findings

Summary: the undo steps for a committed upgrade say CLAUDE.md, .gitignore and settings.json are left alone, but reverting the upgrade commit also reverts that commit's changes to those three files

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/design/e1a424abfabb-1795642523/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, plus a single named list of "the files an upgrade changes" added in f- round 3.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round e563e178389a-1795640878 digest-of-round 539c892c43fe
digest dae36b1fec10
```
