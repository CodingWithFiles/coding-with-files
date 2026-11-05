# Upgrade CwF in place and migrate task docs to v2.2 - Implementation Plan
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 9ec9cf63b536a977a442fa436486d2ad4dfe31d3
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Turn `c-design-plan.md` D2–D5 into ordered steps for subtasks 303.3 (the mechanical
pass) and 303.4 (the hand fixes). Each subtask is created with `/cwf-new-subtask` when
its turn comes and its own plans cite the matching step here; 303.4 starts only once
303.3 is merged into this branch (FR10: a failure stops before the next). No CwF code
changes (c- D4); the work is this repository's phase files and records.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `implementation-guide/*/` (303.3, 303.4): top-level task trees through
  `migrate-v2.1-to-v2.2`; v2.0 task directories renamed to v2.1 names first (D3).
- `implementation-guide/.migrations/v2.2/<tree>.md` (303.3, 303.4): written by report
  mode; `reason:` lines added by hand for judgement items.
- `implementation-guide/303-…/open-task-dirs.md` (303.3): the FR5 list (c- D2).
- `implementation-guide/303-…/hand-changes.md` (303.4, only if a task directory ends
  with no migration record): FR7's record outside it.

### Scratch only (not committed, not shipped)
Under `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303/`, Perl with core
modules only, each calling the CwF helper that already does its job:
- `format-census.pl` (exists, D5): `enumerate_tasks` + `detect_format`; also prints the
  held-back set (Step 1.3).
- `open-phase-rounds.pl` (Step 1.4): `CWF::TaskState::status_of_lines` and
  `status_is_terminal`, as the migration's `phase-open` check uses (script lines
  310–311), then `review_round_state`.
- `mech-gate.pl` (Step 1.10): c- D2's gate and the staging that follows it, through
  `CWF::Common::status_records`, `status_record_fields` and
  `paths_differing_from_head`, as the migration's `changed_paths` does.
- `v20-rename.pl` (Step 2.3, D3): `CWF::TaskLayout::version_vocabulary` and
  `CWF::TaskState::template_version_lines`.

Every git call in them goes through `CWF::Common::pinned_git` (`--literal-pathspecs`,
`--no-replace-objects`), as the migration's do, so a path is never read as a pattern.
Each gets negative runs before first use (PBP 232): one fixture per refusal cause, each
exiting non-zero and naming its cause, recorded in the subtask's f-.

## Implementation Steps
### Step 0: Already done in d-
- [x] BACKLOG entry "Validate's unmigrated-tree count misses non-v2.1 subtasks under a
      migrated tree" (D5, FR10).
- [x] BACKLOG entry "migrate-v2.1-to-v2.2 does not check an uncommitted migrated tree's
      bytes" (Low); c- D2's no-edit staging rule covers it here.

### Step 1: 303.3 — one mechanical pass (D2, D4; FR4, FR5)
The migration composes phase files from HEAD (script lines 19–27, 216, 223) and reads
records from disk (`record_state`, line 401), so every hand change to a phase file is
committed before the run that should see it.
1. `/cwf-new-subtask 303 303.3 …`.
2. Negative runs of `open-phase-rounds.pl` and `mech-gate.pl` (fixtures in scratch
   git repositories): a non-terminal phase with a roster, one with lens `**State**:`
   lines and no roster; a non-zero `--write-exit`, a `writing` record, a `written`
   record with `## Untouched`, a changed tracked path outside the written trees, an
   untracked path under `implementation-guide/`. Each refuses and stages nothing.
3. Census with `format-census.pl`. The held-back set is every top-level task tree
   whose top reads v2.1 and that holds a task directory older than v2.1 (expected:
   `1-chore-rollup`); the census is its one source (c- D2's `## Untouched` records go
   stale while excluded, script line 123). Any unreadable path stops the task here
   (FR10), before any write: `--write` exits 3 on one even inside an excluded tree
   (script lines 118, 205–209). Report mode, no `--exclude`; every record
   with `## Untouched` must name a tree in that set, else stop (FR10). Record the
   counts and the set in 303.3's f-.
4. `open-phase-rounds.pl` (c- D4): every phase file outside this task whose status is
   not terminal (`status_is_terminal`), classified by `review_round_state`. Anything but `ROUND_NONE`,
   `ROUND_UNDECIDABLE` included, stops the task under FR10 and returns it to design.
   This covers every `phase-open` item and more.
5. Each `header-less` item gets the fixed `reason:` line; every other open item is left.
6. Report mode again, `--exclude=<held-back>`, so each record is in the script's own
   form (c- D2 "Sequence").
7. Judgement commit (records); validate.
8. Commit this task's own directory (exec file) so the gate sees no bookkeeping.
9. One Bash call, which prompts the owner with the literal command (NFR4):
   `migrate-v2.1-to-v2.2 --write --exclude=<held-back> > <scratch>/write.out 2>&1;
   <scratch>/mech-gate.pl --write-exit=$? --write-out=<scratch>/write.out
   --exclude=<held-back>`.
10. `mech-gate.pl` exits non-zero, staging nothing and naming the cause (with
    `write.out`'s lines for a non-zero exit, which is the only signal for a tree
    skipped as dirty or unreadable, script lines 138–141, 160–165), unless: the exit
    was 0, no record reads `writing`, no `written` record has `## Untouched`, and no
    changed tracked path anywhere and no untracked path under `implementation-guide/`
    lies outside the `written` trees and their records (ignored files left out). On
    success it runs `git add --` in list form on each top-level task tree whose record
    reads `written`, whole, with its record, and prints what it staged. Gate and
    staging are one process, so nothing can edit between them.
11. Remedies, one per cause (c- D2):
    - a `writing` record at this HEAD: re-run Step 1.9. `--write` undoes the stopped
      run to HEAD's bytes and migrates the tree afresh, gate included (script lines
      143–154); it does not continue it (supersedes c- D2's "resumes");
    - a `writing` record at another HEAD (lines 127–132): restore that tree's files to
      HEAD without committing them, delete its record, run report mode, re-run Step 1.9;
    - a tree that differs from HEAD (lines 160–165): commit it as a judgement change or
      restore it, then re-run Step 1.9;
    - an unreadable path (exit 3): fix it or stop under FR10; `--exclude` does not
      help;
    - any other non-zero exit: stop under FR10;
    - a `written` record with `## Untouched`: `git restore` that tree and its record,
      delete the untracked `migrated`/`blank` records the run created under it, check
      `git status` shows nothing under it, add it to `--exclude`, re-run Step 1.9;
    - a changed record of a tree left unwritten: report mode, judgement commit of the
      record, re-run Step 1.9.
12. AC4: the staged diff holds only format lines (FR9). Mechanical commit; validate;
    `prove -rQ t/`.
13. Write `open-task-dirs.md` (c- D2 "The FR5 list"): rows point at their record and
    name its open-item classes; items in full only where there is no record (v2.0,
    refused, held back); one section per class for the owner's decision and means.
    Commit before any hand change (AC3).

### Step 2: 303.4 — remaining phase files, one class at a time (D3; FR6–FR9, FR12)
1. `/cwf-new-subtask 303 303.4 …`.
2. Put each class in `open-task-dirs.md` to the owner (AskUserQuestion) with the
   recommended means; record the decision in the class's section, and per task whether
   it is abandoned (FR8), and commit before that class's hand edits.
3. **v2.0 task directories** (if the owner picks renaming): `v20-rename.pl` per c- D3:
   - before any rename, refuses unless the fixed 8-pair table checks against
     `version_vocabulary('2.0'|'2.1')`: every old name in 2.0, every new name in 2.1,
     one-to-one, covering all of 2.0;
   - per task directory, refuses if any target name exists or any phase-shaped file is
     not in the table; then composes every file's header with
     `template_version_lines(\@lines, '2.1')` (which finds the line inside
     `## Task Reference`, so prose that mentions "Template Version" is untouched) and
     refuses the directory if any composition dies; only then renames through `git mv`
     in list form and writes the composed files. Only files that exist are renamed;
   - a `git mv` or write that fails part way stops the script, names the file, and
     prints the restore line for that task directory (`git restore --staged
     --worktree -- <dir>` and `git clean` of its new names);
   - negative runs before first use: a table with one name changed, a directory holding
     a target name, a stray phase-shaped file, a file with no `## Task Reference`. Each
     refuses and leaves the tree unchanged (`git status`).

   Top-level task tree 1's subtasks 1.1–1.3 first; each renamed task directory
   validates as v2.1 before it joins the sequence below.
4. **Per class**: hand edits (renames and headers, or `Cancelled` and the fixed note for
   an abandoned task, FR8) → judgement commit → validate → Steps 1.3 and 1.5–1.12. The
   hand edits are committed first because the migration reads HEAD (corrects c- D3
   "Per class", which put the report first). Step 1.3's census re-derives the held-back
   set before each class; a tree leaves it once every task directory in it reads v2.1,
   and the next report run writes its fresh record.
5. FR7: `reason:` lines in each record; `hand-changes.md` for any task directory with
   none.
6. AC4 per hand and mechanical commit: the commit's diff shows only format lines (FR9),
   and no verdict block or line copied, added or altered (FR12).
7. Census: every task directory v2.2 (AC2); validate shows no deprecation count;
   `prove -rQ t/`. Anything not at v2.2 stops the task under FR10. A task directory
   left behind on purpose needs the owner's decision in `open-task-dirs.md` and the
   matching change to a-'s success criteria, never a silent de-scope.

## Code Changes
None to CwF (c- D4). The scratch scripts are listed above and not committed.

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

Run key: `9ec9cf63b536-1792933501`

### Best-Practice Review

**State**: no findings

Summary: the scratch Perl gates and the rename script now each get failing-case runs before use, one fixture per refusal cause; every migration write keeps its own owner prompt with no allow rule

### Improvements Review

**State**: no findings

Summary: the previous round's three simplifications are all applied — one fewer script, gate and staging merged into one process, and the hand-edit subtask points back at the mechanical sequence instead of copying it — and nothing shipped or already in scratch replaces the remaining scratch scripts

### Misalignment Review

**State**: findings

Summary: two scratch scripts still leave an existing helper unnamed — the open-phase check does not say it reads phase status with the migration's own status functions, and the gate and v2.0 rename run git add and git mv directly rather than through the pinned git wrapper that turns off pathspec pattern matching

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/plan-reviews/implementation/9ec9cf63b536-1792933501/misalignment.md`

### Robustness Review

**State**: findings

Summary: the remedy for a failed write run is always to re-run it, but a write stopped at an earlier commit, a tree that differs from HEAD, and an unreadable path anywhere (which fails every run even when that tree is excluded) all fail the same way again, so each needs its own remedy and the census should stop early on unreadable paths

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/plan-reviews/implementation/9ec9cf63b536-1792933501/robustness.md`

### Security Review

**State**: no findings

Summary: migration writes still need the owner's approval of the literal command; the gate and git add run in one process and stage only the written trees and their records; the scratch scripts run from a user-only directory and are tested on every refusal first; the rename refuses before any change

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Both steps done, through 303.3 and 303.4.

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived: three narrow fixes applied as the reviewers worded them; security, improvements and best-practice clean.

```text
round 9ec9cf63b536-1792933501 digest-of-round 330b5d612e31
superseded re-review
superseded re-review
superseded waived round 569428708106-1792847081 digest-of-round bf257e13bb19
superseded re-review
superseded re-review
digest c2323f36d72d
```
