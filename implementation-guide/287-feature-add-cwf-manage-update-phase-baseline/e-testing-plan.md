# Add cwf-manage update-phase-baseline - Testing Plan
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Review Anchor**: 3278189ff28bfa5e422cb73eb2e2b78a48113537

## Goal
Define test strategy and validation approach for Add cwf-manage update-phase-baseline.

## Test Strategy
### Test Levels
- **Unit**:
  - one test file per new module: `t/committed-store.t`, `t/warning-baseline.t`,
    `t/phase-baseline.t`;
  - added cases in `t/validate-workflow.t` and `t/common.t`.
- **Integration**: `t/cwf-manage-phase-baseline.t`, which drives `cmd_validate` and the
  command through `do $cm` against fixture git repositories with a committed store.
- **Regression**: every existing test passes unedited. The approvals and history files
  are named in d- ("must pass unchanged").
- **Acceptance**:
  - AC1 and AC2 on this repository are run by the owner (h-rollout), because the agent
    never writes this repository's store;
  - AC15 runs in a throwaway clone.

### Coverage Targets
- Every b- acceptance criterion (AC1–AC16) maps to at least one case below.
- Every D4 malformed rule, every D6 completeness path and every D7 fallback has a
  failure-path case.
- Mutation checks: each security-relevant guard, when removed, turns at least one case
  red (as in Task 286).

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1, P5)**
  - **Given**: a fixture with an off-set file and a `no-templates` task, both covered by
    a committed store.
  - **When**: `validate` runs.
  - **Then**:
    - neither line prints;
    - the count line prints with N = 2;
    - the run ends `validate: OK`, exit 0.
- **TC-2 (AC2, FR2)**
  - **Given**: the TC-1 fixture.
  - **When**: `validate --verbose` runs.
  - **Then**: both lines print exactly as with no store, and the baselined listing names
    both task-paths and the off-set item.
- **TC-3 (AC3, FR3)**
  - **Given**: a baselined task that also has an invalid status value (a violation).
  - **When**: `validate` runs.
  - **Then**: the violation prints and the exit is 1. The violation list is identical to
    a run with no store.
- **TC-4 (AC4, FR5)**
  - **Given**: a store covering `f-rollout.md` in a task that now also has
    `g-maintenance.md`.
  - **When**: `validate` runs.
  - **Then**: the off-set line lists only `g-maintenance.md`.
- **TC-5 (AC5, FR5)**
  - **Given**: two `no-templates` tasks, only one of them covered.
  - **When**: `validate` runs.
  - **Then**: the line reads `1 task(s) ... (no-templates): <uncovered num>`.
- **TC-6 (AC6, FR4)**
  - **Given**: two tasks sharing a number, plus a subtask.
  - **When**: only one of the two is covered.
  - **Then**: the other still prints, and a subtask task-path is accepted as a key by
    `parse` and `apply`.
- **TC-7 (AC7, FR6, NFR4)**
  - **Given**: a store holding an entry of kind `approved`, and another of kind
    `security`.
  - **When**: `validate` runs.
  - **Then**:
    - the store is reported malformed (`undeclared kind`);
    - nothing is covered;
    - the approved line and a SECURITY violation both print.

  Also, mutating the hash returned by `baselinable_kinds()` does not change the next
  call.
- **TC-8 (AC8, FR7)**
  - **Given**: a committed store with an uncommitted edit, and separately a store that
    exists only in the worktree.
  - **When**: `validate` runs.
  - **Then**:
    - the edit is not applied, and the uncommitted line prints;
    - the worktree-only file is reported as uncommitted and nothing is applied.
- **TC-9 (AC9, FR8)**
  - **Given**: stale entries: one for an existing task, one for a deleted task, and one
    with an instruction-shaped task-path.
  - **When**: `validate` runs.
  - **Then**:
    - the first is named;
    - the other two are counted as `2 ... name no task (withheld)`;
    - no store text appears in the output.
- **TC-10 (AC10, FR8, FR10)**
  - **Given**: a shallow clone, an unreadable template pool, and a chmod 000 task
    directory.
  - **When**: `validate` runs, and then `update` runs.
  - **Then**: no entry of an affected kind or task is reported stale, and `update`
    refuses and writes nothing.
- **TC-11 (AC11, FR10, FR11)**
  - **Given**: no terminal.
  - **When**: `cwf-manage update-phase-baseline` runs.
  - **Then**: exit 1 with the "run by a person" message. Any argument gives exit 2.
  - Through the testable body:
    - the adds and drops are listed;
    - a dropped instruction-shaped entry is counted, not shown, and no item is printed;
    - the store is written sorted;
    - a second run prints `unchanged` and writes nothing;
    - an unparseable or unreadable worktree store is refused.
- **TC-12 (AC12, NFR5)**
  - **Given**: each of four faults:
    - a die injected into `report`;
    - a failed `require CWF::PhaseBaseline` (an `@INC` hook);
    - a die inside `_phase_set_lines`;
    - a failed store write.
  - **When**: `validate` or `update` runs.
  - **Then**:
    - after the first two, every line prints as with no store, plus the "not applied"
      line, with the same exit status;
    - after the third, the exit is 1;
    - after the fourth, the previous store is byte-identical and the exit is 1.
- **TC-13 (AC13, NFR3)**: `example-kind` goes through the whole seam cycle: parse,
  compute, apply and diff. The unedited approvals tests pass after the extraction.
- **TC-14 (AC14, FR12, NFR2)**:
  - `cwf-manage help` lists the command;
  - the glossary has the "phase baseline" heading;
  - each new problem line names its remedy.
- **TC-15 (store)**: `t/committed-store.t` covers:
  - `none`, `ok`, `uncommitted` and `unreadable` (including an `ls-tree` failure on a
    repository with commits);
  - `none` on an unborn HEAD;
  - `load_worktree`: success, absent, parse failure, over the cap, and a symlink.
- **TC-16 (parse)**: each D4 rule gives its fixed reason, and no reason echoes input
  text.
- **TC-17 (scan)**: `off_set_scan` covers `listed`, `dirs`, `unchecked` (for an
  unreadable directory and for an undetermined compare), a withheld `path`, and a reset
  between runs.
- **TC-18 (pinned_git)**: the caller's `GIT_SHALLOW_FILE` is restored afterwards.
- **TC-19 (green-run identity)**: with no store, the plain and `--verbose` output of
  `validate` on this repository is byte-identical to the Step 0 capture.

### Non-Functional Test Cases
- **Performance (AC15, NFR1)**: in a throwaway clone of this repository, take the
  slowest of three `validate` runs without a store and the slowest of three with a
  committed store covering the current warnings. The difference must be ≤ 0.2 s.
- **Security (NFR4)**:
  - TC-7, TC-9 and TC-11 cover never-baselinable kinds, withheld store text, and the
    terminal guard.
  - Mutation checks:
    - removing the undef-task guard turns TC-6 or TC-9 red;
    - removing the kind allowlist check in `parse` turns TC-7 red;
    - removing the known-task naming rule turns TC-9 red.
- **Usability (NFR2)**: TC-14.
- **Reliability (NFR5)**: TC-10 and TC-12.

## Test Environment
### Setup Requirements
- Temporary git repositories built with `CWFTest::Fixtures` (`isolate_git`,
  `create_git_repo`, `create_templates_tree`, `commit_all`), as in
  `t/phase-set-history.t`.
- `permissions_enforced` skips the chmod cases where directory modes are not enforced.
- The throwaway clone for AC15 lives in the task scratch directory and is deleted
  afterwards.
- This repository's `phase-baseline.json` is never created.

### Automation
- `prove -r t/` (bare, since `PERL5OPT` comes from settings), then `cwf-manage validate`.

## Validation Criteria
- [ ] TC-1 to TC-19 pass.
- [ ] The mutation checks turn the named cases red.
- [ ] AC15 is ≤ 0.2 s.
- [ ] The full suite passes, and the file and test totals are recorded against Step 0.
- [ ] `cwf-manage validate` passes.
- [ ] Owner acceptance (AC1 and AC2 on this repository) is handed over in h-rollout.

## Decomposition Check
No signals are triggered.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 19 cases PASS. The five mutation checks are killed (g- Pass 5). AC15 is met. AC1 and AC2 passed on this repository in g- Pass 4. Test Strategy placed them in h-rollout; they belonged in g-, and were run there once the task was reopened.

## Lessons Learned
- A failure-path test must prove which step refused, not only that the command failed (T1, and the TC-12 cases in Pass 5).
- An acceptance step only the owner can run belongs in testing-exec, as a blocking ask. Never plan it for rollout or for after the merge.
