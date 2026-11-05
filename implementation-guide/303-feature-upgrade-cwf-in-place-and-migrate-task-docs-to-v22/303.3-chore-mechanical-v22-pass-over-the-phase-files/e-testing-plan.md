# Mechanical v2.2 pass over the phase files - Testing Plan
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Template Version**: 2.2
- **Review Anchor**: da8cafedb4b1f29b0a380797648acd84293c0117

## Goal
Prove the mechanical pass did what b- requires (AC1–AC4), and that its scratch scripts
refuse what they must before their one real use.

## Test Strategy
### Test Levels
- **Unit (scratch fixtures)**: each scratch script in scratch git repositories (d- Step
  1.2). There is one failing run per refusal cause, plus the passing runs (b- AC1).
- **System (the clone, then this repository)**: the census, pre-checks, gate and commits
  of d- Steps 2–5, checked against b- AC1–AC4 from git and from the helpers' own output.
- **Regression**: `prove -rQ t/` and `cwf-manage validate`. No CwF code changes
  (b- NFR3), so these show that nothing else moved.

### Test Coverage Targets
- Every refusal cause named in d- has a failing run that names it, and every script has
  a passing run.
- Every AC has a check whose output is recorded in g-.

## Test Cases
### Functional Test Cases
- **TC-1**: the scratch scripts refuse each cause (AC1)
  - **Given**: scratch repositories under the leaf (`mkdir -m 0700`), one per fixture in
    d- Step 1.2
  - **When**: each script runs with `--root=<fixture>`
  - **Then**:
    - each failing fixture exits non-zero and names its cause, including the gate's
      open `header-less` record and `--fr2-list`'s backtick path;
    - each passing fixture exits 0;
    - `--fr2-list` copies no `found:`, `options:` or `reason:` text;
    - this repository's `git status` and `git diff --cached` are unchanged afterwards.
- **TC-2**: the census and pre-checks hold on the clone (FR1, FR3)
  - **Given**: Step 1's hashes committed in f-, and a fresh clone at this repository's
    HEAD
  - **When**: Steps 2 and 3.2 run
  - **Then**:
    - the held-back set is `1-chore-rollup`;
    - every `## Untouched` record names a held-back tree;
    - `open-phase-rounds.pl` prints nothing and exits 0;
    - after Step 3.2, no record shows an open `header-less` item.
- **TC-3**: each commit touches only what its step names (AC1, AC3)
  - **Given**: the three commits fast-forwarded from the clone
  - **When**: `git show --name-only -z` runs on each
  - **Then**:
    - the judgement commit lists only paths under `implementation-guide/.migrations/v2.2/`;
    - the mechanical commit lists only written trees and their records, and
      `mech-gate.pl` exited 0 for it;
    - the FR2 commit lists only `open-task-dirs.md`;
    - no record reads `writing`, and the held-back trees are unchanged across all three.
- **TC-4**: no verdict line or fence is added (AC3)
  - **Given**: the diff from the commit before Step 3.4 to the last 303.3 commit, over
    `implementation-guide/` outside 303's own directory
  - **When**: its added lines are matched against the fence grammar
    (`CWF::SecurityReview.pm:135`) and against `**State**:` and `**Status**:` lines
  - **Then**: no added line opens a `cwf-review` fence. Every added `**State**:` or
    `**Status**:` line sits in a migrated file, and has a removed line with the same
    value.
- **TC-5**: the FR2 list is complete (AC2)
  - **Given**: the mechanical commit
  - **When**: `format-census.pl` runs, then `--fr2-list`
  - **Then**:
    - every task directory the census reports below v2.2 has exactly one row;
    - held-back rows carry their items and cite no path;
    - the list's commit is the last commit of 303.3 that touches `implementation-guide/`
      outside 303's own directory.
- **TC-6**: nothing reads further on (AC3)
  - **Given**: `workflow-manager status --format=json`, saved to the leaf before Step 4.2
  - **When**: it is run again after the mechanical commit is fast-forwarded
  - **Then**: no task's progress, and no phase's status, is higher than before. f- lists
    every instruction-like text met, or says none was met.
- **TC-7**: failures leave this repository clean (NFR5)
  - **When**: 303.3 closes
  - **Then**:
    - `git reflog` of the task branch shows it moved only by commits made in this
      repository with no clone present, and by `merge --ff-only`;
    - each failure in f- records its `.out`, the clone's status, its remedy from "The
      rule for failures", and the step it resumed at.
- **TC-8**: the gates and the test suite (AC4)
  - **Then**:
    - validate passed immediately before each `--write` and after every fast-forward;
    - `prove -rQ t/` passes after the mechanical commit;
    - every failure in f- has its fix or a BACKLOG entry, and none that blocks FR1 or
      FR2 is open.

### Non-Functional Test Cases
- **Security (NFR4)**:
  - each `--write` call raised its own permission prompt. No settings file holds an
    allow rule naming `migrate-v2.1-to-v2.2`, and `git grep` over `.claude/` and `.cwf/`
    finds none;
  - every scratch-script run after Step 1 printed hashes that match f-'s copy;
  - no hash was recomputed. `git log -p` of the branch shows no change to
    `.cwf/security/script-hashes.json`.
- **Reliability (NFR5)**: each commit of 303.3 holds judgement records, migrated trees,
  the FR2 list or this subtask's directory, never a mix, so each one can be reverted on
  its own.
- **Performance (NFR1)**: none.

## Test Environment
### Setup Requirements
- The scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.3/`
  holds the fixtures, the clone, the `.out` files and the status snapshot.
- Only Perl core modules and git. The fixtures use the shipped migration and the CwF
  libraries from this checkout.

### Automation
- None beyond the scratch scripts and `prove -rQ t/`. Each check runs once, and g-
  records its output.

## Validation Criteria
- [ ] TC-1 to TC-8 pass, each with its output recorded in g-
- [ ] The NFR4 and NFR5 checks pass
- [ ] Validate passes after the last fast-forward, and `prove -rQ t/` passes

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-8, NFR4 and NFR5 pass; see `g-testing-exec.md`.

## Lessons Learned
See `j-retrospective.md`.
