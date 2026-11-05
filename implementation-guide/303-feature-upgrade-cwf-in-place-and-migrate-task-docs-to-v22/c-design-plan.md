# Upgrade CwF in place and migrate task docs to v2.2 - Design
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 7d85c02515cd3c9eb195d9ef40799162046deb1f
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Decide how this repository's phase files are migrated to v2.2 (303.3 mechanical,
303.4 by hand), and the one code change FR8 may need. Units as in b-: a "task directory"
is counted on its own, subtasks included; a "top-level task tree" is the migration's unit.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Starting Point (measured 2026-10-22)
- Format census of every task directory (`CWF::TaskPath::enumerate_tasks` +
  `detect_format`): top-level 275 v2.1, 24 v2.0, 1 v2.2 (303); subtasks 16 v2.1, 3 v2.0
  (1.1–1.3, under the v2.1 top-level task tree 1), 6 v2.2 (303.x). No v1.0.
- `migrate-v2.1-to-v2.2` plans a top-level task tree from its top level: once the top
  reads v2.2 it is `already v2.2` and its subtasks are never planned again (`plan_tree`).
- `closure_refusal` clears `ROUND_EVIDENCE_FREE` only with the off-record marker; a
  `ROUND_NONE` phase (no round launched) passes the round gates.
- The agent allow list is generated from the hash manifest
  (`cwf-claude-settings-merge`); `cwf-record-code-review-disposition` is granted its
  `--halt` route only (`%ROUTE_SCOPED_GRANT`).

## Key Decisions
### D1 — Withdrawn (owner decision, 2026-10-25)
D1 exercised the upgrade on a scratch CwF install (b- FR1–FR3). Both are withdrawn: no
CwF install is upgraded; this task upgrades this repository's phase files only. The
number is kept so later references stay stable.

### D2 — One mechanical pass over all top-level task trees (303.3; FR4, FR5)
- **One pass, not batches.** `--write` already decides per top-level task tree (open
  items, uncommitted changes), so batches add commits without changing what any commit
  may contain, and the mechanical commit is checked by validate's provenance rule, not
  by reading it.
- **Held back from the pass** (FR4): every v2.1 top-level task tree holding a subtask
  older than v2.1 (today 1). Writing its top would make it `already v2.2`, after which
  its subtasks could never go through the shipped sequence (FR6). `plan_tree` does not
  refuse such a tree: it writes the top and lists the older subtasks under `## Untouched`
  in the tree's report-mode record. So the held-back set is not typed by hand: it is
  every top-level task tree whose report-mode record has an `## Untouched` section, and
  exactly that set is passed to `--exclude` on every `--write` until its subtasks reach
  v2.1 (303.4).
- **Judgement in this pass**: only `header-less` items, each given the same fixed
  reason (the header is a format line the migration writes). Every other open item is
  left; its top-level task tree is not written.
- **Sequence**: report → reasons → report again → judgement commit (the records) →
  validate → `--write` (owner prompt) → gate → mechanical commit → validate. The second
  report puts the hand-entered reasons into the script's own form: `--write` rewrites
  the `report` record of every top-level task tree it leaves unwritten (script line
  171), and only a record already in that form comes out byte-identical.
- **The gate before a mechanical commit** reads the working tree's records, not one
  run's printed output, so a re-run cannot clear it: `--write` exited 0, no
  `.migrations/v2.2/*.md` reads `writing`, and no record reading `written` has an
  `## Untouched` section. A failure has one remedy per cause:
  - non-zero exit or a `writing` record: re-run `--write` (it resumes a stopped
    top-level task tree), or stop under FR10;
  - a `written` record with `## Untouched` (a missed `--exclude`): restore that top-level
    task tree's tracked files and its record to HEAD, delete the untracked files the run
    created under it (its `migrated` and `blank` records), confirm `git status` shows
    nothing under it, add it to `--exclude`, and re-run. A re-run alone would see it
    `already v2.2` and pass, stranding its subtasks;
  - a changed record of a top-level task tree left unwritten: re-run report mode,
    commit the record as a judgement change, and re-run `--write`.

  The gate also refuses, outside the top-level task trees whose records read `written`
  and their `.migrations/v2.2/<tree>.md` records, any changed tracked path anywhere and
  any untracked path under `implementation-guide/`; ignored files are left out, as the
  migration's `changed_paths` leaves them. Untracked paths elsewhere are not its
  concern: the sandbox's root dotfiles are untracked and not ignored. This task's own
  directory (exec file, `open-task-dirs.md`, review captures) is committed before the
  gate runs, so its bookkeeping does not trip it. A half-written top-level task tree is
  never committed. Staging follows the gate
  immediately, with no edit between them: `--write` names no paths on success, so each
  top-level task tree whose record reads `written` is staged whole, with its record.
  `--write` refuses one that differs from HEAD before it starts, so at that point every
  change in it is its own; nothing re-checks its bytes afterwards, and validate's
  provenance rule checks the review records, not phase-file bodies. That remaining
  window is the BACKLOG entry "migrate-v2.1-to-v2.2 does not check an uncommitted
  migrated tree's bytes", and the no-edit rule is what covers it here.
- **The FR5 list** (`open-task-dirs.md` in this task directory), committed before any hand
  change. The records are the list where they exist (FR5), so nothing is copied out of
  them: one row per task directory whose phase files are not at v2.2 gives its format,
  its record path and open-item classes, or its items in full where it has no record
  ("no record: v2.0" / "refused: <class>" / "held back: FR4"), its class, and whether
  the owner holds it abandoned (FR8, per task). Each class's owner decision and means
  are stated once, in a section per class.

### D3 — Remaining phase files, one class at a time (303.4; FR6–FR9, FR12)
How each class is fixed is decided with the owner after 303.3 (FR6). The design fixes the
frame and recommends a means for the class already known.
- **Per class**: owner decision recorded in the FR5 list → hand edits → report →
  judgement commit → validate → `--write` → D2's gate → mechanical commit → validate. Hand edits land
  before the mechanical commit (provenance constraint). A top-level task tree goes
  through `--write` only once every task directory in it reads v2.1; until then it is
  in D2's held-back set, and D2's gate applies to every per-class `--write`.
- **v2.0 task directories (recommended)**: rename to v2.1 names and write
  `Template Version: 2.1` headers, then the shipped migration. No module pairs v2.0
  names with v2.1 names (the pairing is neither by letter nor by stem), so the pairing
  is this fixed table, by phase, in the `{ old, new }` shape of
  `@CWF::WorkflowFiles::WORKFLOW_MAPPINGS`:
  `a-plan`→`a-task-plan`, `b-requirements`→`b-requirements-plan`,
  `c-design`→`c-design-plan`, `d-implementation`→`d-implementation-plan`,
  `e-testing`→`e-testing-plan`, `f-rollout`→`h-rollout`, `g-maintenance`→`i-maintenance`,
  `h-retrospective`→`j-retrospective`. The modules check the table rather than supply
  it: before renaming anything the script refuses unless every old name is in
  `CWF::TaskLayout::version_vocabulary('2.0')`, every new name is in
  `version_vocabulary('2.1')` (the format's names, not a type's current phase set), the
  table is one-to-one, and it covers every name in the 2.0 vocabulary.
  The script refuses a task directory in which any target name already exists, so no
  rename overwrites a file; renames go through `git mv` in list form. A phase-shaped file the map does not cover refuses the task
  directory, never passes through. No file is created: only files that exist are
  renamed, so no phase that did not run is claimed (FR8). The renames are the structural
  changes the owner's class decision names (FR6, FR9). `CWF::PhaseSetHistory` already
  treats `a-plan.md` and `a-task-plan.md` as one carrier. A renamed task directory must
  validate as v2.1 before it is migrated. A one-off scratch script, not shipped: this is
  this repository's history, not a feature. Top-level task tree 1's subtasks go first,
  then top-level task tree 1 through the shipped sequence.
- **v2.1 top-level task trees with open items**: means per item class, named once
  303.3's counts are known. An abandoned task follows FR8: a hand edit writes `Cancelled`
  and the note, then judgement commit → validate → `--write`. No waiver step (D4).
- **Records (FR7)**: a renamed v2.0 task directory gains a migration record from report
  mode, so its `reason:` lines carry the why. `hand-changes.md` in this task directory
  holds the why for any task directory that ends with no record.

### D4 — No abandoned-phase waiver (FR8; owner decision, 2026-10-25)
FR8's waiver applies only to a phase whose launched review round recorded no result.
Measured 2026-10-25: every phase file outside this task with a `**Reviewers launched**`
line (296) reads `Finished`, so every started, unfinished phase is `ROUND_NONE` and
closes as it is; new tasks are v2.2, so the count cannot grow. Nothing is built. The
report does not say whether an open phase launched a round, so 303.3 checks it: for
each `phase-open` item in its records, any `**Reviewers launched**` line in that phase
file stops the task under FR10 and returns it to design. The waiver design is in this file's history.

### D5 — AC2's check is a scratch census, not a shipped gate
`format-census.pl` (scratch) walks `enumerate_tasks` and calls `detect_format` per task
directory, so it adds no detection logic. AC2 holds when it reports only v2.2. Not
shipped: it measures this task's outcome. The gap it covers is real for installs,
though: validate counts top-level v2.1 task trees only, so a v2.0 subtask under a
migrated top-level task tree goes unreported. That goes to `BACKLOG.md` (FR10).

### Technology Stack
- Perl, core modules only, for the scratch scripts; POSIX `sh` for owner lines.
- No new dependency.

## System Design
### Component Overview
- **`migrate-v2.1-to-v2.2`** (shipped, unchanged): report, write, records.
- **`open-task-dirs.md`** (D2): the FR5 list and the owner's decisions.
- **v2.0 rename script** (scratch, D3): renames and headers, if the owner picks it.
- **`format-census.pl`** (scratch, D5): AC2's check.

### Data Flow
1. Report mode here → records → header-less reasons → report again → judgement commit → validate →
   `--write` → gate → mechanical commit → validate → `open-task-dirs.md` (303.3).
2. Owner decision per class → hand edits → judgement commit →
   validate → `--write` → gate → mechanical commit → validate; repeat per class →
   census (303.4).

## Interface Design
### Commands
- `migrate-v2.1-to-v2.2 [--write] [--exclude=<tree>,…]` (D2, D3).

### Data Models
- **`open-task-dirs.md` row**: task directory · format · record path and open-item
  classes (or items, where no record) · class · abandoned (yes/no, owner).
- **`open-task-dirs.md` class section**: class · owner decision · means.

## Constraints
- The owner merges; nothing is merged, tagged or released.
- This repository's `.claude/` is read-only to the sandboxed shell. Owner lines per NFR2.
- Validate accepts a migrated record only from the commit that wrote it: hand edits
  precede the mechanical commit.
- No hash recomputed except for this task's own edits, in the same commit.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: D2, D3
- [x] **Risk**: Are there high-risk components that need isolation? Yes: D3 (hand
      edits to history)
- [ ] **Independence**: Can parts be worked on separately? No: ordered

Already decomposed: 303.3 (D2), 303.4 (D3); D5 at g-.

## Validation
- [ ] Design review completed
- [ ] Every FR and NFR traced to a decision: FR4–FR5 D2; FR6–FR7, FR9, FR12 D3; FR8
      D3–D4; FR10 D2, D4, D5; NFR2 Constraints; NFR3 none (no CwF code changes, D4);
      NFR4 Constraints; NFR5 D2–D3; AC2 D5

## Review: design

Run key: `7d85c02515cd-1792927934`

### Best-Practice Review

**State**: no findings

Summary: the migration design keeps every write behind its own owner prompt with no allow rule, and the throwaway rename script refuses unmapped files, existing targets and a mismatched name table, matching the Claude Code security guidance and the Perl negative-test guidance

### Improvements Review

**State**: findings

Summary: the hand-migration list copies every open item out of the migration records and repeats each per-class owner decision on every row; point rows at the records and state each class decision once

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/plan-reviews/design/7d85c02515cd-1792927934/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the design reuses the shipped v2.1-to-v2.2 migration, the format vocabulary and the task-enumeration and format-detection helpers; the only new code is two throwaway scripts that no existing tool covers

### Robustness Review

**State**: findings

Summary: a --write run rewrites the migration records of trees it leaves unwritten, so a hand-entered reason committed in non-normalised form trips the pre-commit gate with no listed remedy; and the stop condition for a started phase with a launched review round names a fact the migration report never shows

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/plan-reviews/design/7d85c02515cd-1792927934/robustness.md`

### Security Review

**State**: no findings

Summary: dropping the abandoned-phase waiver removes the only new code and permission grant; limiting untracked-path checks to the task-docs root cannot let a stray file into the commit because each migrated task folder is staged by name; the v2.0 rename safeguards are unchanged

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Followed, except D4: the migration script, glossary and `INSTALL.md` changed, by owner
decision (`hand-changes.md`).

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived: three narrow fixes applied as the reviewers worded them; security, misalignment and best-practice clean.

```text
round 7d85c02515cd-1792927934 digest-of-round 8744791e722f
superseded re-review
superseded re-review
superseded re-review
superseded waived round 590b88f5c62e-1792844077 digest-of-round c955bc0a50ab
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
digest 6ea35b69a077
```
