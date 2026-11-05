# Simplify croak/carp error handling - Testing Plan
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.2
- **Review Anchor**: 1cdc3001281934283bc6660180ce2573b3c41b4c

## Goal
Define test strategy and validation approach for Simplify croak/carp error handling.

## Test Strategy
### Test Levels
- **Unit**: the new type and its helpers (`t/taskpath.t`).
- **Integration / process**: one uncaught raise and one re-wording script, run as
  subprocesses so stderr and exit status are observed as a user sees them.
- **Regression**: the whole of `prove -r t/`. This is a refactor, so the existing suite
  carries most of the weight; FR4 forbids editing asserted text.

### Coverage Targets
- Every FR/NFR acceptance criterion in `b-requirements-plan.md` maps to a case below.
- No new test for what an existing one already covers (TC-6b, `t/broken-tree-entry-points.t`).

## Test Cases
### Functional Test Cases
- **TC-1 (FR4, pinned — written and green at baseline, before any source change)**
  - **Given**: a directory chmod `000`, and the tree code at baseline.
  - **When**: a subprocess calls `CWF::TaskPath::list_task_dirs` on it with no trap.
  - **Then**: stderr is exactly `[CWF] TaskPath: unreadable directory: cannot read <dir>:
    Permission denied at <caller> line <n>.` (location matched as the caller's file, line
    number free) and the exit status is 13 (EACCES). The test is not edited afterwards.
- **TC-2 (FR4, pinned — same rule as TC-1)**
  - **Given**: an unreadable task root.
  - **When**: `.cwf/scripts/migrations/record-phase-sets --base-dir=<root>` runs.
  - **Then**: stderr is exactly `record-phase-sets: cannot read the task root (cannot read
    <root>: Permission denied)` and the exit status is its `EX_USAGE`. If that entry point
    cannot reach this branch from a fixture, use `cwf-checkpoint-commit`'s
    `cannot read task directory (…)` instead and record the swap in `g-`.
- **TC-3 (FR2)**: `is_unreadable` returns false, without dying, for `"x\n"`, `{}`, `[]`,
  `undef`, and a `BrokenTree`; true for an `Unreadable`.
- **TC-4 (FR2, NFR5)**: `trap_unreadable` returns the detail for an `Unreadable`, and
  rethrows a plain `die "x\n"` and a `BrokenTree` unchanged (same string / same object).
- **TC-5 (FR2 order case)**: existing `t/broken-tree-entry-points.t` line 77 and
  `t/taskpath.t` 1204-1205 (fixture switched to the literal prefix text) — a BrokenTree
  whose name holds the prefix text is never classified unreadable.
- **TC-6 (FR1 control bytes)**: raise with a path containing `\e` and `\n`; neither the
  stringified error nor `->detail` contains a raw control byte.
- **TC-7 (FR4 location bullet)**: an error raised with `''` ends `"\n"` with no
  ` at … line …`; one raised with the default ends with Carp's caller location.
- **TC-8 (FR5)**: existing TC-6b (`t/workflowfiles-v21.t` line 507) passes unedited.
- **TC-9 (FR3)**: the rewritten `t/taskpath.t` 1307-1324 subtest — the detail of a
  locked-directory raise equals `cannot read <dir>/locked/x: Permission denied`, from
  `->detail`, with no parsing.

### Non-Functional Test Cases
- **Security (NFR4)**: `cwf-manage validate` OK after hash re-recording; no blanket
  recompute in the diff.
- **Maintainability (NFR3)**: line count by the b-plan command below 43,099.
- **Reliability (NFR5)**: AC1 grep over `.cwf/lib`, `.cwf/scripts`, plus the `t/` grep
  for the deleted symbols — both empty except the one renderer.

## Test Environment
### Setup Requirements
- Fixtures under `File::Temp` dirs; unreadable cases skip when `$>` is 0 (root ignores
  mode bits), as the existing chmod tests in `t/taskpath.t` do.
- `PERL5OPT=-CDSLA` from the settings env; run `prove -r t/` bare.

### Automation
- `prove -r t/`; no CI in this repo.

## Validation Criteria
- [ ] TC-1, TC-2 green at baseline and unedited at the tip
- [ ] TC-3 to TC-9 green
- [ ] `prove -r t/` green
- [ ] AC1 and `t/` greps clean; line count below baseline
- [ ] `cwf-manage validate` OK

## Decomposition Check
0 of 5 signals triggered — unchanged from `b-requirements-plan.md`.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 9 test cases pass. TC-2's primary entry point worked, so its fallback was unused.

## Lessons Learned
TC-7's location regex accepts any line in the test file, so it cannot catch a wrong
default `$where`. Two reviewers found that gap through the docs instead.
