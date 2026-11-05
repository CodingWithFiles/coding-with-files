# Hand fixes for the phase files the v2.2 pass left - Testing Plan
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Template Version**: 2.2
- **Review Anchor**: f04977d68fe16411e520c88ec528154e08215b80

## Goal
Prove the hand fixes meet b- AC1–AC4, that the migration change (d- Step 4) lets only
the owner's committed reason settle a closure item, and that each scratch script refuses
what it must before its one real use.

## Test Strategy
### Test Levels
- **Unit (shipped)**: d- Step 4.4's cases in `t/migrate-v21-to-v22.t`, written red first
  (TC-9).
- **Unit (scratch fixtures)**: each new scratch script in scratch git repositories
  (`mkdir -m 0700`), one failing run per refusal cause in d- Step 0.2 and Step 5.1, plus
  the passing runs. The two reused scripts are proven by hash against 303.3's
  `scripts.sha256`, not re-run on fixtures.
- **System (the clones, then this repository)**: d- Steps 1–7, checked against b- AC1–AC4
  from git and from the helpers' own output.
- **Regression**: `prove -rQ t/` and `cwf-manage validate` after every fast-forward,
  and after the Step 4 commit.

### Test Coverage Targets
- Every refusal cause named in d- has a failing run that names it; every script has a
  passing run.
- Every AC has a check whose output is recorded in g-.

## Test Cases
### Functional Test Cases
- **TC-1**: the scratch scripts refuse each cause (AC1, AC3)
  - **Given**: the fixtures of d- Step 0.2 (`v20-rename.pl`, `rename-gate.pl`) and Step
    5.1 (`reason-fill.pl`, `record-gate.pl`, on records the Step 4 migration wrote)
  - **When**: each script runs with `--root=<fixture>`
  - **Then**:
    - each failing fixture exits non-zero and names its cause, the empty and
      whitespace-only reason files included;
    - each passing fixture exits 0; a non-closure item is left empty; a
      `reason-fill.pl` re-run changes nothing;
    - the mixed `reason-fill.pl` run leaves every record byte-identical (`cmp`);
    - `v20-rename.pl` leaves the unreported v2.0-shaped directory untouched;
    - this repository's `git status` and `git diff --cached` are unchanged afterwards.
- **TC-2**: the reused scripts are 303.3's (AC1)
  - **When**: `sha256sum -c` runs against 303.3's `scripts.sha256`
  - **Then**: both match, and the hashes equal those in 303.3's f-.
- **TC-3**: decisions precede the hand changes they govern (AC2)
  - **Given**: the task branch after Step 7
  - **When**: `git log --reverse --name-only -z` runs over `hand-changes.md` and
    `implementation-guide/` outside 303's own directory
  - **Then**:
    - the Step 2 decision commit precedes the rename commit and the refresh commit;
    - the Step 4.1 amendment (2026-10-30 decisions) precedes the Step 4 code commit and
      the reason commit;
    - every abandoned-task decision, if any, precedes the first change to its directory;
    - every hand-changed task directory has a migration record or a what-and-why in the
      decision file.
- **TC-4**: each commit touches only what its step names (AC1, AC3)
  - **When**: `git show --name-only -z` runs on each commit Steps 2–7 made
  - **Then**:
    - decision commits list only `hand-changes.md`;
    - the rename commit lists only table renames inside census-reported v2.0
      directories, and `rename-gate.pl` exited 0 for it;
    - the Step 4 commit lists only the migration script, its test file, `INSTALL.md`
      and `script-hashes.json`;
    - the refresh and reason commits list only `implementation-guide/.migrations/v2.2/`;
      `record-gate.pl` exited 0 for the reason commit; the check run after the refresh
      changed nothing;
    - the mechanical commit lists only written trees and their records, and
      `mech-gate.pl` exited 0 for it;
    - the Step 7 commit lists only `open-task-dirs.md`.
- **TC-5**: renames read v2.1, then v2.2 (FR1)
  - **Then**: after Step 3, the census reports no v2.0 directory and an empty held-back
    set; after Step 6, the census reports only v2.2.
- **TC-6**: the owner's reason settles every closure item, and nothing else (FR4)
  - **Then**:
    - every filled `reason:` is the reason file's text, on a closure item only;
    - the reason commit is the owner's run: f- records the owner's `! sh` line and the
      script's printed reason and count before the commit;
    - after the reason commit, a check run shows no open item;
    - no earlier round's record changed (`git diff` of the branch over existing
      `plan-reviews/` and `changeset-reviews/` paths shows additions only).
- **TC-7**: nothing reads further on (FR4)
  - **Given**: `workflow-manager status --format=json`, saved to the leaf before Step 5
  - **When**: it is run again after Step 6
  - **Then**: no task's progress, and no phase's status, is higher than before. f- lists
    every instruction-like text met by path, line and description, or says none.
- **TC-8**: the gates and the suite (AC1, AC4)
  - **Then**:
    - validate passed with no provenance violation at every commit, and f- records the
      deprecation count per commit: rising only at Step 3, zero after Step 6;
    - `prove -rQ t/` passes after the Step 4 commit and after Step 6;
    - every failure in f- has its fix or a BACKLOG entry, and none blocking FR1 is open.
- **TC-9**: the migration change (d- Step 4.4), in `t/migrate-v21-to-v22.t`
  - **Given**: a fixture Finished phase the v2.1 gate refuses, once as
    `round-end-unusable` (round records converted) and once as `evidence-free` (no round
    record, a blank one composed)
  - **When / Then**, for each class:
    - no reason: report mode lists the closure item open; `--write` leaves the tree;
    - a committed reason: the item reads `resolved`, the per-tree count is 1, `--write`
      writes the tree, and `cwf-manage validate` passes in a copy of `.cwf/`;
  - **And** once each:
    - a reason only in the working tree leaves the item open under `--write`;
    - a reason whose recorded `found:` differs from the current class leaves it open;
    - a `phase-open` item with a reason stays open.
  - Each case fails before the change and passes after (red first).

### Non-Functional Test Cases
- **Security (NFR4)**:
  - the `--write` raised its own permission prompt, preceded in f- by the check run's
    tree list; no settings file holds an allow rule naming `migrate-v2.1-to-v2.2`
    (`git grep` over `.claude/` and `.cwf/`);
  - every scratch-script run printed hashes matching f-'s copy;
  - `git log -p` of the branch shows `.cwf/security/script-hashes.json` changed only in
    the Step 4 commit, which also changes the hashed script;
  - the shipped docs (header comment, POD, `INSTALL.md`, the `options` text) say a
    closure reason is the owner's to give and commit, never the agent's (read in g-);
  - no script took a path from phase-file content: the scripts' sources show names only
    from `-z` git output or the census, passed in list form.
- **Reliability (NFR5)**: each commit holds decisions, renames, the code change,
  records, migrated trees or the FR1 list, never a mix, so each reverts on its own.
- **Performance (NFR1)**: none.

## Test Environment
### Setup Requirements
- Scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.4/`:
  fixtures, `clone`, `probe`, `.out` files, the status snapshot and `scripts.sha256`.
- 303.3's leaf `scripts.sha256` and its two scripts, for TC-2.
- Perl core modules and git only; fixtures use the shipped migration and CwF libraries
  from this checkout (after the Step 4 commit, for the Step 5.1 fixtures).
- TC-9's validate copies `.cwf/` into its fixture, as `t/cwf-manage-phase-baseline.t`
  does.

### Automation
- None beyond the scratch scripts and `prove -rQ t/`. Each check runs once; g- records
  its output.

## Validation Criteria
- [ ] TC-1 to TC-9 pass, each with its output recorded in g-
- [ ] The NFR4 and NFR5 checks pass
- [ ] Validate passes after the last fast-forward, and `prove -rQ t/` passes

## Decomposition Check
No new signal. The migration change is small (one flag and two conditions) and is made
here, not in a subtask (2026-10-30 decision).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-9 passed, three with recorded deviations (TC-2, TC-6, TC-7). NFR4's own-prompt
check failed (g- pass 1), and the transcript confirms it: the `--write` was approved by the
auto-mode classifier, not by the owner.

## Lessons Learned
NFR4's check named no evidence. A check that the owner approved a call should read the
transcript's permission decision source (`user_*`), or rest on a step the owner runs
themselves. A verbal account is not evidence.
