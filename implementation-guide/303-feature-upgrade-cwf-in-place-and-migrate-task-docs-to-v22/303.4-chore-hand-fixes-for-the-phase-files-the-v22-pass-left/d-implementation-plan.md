# Hand fixes for the phase files the v2.2 pass left - Implementation Plan
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Template Version**: 2.2
- **Review Anchor**: 2dae5c4740034d96475f479d89e1c9054bacf635
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Carry out parent 303 d- Step 2 to meet this subtask's b-, with the owner's two class
decisions (2026-10-26, below). Method as 303.3's d-: every write and commit happens in a
disposable clone at `<leaf>/clone`, and this repository moves only by
`git merge --ff-only`. `<leaf>` is
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.4/`.

## Owner decisions (2026-10-26)
Measured on the v2.1 trees (the 2026-10-26 analysis): all 204 closure items are in
`Finished` phases, and each was refused by a rule that landed after, or with, the phase's
closing commit (Tasks 267, 275, 302). The 27 v2.0 directories are not in that count: the
migration plans nothing for a non-v2.1 task (script line 244). Step 1 measures them.
- **Closure items: reason line.** The shipped migration is changed so that a `reason:`
  can settle a `closure` item, as one already settles a `header-less` item
  (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, `by_reason`, lines 257–259, 301–305).
  No phase file is edited and no review is claimed. (Amended 2026-10-30, below.)
- **v2.0 task directories: rename script** (parent c- D3's recommended means): renamed to
  v2.1 names with a v2.1 header, no file created. Renames and the header line are format
  changes under parent FR9.
- **Abandoned tasks**: none expected (no `phase-open` item in the v2.1 trees); Step 1
  confirms it for the renamed directories.

**What this supersedes.** b-'s Constraint "the owner's waiver of a round does not clear
`round-end-unusable` … its gate route is re-running the review step" stays true of the
live gate: `cwf-set-status` and `closure_refusal` are unchanged. The owner's decision
adds a second route in the migration only. a-'s Milestone 1 names `open-task-dirs.md`
for the decisions; b- FR2 replaces that.

## Owner decisions (2026-10-30)
- **The owner's reason settles any closure item.** The 2026-10-26 decision was carried
  out by subtask 303.4.1, which let a reason settle only items whose history the
  migration could confirm; 150 of the 204 had no route. The owner deleted 303.4.1 and
  ruled: the rules stay hard to step outside, but the exception that lets work go forward
  is human-owned, like a reviewer waiver. So a `reason:` settles every closure item, the
  owner's reason is the record, and the agent never writes it: the owner runs the script
  that does.
- **The reason**: `waived: this evidence intentionally blank for historical reasons`, the
  same text on every closure item in this repository.
- **The change is made here**, in Step 4, not in a subtask. Nothing goes to `--exclude`.
  The closure gate runs only when a phase closes, and these phases are Finished, so a
  settled item fails nothing later; the status walk still lists the review that did not
  happen.

## Trade-offs
Useful > correct > simple > efficient, each roughly 3–30× less important than the one
before.
- **Useful**: any install can settle its own history the same way, with its owner's
  reason; nothing here is particular to this repository.
- **Correct**: no phase file is edited and no review is claimed. A reason counts only
  once committed and only for the refusal it names; each settled item stays in the
  committed record with its reason, and the run prints how many, so the waiver is
  surfaced, not smoothed. What keeps it the owner's is the same as for the other owner
  routes: the docs say so, and the commit shows who made it; nothing stops a writer who
  commits a reason anyway, so this is detection, not prevention.
- **Simple**: one flag on an existing item kind (`by_reason`, as `header-less` already
  uses), one owner-run fill and one `--write`. No sub-cause vocabulary, no history read.
- **Efficient**: not weighed.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/hand-changes.md`:
  the decision file (b- FR2): the decisions above, the owner's reason, and the
  what-and-why for any hand-changed task directory with no migration record.
- The 27 v2.0 task directories in the FR1 list: phase files renamed, header line set to
  2.1 (Step 3).
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (Step 4): closure items `by_reason`;
  a reason counts only committed and for the refusal it names; `options` names the
  owner's reason route; the per-tree line counts reason-settled items; POD and header
  comment say so. Its `script-hashes.json` entry in the same
  commit.
- `t/migrate-v21-to-v22.t` (Step 4): the new behaviour's tests.
- `INSTALL.md`, the migration's Update paragraph: a reason settles a closure item.
- `implementation-guide/.migrations/v2.2/<tree>.md`: report-mode records; `reason:` lines
  for the closure items, written by the owner's run (Step 5).
- `implementation-guide/<top-level task tree>/`: written by `migrate-v2.1-to-v2.2
  --write` (Step 6).
- `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/open-task-dirs.md`:
  regenerated by `format-census.pl --fr2-list` at the end; it should then list nothing.
- This subtask's f- and g-.

### Scratch only (not committed, not shipped)
In `<leaf>`, under the same rules as 303.3's d- "Scratch only": core Perl modules, a
required `--root`, list-form spawns, `-z` git paths, no path or argument taken from
phase-file content (b- NFR4).
- **Reused from 303.3's leaf**: `format-census.pl` and `mech-gate.pl`, copied unchanged.
  Their sha256 must match 303.3's `scripts.sha256` and its f-; then 303.3's fixture
  proof carries over. A mismatch stops (tamper rule).
- **`v20-rename.pl`** (new), per parent d- Step 2.3:
  - before any rename, refuses unless the fixed table (`a-plan`→`a-task-plan`,
    `b-requirements`→`b-requirements-plan`, `c-design`→`c-design-plan`,
    `d-implementation`→`d-implementation-plan`, `e-testing`→`e-testing-plan`,
    `f-rollout`→`h-rollout`, `g-maintenance`→`i-maintenance`,
    `h-retrospective`→`j-retrospective`) checks against
    `CWF::TaskLayout::version_vocabulary('2.0')` and `('2.1')`: every old name in 2.0,
    every new name in 2.1, one-to-one, covering all of 2.0;
  - takes the task directories from the census (`detect_format` reports v2.0), never
    from a typed list;
  - per directory, refuses if any target name exists or any phase-shaped file is not in
    the table; composes each file's header with `CWF::TaskState::template_version_lines`
    and refuses the directory if any composition dies; only then `git mv` (list form)
    and writes the composed files;
  - a failure part way stops, names the file, and leaves the clone to be discarded.
- **`rename-gate.pl`** (new): over `git diff --cached -M -z`, refuses unless every
  staged path is a rename in the table inside a v2.0 directory from the census, and the
  only changed line in each is the `Template Version` line, from 2.0 to 2.1.
- **`reason-fill.pl`** (new): writes the owner's reason, taken from `--reason-file`,
  into the empty `reason:` line of every open `closure` item in the records under
  `--root`. The owner runs it; the agent writes and proves it but never runs it on the
  real records. All or nothing: an item holding a different non-empty reason refuses
  the run and writes no record; one already holding the same reason is unchanged, so a
  re-run changes nothing. It touches no other item kind and no other line.
- **`record-gate.pl`** (new): over the whole staged set (`git diff --cached -z`),
  refuses any staged path outside `implementation-guide/.migrations/v2.2/`, and refuses
  unless every change is a removed empty `reason:` line and an added `reason:` line
  holding the reason file's text, inside a `### closure:` item. Any other added or
  removed line is refused.

## Implementation Steps
### The rule for failures
As 303.3's d- "The rule for failures": record the `.out` and the clone's `git status` in
f-, delete the clone, fix the cause, resume from a fresh clone at the step that failed
(Step 3 if the rename commit has not been fast-forwarded). A validate or `prove` failure
after a fast-forward, or a hash mismatch with no Step 0 record in f-, stops and goes to
the owner. Any count or set other than the one a step expects stops the same way and is
recorded in f-. Every scratch-script run is preceded in the same Bash call by
`sha256sum -c <leaf>/scripts.sha256 || exit 1`.

**Validate at each commit (b- AC1).** Every commit: validate passes with no provenance
violation. The deprecation count is reported, not a violation, and cannot reach zero
until Step 6: it may rise only at Step 3 (the renamed directories become v2.1), and must
be zero after Step 6. b- AC1's "no deprecation count at every commit" is read as the end
state; f- records the count per commit.

### Step 0: Scratch scripts, proven before use
1. Copy `format-census.pl` and `mech-gate.pl` from 303.3's leaf and check them against
   303.3's `scripts.sha256`; write `v20-rename.pl` and `rename-gate.pl`.
2. Run each new script against scratch git repositories (`mkdir -m 0700`), recording
   each run in f-; each failing fixture exits non-zero and names its cause, each passing
   one exits 0; this repository's `git status` and `git diff --cached` are unchanged
   afterwards. (`reason-fill.pl` and `record-gate.pl` are proven the same way in Step
   5.1.)
   - `v20-rename.pl` failing: a table with one name changed; a directory holding a target
     name; a stray phase-shaped file; a file with no `## Task Reference`; a v2.0-shaped
     directory the census does not report, which it must leave untouched. Passing: a
     v2.0 directory with a gap (no `c-design.md`), renamed with no file created.
   - `rename-gate.pl` failing: a staged rename outside the table; a table rename in a
     directory the census does not list as v2.0; a rename with a second changed line; a
     header changed to a value other than 2.1; a staged path that is not a rename.
     Passing: the passing rename above.
3. Record each script's sha256 in `<leaf>/scripts.sha256` and in f-; commit f-.

### Step 1: Measure the whole set (nothing fast-forwarded)
1. Fresh clone, HEAD checked equal to this repository's.
2. `format-census.pl --root=<leaf>/clone`: expect 27 v2.0 directories and held-back set
   `1-chore-rollup`.
3. `v20-rename.pl --root=<leaf>/clone` and `rename-gate.pl --root=<leaf>/clone`, then
   commit the renames in the clone (never fast-forwarded): report mode plans from the
   clone's HEAD, not its working tree. Then report mode with no `--exclude`.
4. f- records every open item's class, `found:` value and count, and whether any is
   `phase-open`. Anything outside the five closure values, or any open phase, goes to
   the owner before Step 2: the decisions are set from this result. (Steps 0–3 are
   done; see f-.)
5. Delete the clone.

### Step 2: Decisions (b- FR2)
Write the decision file (the decisions above, amended by Step 1 if needed) and commit it
on the task branch: no phase file changes, so no clone is needed. This precedes every
hand change (b- AC2).

### Step 3: v2.0 renames (hand commit)
1. Fresh clone; census as Step 1.2.
2. `v20-rename.pl --root=<leaf>/clone`, then `rename-gate.pl --root=<leaf>/clone`.
3. Commit in the clone; fast-forward the task branch; validate (the renamed directories
   must read v2.1). Census again: no v2.0 directory, empty held-back set. Delete the
   clone.

### Step 4: The migration change (on the task branch)
1. Amend the decision file with the 2026-10-30 decisions; commit it alone (b- AC2).
2. In `migrate-v2.1-to-v2.2`'s `plan_task`, the closure item gains `by_reason => 1`, so
   the existing rule at `plan_tree` (`state` becomes `resolved` when a reason is given)
   settles it, with two conditions that keep the waiver the owner's and tied to what was
   waived:
   - **Committed only.** A closure item's reason counts only as the record holds it at
     HEAD (`git cat-file`, as the tree is read), never from the working tree, in both
     modes. An uncommitted reason leaves the item open, so writing one line to disk
     settles nothing.
   - **Same refusal.** It counts only while the record's `- found:` equals the class the
     gate reports now; a different class reopens the item.

   Its `options` reads: the owner gives a reason to waive it (the agent never fills
   it), commits the record, and re-runs; or resolve it under v2.1, or `--exclude` the
   tree. The comment at the `by_reason` rule (it names header-less files only) is
   updated.
3. The per-tree output line gains a count of items a reason settled, for every
   `by_reason` kind. No reason text is printed; the committed record carries each one.
4. Tests in `t/migrate-v21-to-v22.t`, written red first. A new `fixture()` option builds
   a Finished phase the v2.1 gate refuses, one per measured `found` class that takes a
   different migration path: `round-end-unusable` (round records converted) and
   `evidence-free` (no round record, a blank record composed). For each:
   - no reason: report mode lists the closure item open and `--write` leaves the tree;
   - a committed reason: the item reads `resolved`, the per-tree count is 1, `--write`
     writes the tree, and `cwf-manage validate` passes on it, run in a copy of `.cwf/`
     as `t/cwf-manage-phase-baseline.t` does.
   And once:
   - a reason only in the working tree leaves the item open under `--write`;
   - a reason whose recorded `found:` differs from the current class leaves it open;
   - an item of another kind (`phase-open`) with a reason stays open.
5. Header comment (lines 7–9), POD and `INSTALL.md`'s Update paragraph: a closure
   item's reason is the owner's to give and commit, never the agent's, and it waives the
   refusal it names. Refresh the script's hash; `cwf-manage validate`; `prove -rQ t/`.
   One commit.

### Step 5: Reasons
A "check run" of report mode is made in a second, throwaway clone (`<leaf>/probe`), so
its record rewrites never reach a commit.
1. Write `reason-fill.pl` and `record-gate.pl`, and prove them as in Step 0.2 on fixture
   records produced by the Step 4 migration (each with its empty `reason:` lines):
   - `reason-fill.pl` failing: an item holding a different reason, in a run where
     another item would fill, which must leave every record byte-identical; a missing,
     empty, whitespace-only or multi-line reason file. Passing: every closure item filled and nothing else
     changed; a non-closure item left empty; a re-run that changes nothing.
   - `record-gate.pl` failing: a staged path outside `.migrations/v2.2/`; a removed
     `- state:` line; a filled reason on a non-closure item; a reason other than the
     reason file's text; a removed non-empty `reason:` line (an overwrite); an added
     line that is not `reason:`. Passing: the passing `reason-fill.pl` output.

   Add their sha256 to `<leaf>/scripts.sha256` and f-; commit f-.
2. **Refresh commit.** Fresh clone. Report mode, no `--exclude`, rewrites the records
   (the new `options` text, the renamed directories' items). Stage
   `implementation-guide/.migrations/v2.2/` only (paths checked with
   `git diff --cached --name-only -z`), commit, fast-forward, validate. A check run on
   the new HEAD must change nothing.
3. f- lists the open items by kind and `found:` value. Every open item must be a
   `closure` item, or the task stops (FR5).
4. **Reason commit, the owner's act.** Fresh clone. The agent writes the reason file
   and a run script (`sha256sum -c`, `reason-fill.pl`, `record-gate.pl`, then the commit
   in the clone) and gives the owner one `! sh <leaf>/fill-reasons.sh` line. The script
   first prints the reason text and the count of items it will fill, and stops unless
   the owner types `yes`; the owner can read the script before running it. After it,
   the agent fast-forwards and validates. A check run shows no open item.

### Step 6: Write and mechanical commit
1. Validate in this repository immediately before the write (b- NFR4).
2. A check run; f- states the trees `--write` will write (b- NFR4): all 103.
3. One Bash call, prompting the owner:
   `sha256sum -c <leaf>/scripts.sha256 || exit 1;
   .cwf/scripts/migrations/migrate-v2.1-to-v2.2 --write
   --base-dir=<leaf>/clone/implementation-guide > <leaf>/write-<n>.out 2>&1;
   <leaf>/mech-gate.pl --root=<leaf>/clone --write-exit=$? --write-out=<leaf>/write-<n>.out`.
4. Commit in the clone, fast-forward, validate (deprecation count zero), `prove -rQ t/`.

### Step 7: End state
1. `format-census.pl --root=<leaf>/clone --fr2-list` regenerates the FR1 list; commit,
   fast-forward, validate. The census reports only v2.2 (b- AC1).
2. f- holds, per commit of Steps 2–7, validate's result and the format-line check
   (b- AC1, AC3): `rename-gate.pl` for Step 3, the test run for Step 4, the path check
   and an unchanged check run for the Step 5.2 refresh, `record-gate.pl` for Step 5.4,
   `mech-gate.pl` for Step 6, path-only for Steps 2, 4.1 and 7.
3. Delete the clone. Anything not at v2.2 stops the task under FR5.

## Code Changes
`migrate-v2.1-to-v2.2` (Step 4): closure items settled by the owner's reason. The live
gate (`closure_refusal`, `cwf-set-status`, `cwf-checkpoint-commit`) is unchanged.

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

Run key: `38988053c7bb-1793378686`

### Best-Practice Review

**State**: findings

Summary: the reason-filling script is tested against a missing or multi-line reason file but not an empty one, which would silently write blank reasons that the commit gate also accepts; both earlier test gaps are closed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/plan-reviews/implementation/38988053c7bb-1793378686/best-practice.md`

### Improvements Review

**State**: findings

Summary: the change that lets a reason settle a closure item also prints every settled item with its reason, up to 204 identical lines, though the committed migration record already lists each with its reason; drop it or add a per-tree count to the existing summary line

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/plan-reviews/implementation/38988053c7bb-1793378686/improvements.md`

### Misalignment Review

**State**: findings

Summary: the migration test fixture has no CwF install for the planned validate check and the plan does not reuse the existing copy-the-install test pattern; printing reason-settled items for closure items only splits a mechanism header-less items already share; the measuring step still cites a deleted subtask

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/plan-reviews/implementation/38988053c7bb-1793378686/misalignment.md`

### Robustness Review

**State**: findings

Summary: the shipped migration's docs still tell the agent to fill reason lines, so letting a reason settle a closure item lets any install's agent waive the v2.1 closure gate itself, against the owner-only rule; the migration test covers one of the five measured closure classes, so an untested class can fail validation only after the fast-forward

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/plan-reviews/implementation/38988053c7bb-1793378686/robustness.md`

### Security Review

**State**: findings

Summary: the shipped migration change lets any writer of an uncommitted migration record clear a closure-gate refusal with one free-text reason line, not tied to the refusal class it waived and printed unescaped; owner-only authorship is enforced only by this task's procedure

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/plan-reviews/implementation/38988053c7bb-1793378686/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 0–7 were carried out. Deviations:
- `mech-gate.pl` regex changed at Step 6.
- TC-7 snapshot taken late.
- Step 6's `--write` was run by the agent inside `step6.sh`, not handed to the owner.
- Step 7's baseline repair was left open by f-; the owner did it (`ed60150c`).

## Lessons Learned
Step 5.4's pattern held: the owner runs a script in their own terminal, it prints what it
will do and stops for `yes`, and the output plus the commit are the evidence. Step 6 should
have used the same pattern. Any step that names the owner should be written that way.

## Review: Owner Choice (Waived)

**State**: waived

Round 4: all eleven findings applied (committed-only and same-refusal reasons, owner-only docs, per-class fixtures, count not text)

```text
round 38988053c7bb-1793378686 digest-of-round c76203f54dfd
superseded waived round 452e1e554818-1793038737 digest-of-round 038323a74f7a
superseded re-review
digest 0e2bc052ccc1
```
