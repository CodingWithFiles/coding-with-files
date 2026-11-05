# Upgrade CwF in place and migrate task docs to v2.2 - Testing Plan
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 60195163f581a481e0f1480c5291d39eba8de983

## Goal
Show AC1–AC4 hold, through the steps `d-implementation-plan.md` orders for 303.3 and
303.4. Each subtask's own e- cites the cases here that it runs.

## Test Strategy
### Test Levels
- **Script (scratch fixtures)**: negative runs of each scratch script before its first
  use (d- Scratch list, PBP 232), one fixture per refusal cause.
- **Acceptance (this repository)**: the census, validate and per-commit diff checks over
  the commits 303.3 and 303.4 make.
- **Suite (`prove -rQ t/`)**: unchanged code; run after each mechanical commit and at the
  end. `t/migrate-v21-to-v22.t`'s resume tests are AC1's NFR5 proof.

### Coverage Targets
- Every refusal cause of every scratch script has a failing fixture run.
- Every commit 303.3 and 303.4 make passes validate (NFR5) and the AC4 diff check.
- No new coverage tooling: this task ships no code (c- D4).

## Test Cases
### Scratch scripts, before first use
- **TC-1 `open-phase-rounds.pl` refuses a launched round**
  - **Given**: scratch fixtures: a non-terminal phase with a reviewer roster; one with
    lens `**State**:` lines and no roster; one with neither
  - **When**: the script runs on each
  - **Then**: the first two exit non-zero naming the file and its round state; the third
    passes (`ROUND_NONE`).
- **TC-2 `mech-gate.pl` refuses each cause and stages nothing**
  - **Given**: scratch git repositories, one per cause: `--write-exit` non-zero; a record
    reading `writing`; a `written` record with `## Untouched`; a changed tracked path
    outside the written trees; an untracked path under `implementation-guide/`
  - **When**: the gate runs on each
  - **Then**: each exits non-zero naming its cause, and `git diff --cached` is empty.
    A clean fixture passes and stages exactly its written tree and record; an untracked
    path outside `implementation-guide/` and an ignored file do not block it.
- **TC-3 `v20-rename.pl` refuses before any change**
  - **Given**: scratch copies of a v2.0 task directory: the table with one name changed;
    a directory already holding a target name; one with a stray phase-shaped file; one
    file with no `## Task Reference`
  - **When**: the script runs on each
  - **Then**: each refuses, and `git status` shows the copy unchanged. A clean copy ends
    with the v2.1 names, the original bodies, a `Template Version: 2.1` header inside
    `## Task Reference` and prose mentioning "Template Version" untouched; no file is
    created; it validates as v2.1.

### 303.3 — mechanical pass (AC1, AC2–AC4; FR4, FR5, FR9, FR10)
- **TC-4 census and held-back set before any write**
  - **Given**: 303.3 started
  - **When**: `format-census.pl`; report mode with no `--exclude`
  - **Then**: no unreadable path; the held-back set is `1-chore-rollup` (or as the census
    shows); every record with `## Untouched` names a tree in that set; counts in f-.
- **TC-5 no open phase launched a round (c- D4)**
  - **When**: `open-phase-rounds.pl` over the repository
  - **Then**: nothing printed. Any hit stops the task under FR10.
- **TC-6 judgement then mechanical commit**
  - **Given**: header-less reasons added; report run again with `--exclude=<held-back>`
  - **When**: judgement commit; own-directory commit; the Step 1.9 call
  - **Then**: the gate passes and stages only `written` trees and their records;
    validate OK after each commit; no record reads `writing`; excluded trees untouched;
    `prove -rQ t/` passes.
- **TC-7 FR5 list precedes any hand change (AC3)**
  - **Given**: 303.3 finished
  - **When**: `git log --diff-filter=A` for `open-task-dirs.md` and the first 303.4 hand
    commit
  - **Then**: `open-task-dirs.md` is committed first; every task directory not at v2.2
    has a row; record-backed rows give the record path and item classes; directories
    with no record list items in full; each class has one decision section.

### 303.4 — remaining phase files (AC2–AC4; FR6–FR9, FR12)
- **TC-8 exclusion holds until subtasks are v2.1**
  - **Given**: tree 1 with v2.0 subtasks
  - **When**: any report or `--write` run before 1.1–1.3 validate as v2.1
  - **Then**: the run's output says `1-chore-rollup: excluded`; tree 1 is unchanged.
    Once they validate, the census drops it from the set and the next report writes its
    fresh record.
- **TC-9 hand edits precede the report that reads them**
  - **Given**: a class's hand edits
  - **When**: its sequence runs
  - **Then**: the judgement commit holding them precedes the report run (git log order),
    and the record reflects the edited files.
- **TC-10 FR7 records**
  - **Given**: 303.4 finished
  - **When**: every task directory changed by a hand commit is listed
  - **Then**: each has `reason:` lines in its migration record, or an entry in
    `hand-changes.md`.
- **TC-11 every changed line is a format line (AC4; FR9, FR12)**
  - **Given**: each judgement, hand and mechanical commit of 303.3 and 303.4
  - **When**: `format-lines-check.pl <commit>` (scratch) lists every changed line of a
    phase file that is not a format line: the `Template Version` header, a review block,
    round or migration record files, a rename FR6 allows, FR8's status and note
  - **Then**: it lists nothing, or each listed line is reviewed and justified in the
    subtask's g-. In hand commits, no added or removed line is a ```` ```cwf-review ````
    fence or a `**State**:` line (FR12). No phase reads more reviewed, resolved or
    finished than before, save FR8's `Cancelled`.
- **TC-12 abandoned phases (FR8)**, if any
  - **Given**: an owner-abandoned task, recorded in `open-task-dirs.md`
  - **When**: its sequence runs
  - **Then**: its started phase reads `Cancelled` with the fixed note; no waiver exists;
    the tree migrates and validates.

### End state (AC2)
- **TC-13 every task directory is v2.2**
  - **Given**: 303.4 merged into this branch
  - **When**: `format-census.pl`; `cwf-manage validate`; `prove -rQ t/`
  - **Then**: census reports only v2.2, subtasks included; validate OK with no
    deprecation count and no provenance violation; the suite passes. Anything else is
    FR10, or an owner-recorded exception with a matching change to a-'s success
    criteria.

### Non-Functional Test Cases
- **NFR2**: every owner line given fits one line, or is a `! sh` script for a
  sandbox-blocked step only. Checked when given.
- **NFR3**: no CwF code changes; `prove -rQ t/` at TC-6 and TC-13.
- **NFR4**:
  - no settings file gains an allow rule for `migrate-v2.1-to-v2.2`
    (`git diff` of `.claude/settings*.json` across the task is empty for it);
  - every `--write` was a prompt on its literal command (f- logs each);
  - validate shows no sha256 violation at any commit.
- **NFR5**: validate after every commit (recorded per commit in f-); re-run recovery by
  `t/migrate-v21-to-v22.t`.
- **NFR1**: none; a run slow enough to notice is recorded as an FR10 surprise.
- **AC1**: every unexpected failure is in f- with its fix or BACKLOG entry.

## Test Environment
### Setup Requirements
- Scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303/`:
  `format-census.pl` (exists), `open-phase-rounds.pl`, `mech-gate.pl`,
  `v20-rename.pl`, `format-lines-check.pl`, and the fixtures for TC-1–TC-3 in scratch
  git repositories (literal `mkdir -m 0700`); core Perl only.
- The owner, for every `--write` prompt and each class decision.

### Automation
- `prove -rQ t/` for the suite. The scratch checks are scripts run at the points above;
  their output goes into the subtask's g-. Nothing is added to CI: they measure this
  task's outcome (D5).

## Validation Criteria
- [ ] TC-1–TC-3 pass before each script's first use
- [ ] TC-4, TC-6, TC-8, TC-13 pass (AC2)
- [ ] TC-7, TC-10, TC-12 pass (AC3)
- [ ] TC-11 passes for every commit (AC4)
- [ ] TC-5 passes, and every failure is recorded (AC1)
- [ ] NFR checks recorded

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–TC-13 pass (g-).

## Lessons Learned
See j-retrospective.md.
