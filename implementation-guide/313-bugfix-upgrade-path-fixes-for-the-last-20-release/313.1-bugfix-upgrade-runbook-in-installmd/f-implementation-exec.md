# upgrade runbook in INSTALL.md - Implementation Execution
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Review Anchor**: a8e4b82c01806b0b0479cc04ea257ac4880f8bcc
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–4 of d-, all against `INSTALL.md`, the only file changed.

## Step Results

### Step 1: Move, unchanged
- **Planned**: move "Reviewing an update" under the new section as `### Reviewing an
  update`; move the recovery section with its heading unchanged.
- **Actual**: both moved. "Reviewing an update" text is unchanged apart from the bold
  lead-in becoming the heading. The recovery heading text is unchanged.
- **Deviations**: none.

### Step 2: Write the new section
- **Planned**: `## Upgrading an existing install` between Quick Install and Manual
  Install: seven steps with "If it fails" lines, two standing notes, both undo blocks.
- **Actual**: written in that order: steps, `### Undoing an uncommitted upgrade`,
  `### Undoing a committed upgrade`, `### Reviewing an update`, the recovery section. Step
  5's exit-1 line reads `UNFIXABLE` blocks and their `Note: chmod failed`.
- **Deviations**: step 2 links the sandboxing doc for the own-terminal reason, not the
  Quick Install paragraph: that paragraph has no heading to link, and the sandboxing doc
  is the reason's own home.

### Step 3: Edit the passages that now point at it
- **Planned**: recovery additions; local-clone `update` paragraph and source conditions;
  `mktemp` for every installer and clone; Quick Install overwrite example removed; the
  management block and restart line; method table; both § Update.
- **Actual**: all done. The recovery restore block is a link to the uncommitted undo, and
  the re-run sentence is kept. The GitHub recovery fetch is
  `raw.githubusercontent.com/…/<tag>/scripts/install.bash` into a `mktemp` file. Method 1
  § Install clones into `D=$(mktemp -d)`. Method 1 § Update is one line; its `####`
  subsections stay. Method 2 § Update links the runbook and recovery.
- **Deviations**: the restart line (old 89–90) is folded into the `rollback` note's
  link sentence rather than a separate line, since the runbook owns the restart.

### Step 4: Validation (pre-review)
- Anchors: every `](#…)` in `INSTALL.md`, and `README.md`'s `INSTALL.md#` links,
  resolve (scratch `anchors.pl`).
- Headings named by `cwf-manage` 585, 1218, `template-copier-v2.1` 344 and
  `migrate-v2.1-to-v2.2` 690 ("Recovering an install stuck on an old `cwf-manage`",
  "Update", "Format v2.2: migrating phase files") are present unchanged.
- `grep -n '/tmp/' INSTALL.md`: none. Both `CWF_FORCE=1` uses carry `CWF_REF=<tag>`.
- The full check list runs in g-.

### Round 1 fixes
- **Owner decisions** (asked after round 1):
  - keep `mktemp` and amend `tmp-paths.md` § "Out of scope" to match, refreshing its
    hash in `.cwf/security/script-hashes.json` (pre-refresh check: `HEAD`'s copy matched
    the recorded hash, so this edit is the only change);
  - fix the restore in `INSTALL.md` now, and `cwf-manage`'s `$refuse_tampered` message in
    313.3 (`BACKLOG.md` "cwf-manage refusal message restore leaves added files staged").
- **Uncommitted undo**: `reset -q HEAD`, then `checkout` of what `HEAD` tracks
  (`git ls-tree`), then `clean -fd`, over the four directories plus `.githooks`, hooks
  off. Checked in a scratch repo: added staged files are removed, a directory `HEAD`
  lacks does not abort the restore, and `git status --short` ends empty.
- **Committed undo**: hooks off for every git command; the revert target is the last
  commit to change `.cwf/version`, with a stop when a flagged path's last commit differs;
  any non-zero re-run exit stops.
- **Step 2**: the sha256 refusal is described as catching an inconsistent release, not a
  hostile one; the source conditions are named as the origin check.
- **Recovery**: `less "$F"` before running, and `[ -s "$F" ] &&` before `bash`; the same
  guard in the local-clone block.
- **Other**: copy installs `git add` their own changes at step 3; the
  `upstream-unavailable` line says review in full; "parts of `.claude/`"; the
  own-terminal reason lives in step 2 only; the duplicate `Recovery:`-hint sentence in
  step 5 is gone.

### Round 2 fixes
- **Uncommitted undo**: paths written literally and the tracked subset passed with
  `git ls-tree -z | xargs -0`, so no step relies on word splitting (zsh does not split
  unquoted parameters). Re-tested under `sh`: added files removed, a `HEAD` lacking
  `.cwf-agents` and `.githooks` restored cleanly, status empty. zsh is not installed
  here, so it was not run under zsh; the commands hold no unquoted expansion.
- `.git/config` is checked before any hooks path is restored; the hooks restore applies
  only when `core.hooksPath` reads `.githooks`, and links § "4. Git hooks" › Removing
  it, steps 1, 2 and 4 (which bring back `.cwf-moved` hooks); `.gitattributes` joins
  the revert list; uncommitted `.githooks` parts are saved first.
- **Step 3**: stage the rest of the update (`.githooks`, `CLAUDE.md`, `.gitignore`,
  `.gitattributes`, `git add -f -- .cwf/version`), since `update` stages only the
  laid-down trees and `.cwf/version` (`cwf-manage` 768).
- **Inspect-then-run**: the `less` and the run line are separate blocks in the recovery
  and download-then-inspect sections; the `#` comment is gone.
- **Committed undo**: the hooks-off flag is on the `revert` too.
- **Origin**: the local-clone section keeps only the conditions; step 2 holds the
  origin point.

### Round 3 fixes (round limit; reviewed next in g-)
- **One list**: step 3 names "the files an upgrade changes" (the four CwF directories,
  `.githooks`, `CLAUDE.md`, `.gitignore`, `.gitattributes`, `.claude/settings.json`,
  `.cwf/version`); both undo sections refer to it. `.claude/settings.json` was missing
  from step 3, so it was not in the commit the committed undo reverts.
- **Staging**: `.githooks` on its own `git add` line; a non-matching line stages
  nothing and is re-run without the path; `50-repo-default` parts are read before
  staging (they come from private `.git/hooks/`).
- **Step 2**: commit or stash your own changes to the files `update` changes but does
  not check, before running it.
- **`.git/config` check**: whenever the update ran, including a rejected review and the
  committed undo; examples name `core.fsmonitor`, filter drivers and
  `cwf.previousHooksPath`.
- **Committed undo**: after a revert that removes a first-install `.githooks`, follow
  Removing it steps 1, 2 and 4. **Uncommitted undo**: copy saved hook parts back.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `7b8148c09f8b-1795646665`

### Security Review

**State**: findings

Summary: INSTALL.md step 3 now stages .githooks wholesale, committing private .git/hooks copies unreviewed; the .git/config check before restore skips a rejected review and the committed undo, where planted config like core.fsmonitor still runs

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/changeset-reviews/implementation-exec/7b8148c09f8b-1795646665/security.md`

### Best-Practice Review

**State**: findings

Summary: INSTALL.md's new upgrade staging step adds CLAUDE.md, .gitignore, .gitattributes and .githooks whole, though update's clean-tree check does not cover them, so the reader's own uncommitted edits enter the upgrade commit and a later revert of it takes them out again

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/changeset-reviews/implementation-exec/7b8148c09f8b-1795646665/best-practice.md`

### Improvements Review

**State**: findings

Summary: INSTALL.md lists the files cwf-manage update changes in four places that disagree; the upgrade staging step leaves out .claude/settings.json, so the committed-upgrade undo's claim that a revert restores settings.json is false, and .gitattributes is missing from that undo

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/changeset-reviews/implementation-exec/7b8148c09f8b-1795646665/improvements.md`

### Robustness Review

**State**: findings

Summary: committing .githooks in the upgrade means the committed-upgrade revert deletes it and leaves core.hooksPath pointing at nothing with the user's hooks stranded as .cwf-moved; one missing path aborts the whole staging line so a copy install can commit without its CwF trees; staging CLAUDE.md, .gitignore and .githooks wholesale folds the owner's own edits into the upgrade commit; saved hook parts are never restored

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/changeset-reviews/implementation-exec/7b8148c09f8b-1795646665/robustness.md`

### Misalignment Review

**State**: findings

Summary: INSTALL.md's upgrade staging step leaves out .claude/settings.json, which update rewrites, so the upgrade is not one commit and the committed-upgrade revert, documented as undoing settings.json, leaves the release's hook registrations in place; .gitattributes is also missing from the committed-undo lists

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/changeset-reviews/implementation-exec/7b8148c09f8b-1795646665/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`INSTALL.md` holds one upgrade runbook, two undo blocks and the moved review and recovery
text; every other upgrade passage links to it; no command uses a fixed `/tmp/` name.

## Lessons Learned
See j-retrospective.md § Key Learnings.
