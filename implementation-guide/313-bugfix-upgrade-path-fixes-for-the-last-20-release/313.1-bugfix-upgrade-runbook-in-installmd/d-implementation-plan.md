# upgrade runbook in INSTALL.md - Implementation Plan
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Review Anchor**: bfa6aff3ec03b53180a3fe9a25d40578faeca508
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Write the upgrade runbook into `INSTALL.md` as c- designs it, and point every other
upgrade passage at it.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Simple (one more top-level section, about 55 moved lines) to
  buy Useful and Correct (one ordered upgrade path whose every failure has a stated
  destination); Efficient is unaffected, as this is prose.
- **Expected size**: 260
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `INSTALL.md` — the new `## Upgrading an existing install` section and every edit c-
  Key Decisions lists.

### Supporting Changes
- None. `INSTALL.md` is not in `.cwf/security/script-hashes.json`, so no hash or mode
  record changes (b- AC9 is `validate` passing, not a manifest change).

## Implementation Steps
Line numbers below are those of `INSTALL.md` at the review anchor. Make each edit by
heading or quoted text, not by line, since earlier steps shift later lines.

### Step 1: Move, unchanged
- [ ] Move the "Reviewing an update" paragraphs (92–107) under the new section, turning the
  bold lead-in into `### Reviewing an update`; text otherwise byte-identical.
- [ ] Move `### Recovering an install stuck on an old \`cwf-manage\`` (109–146) under the
  new section, heading text unchanged (`cwf-manage` 70, 585 name it).
- [ ] Commit nothing yet; the move and the edits land in one f- changeset, so the review
  sees them together. Check the move alone with `git diff --color-moved=plain`.

### Step 2: Write the new section
- [ ] `## Upgrading an existing install`, between `## Quick Install (Script)` and
  `## Manual Install`, with steps 1–7 and the two standing notes, as c- Component
  Overview lists them, each with its "If it fails" line.
- [ ] `### Undoing an uncommitted upgrade` and `### Undoing a committed upgrade`, as c-
  gives them; every failure line links one of the two.
- [ ] Runbook step 5's `fix-security` exit-1 line is written safe by default, on the
  `UNFIXABLE — <path>` block format both versions print: if every `UNFIXABLE` block's
  `Note:` reads `chmod failed`, stop, fix what the `Note:` reason names (usually the
  file's owner, or a read-only filesystem; adding write bits does not help), then re-run;
  any other
  `UNFIXABLE` block, or a missing or unreadable manifest (a sha256 or missing-file block
  is what a `fix-security` older than the current one reports with exit 1), goes to the
  committed undo. Lines outside an `UNFIXABLE` block (the `chmod … (was …)` repairs and
  the summary) are not failures. This also covers the
  standing note's runs on an install not yet upgraded, where the old `fix-security` runs.
- [ ] Order under the section: the steps, the two undo blocks, `### Reviewing an update`,
  the recovery section.

### Step 3: Edit the passages that now point at it
- [ ] Recovery section: the three triggers; "commit or stash your own changes first";
  own-terminal link to 72–75; the tag-pinned `install.bash` (raw URL with `<tag>` for
  GitHub, else § "Installing from a local clone" with `<tag>` for `HEAD`); source
  conditions by link; its failure line; review and commit, then `cwf-manage update <tag>`,
  then rejoin the runbook at step 3. Its restore block becomes a link to the uncommitted
  undo; its opening paragraph sends the two cases that cannot re-run there too, and keeps
  the sentence telling the reader to re-run the same `cwf-manage update <tag>` after it.
- [ ] § "Installing from a local clone": the `update` paragraph with FR5's conditions; lines
  50–51 rewritten without the `\` continuation, using `SRC=` on its own line. The
  installer is written to a file made by `F=$(mktemp)` on its own line and run as
  `bash "$F"`, never a fixed `/tmp/cwf-install.bash` (another local user can pre-create
  or swap a predictable `/tmp` name; `.cwf/docs/conventions/tmp-paths.md` § "Threat
  model"). Same change at 61 and in the download-then-inspect block at 67–69.
- [ ] Method 1 § Install 193–209: clone into a directory made by `D=$(mktemp -d)` on its
  own line, then `cd "$D"` and `git fetch --no-tags "$D" HEAD`, never the fixed
  `/tmp/cwf-source` (same threat; `git clone` accepts a pre-created empty directory). Not
  on the upgrade route, but the same file and the same hole, so it is fixed here rather
  than left for the Step 4 check to fail on.
- [ ] Quick Install 33–34 and 42: remove the runnable unpinned `CWF_FORCE=1` example (33–34)
  and replace it with a sentence: overwriting an existing install is a recovery step, with
  a link to the recovery section's tag-pinned form; the `CWF_FORCE` table row (42) says
  "recovery only" and links the same section.
- [ ] Quick Install 79–90: keep the command list; mark `rollback` as not a recovery route
  after a failed integrity check; replace the restart line with a runbook link.
- [ ] Method table 155–156 "Upgrade path" cells: link the runbook.
- [ ] Method 1 § Update 247–253: one line linking the runbook; the `####` subsections stay.
- [ ] Method 2 § Update 350–356: drop the re-copy procedure; link the runbook; say a copy
  install updates with `update`, or through recovery with no `.cwf/version`.

### Step 4: Validation
- [ ] Every command in the runbook fits on one line, with no `\` continuation (b- AC7).
- [ ] Each command the runbook names exists in `v1.1.155` and in the current tree (b-
  AC1): `git show v1.1.155:.cwf/scripts/cwf-manage` for `update`, `status`,
  `fix-security`, `validate`; and that `fix-security` there prints the same
  `UNFIXABLE` / `Note: chmod failed: <reason>` block format and gives exit 1 the meaning step 5
  relies on (`_print_unfixable`, `cmd_fix_security`).
- [ ] No command in `INSTALL.md` writes, clones into or runs from a fixed `/tmp/` name
  (`grep -n '/tmp/' INSTALL.md` shows none).
- [ ] Every `](#…)` target in `INSTALL.md` and `README.md` 222 resolves against
  `cwf-markdown-reader sections INSTALL.md` after the edit, and the headings named by
  `cwf-manage` 70, 585 and 1218, `template-copier-v2.1` 344 and `migrate-v2.1-to-v2.2` 690
  are still present word for word.
- [ ] No `CWF_FORCE=1` command in `INSTALL.md` lacks a pinned `<tag>`.
- [ ] `prove -rQ t/` passes (`t/cwf-apply-artefacts-hooks.t` TC-N9 reads `INSTALL.md`).
- [ ] `cwf-manage validate` passes.

## Code Changes
### Before
```markdown
### Update

Re-run the quick-install script, or use `cwf-manage update`. Both clear the staging
prefixes and re-lay the new trees with no merge commit, ...
```

### After
```markdown
### Update

Upgrade with `cwf-manage update`: see [Upgrading an existing install](#upgrading-an-existing-install).
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `0afcf7281bc3-1795643143`

### Improvements Review

**State**: no findings

Summary: the INSTALL.md runbook plan changes one file, moves text rather than restating it, and this round's additions (the UNFIXABLE-block wording for exit 1, mktemp for the installer path and its grep check) each fix another lens's finding without adding parts

### Misalignment Review

**State**: findings

Summary: the plan's new check forbids running any INSTALL.md script from a fixed /tmp name, yet only the local-clone block gets mktemp while the manual install still clones to /tmp/cwf-source and runs a helper from it

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/implementation/0afcf7281bc3-1795643143/misalignment.md`

### Robustness Review

**State**: findings

Summary: the fix-security exit-1 re-run branch says re-run once the file is writable, but chmod fails on ownership or a read-only filesystem, not writability, so following it can loop back to a needless full revert

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/implementation/0afcf7281bc3-1795643143/robustness.md`

### Security Review

**State**: findings

Summary: the plan's new rule that no INSTALL.md command runs a script from a fixed /tmp name fails on the manual-install clone into /tmp/cwf-source, which the plan leaves alone, where another local user can swap the checked-out tree before it is fetched and installed

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/plan-reviews/implementation/0afcf7281bc3-1795643143/security.md`

### Best-Practice Review

**State**: no findings

Summary: the INSTALL.md runbook implementation plan pins every force-overwrite command to a tag, runs the installer from a mktemp file rather than a fixed /tmp name, and gives each validation check a concrete pass condition; nothing conflicts with the applicable sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Executed; 329 production edit-lines against 260 expected (within). Deviations in f-.

## Lessons Learned
See j-retrospective.md § Key Learnings.
