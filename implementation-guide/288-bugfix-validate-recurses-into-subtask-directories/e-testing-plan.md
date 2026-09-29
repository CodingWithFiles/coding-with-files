# validate recurses into subtask directories - Testing Plan
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.1
- **Review Anchor**: c6482013b4d845d2180a2f3c64408f7ea06e6a80

## Goal
Define test strategy and validation approach for validate recurses into subtask directories.

## Test Strategy
### Test Levels
- **Unit, walker**: `t/taskpath.t`, calling `walk_task_tree` directly on `File::Temp`
  trees (AC8–AC11).
- **Unit, validator**: `t/validate-workflow.t`, calling `Workflow::validate($root)` on
  temp trees (AC1–AC6, AC13, AC14, and the AC12 root cases).
- **Unit, clamp**: `t/tasklayout.t` (`clamp_status_value`, FR7).
- **Unit, task inference**: `t/taskcontextinference.t` (AC15, FR8, recency and
  progress).
- **System**: `t/cwf-manage-phase-set-history.t`, running `cwf-manage validate` against
  its temp-repo fixture. This checks the exit code and that the other validators still
  print (AC12).
- **Acceptance**: `cwf-manage validate` on this repository stays green, and FR4's
  top-level report lines are unchanged against the Step 1 baseline (AC7). `prove -r
  t/` passes.

### Test Coverage Targets
- **Every AC** maps to at least one named test case below. Nothing is left to "covered
  implicitly".
- **Fail-first**:
  - AC1, AC3, AC4 and the AC12 failure cases are shown red against the pre-fix code
    before the fix, and the evidence is recorded in `f-`.
  - AC8–AC11 are red because the function does not exist.
  - AC5 and AC13 are guards: green before the fix and green after.
- **Permission cases** skip under root via `permissions_enforced`, and restore modes
  via `mode_guard`. Every unsearchable fixture holds at least one non-dot entry.

## Test Cases
### Functional Test Cases: walker (`t/taskpath.t`)
- **TC-W1 (AC8)**: identity and depth.
  - **Given**: `root/1-feature-a/1.1-bugfix-b/1.1.1-chore-c/` with an `a-task-plan.md`
    at each level.
  - **When**: the tree is walked with `select => /^\d/`.
  - **Then**: three nodes in pre-order, each with the correct `full_path`, `rel`
    (`1-feature-a`, `1-feature-a/1.1-bugfix-b`, …), `num` and `files`.
- **TC-W2 (AC8)**: symlinks never appear.
  - **Given**: a symlinked directory, a symlinked `.md` file and a symlink to a
    directory outside the tree, all among real entries.
  - **Then**: none of them appears as a node, in `files`, or through descent.
- **TC-W3 (AC8)**: rejected directories are not entered.
  - **Given**: `1-x/plan-reviews/4177-123/a-task-plan.md`.
  - **When**: the tree is walked with `select => /^\d/`.
  - **Then**: neither `plan-reviews` nor `4177-123` is yielded.
- **TC-W4 (AC8, bp finding)**: an unparseable admitted name.
  - **Given**: `9x-junk/`.
  - **Then**: its node has `num => undef` and correct `full_path`/`rel`/`files`, so no
    field is shifted.
- **TC-W5 (AC9)**: unreadable and unsearchable children.
  - **Given**: sibling directories `1-a` (mode 000), `2-b` (mode 0400, holding one
    file) and `3-c` (readable).
  - **Then**: `on_unreadable` is called exactly once each, for `1-a` and `2-b`. `3-c`
    is yielded, and so are its descendants.
- **TC-W6 (AC10)**: start cases.
  - An absent start returns `()`.
  - Each of these croaks matching `$UNREADABLE_PREFIX`: an unreadable start, an
    unsearchable (non-empty) start, and a symlinked start.
- **TC-W7 (AC11)**: argument validation and ordering.
  - A missing `select` croaks naming it, and so does a missing `on_unreadable`.
  - Two walks produce identical arrays, sorted at each level.
- **TC-W8 (robustness finding)**: callback errors propagate.
  - **Given**: a `select` that dies with `"boom"`.
  - **Then**: the walk dies with `"boom"`, and `on_unreadable` is never called.

### Functional Test Cases: validator (`t/validate-workflow.t`)
- **TC-V1 (AC1, fail-first)**: one violation each for a subtask `b-*.md` and a
  sub-subtask `c-*.md` that lack Status, naming the file.
- **TC-V2 (AC2)**: none of these gives a violation:
  - a sidecar `notes.md` in a subtask;
  - `.md` files under a subtask's `plan-reviews/`;
  - a phase-shaped file missing Status under `plan-reviews/4177-123/`.
- **TC-V3 (AC3, fail-first)**: `1-x/9x-junk/a-task-plan.md` and
  `1-x/9x-junk/9x.1-y/a-task-plan.md` both lack Status, and both are reported.
- **TC-V4 (AC4, fail-first)**: each case yields a `WORKFLOW` `**Readable**` violation
  labelled by clamped task-path, with the category asserted:
  - an unreadable subtask;
  - an unsearchable subtask;
  - a subtask under an unparseable parent;
  - a name failing the clamp (for example containing a space), which yields the
    `(unprintable task directory)` placeholder;
  - top-level pair 1: an unreadable directory with a parseable name;
  - top-level pair 2: an unsearchable directory named `9x-junk`.

  `off_set_scan()` output equals a snapshot of the same tree taken with the pre-fix
  module. The test records the expected structure literally.
- **TC-V5 (AC5, guard)**: none of these is reported:
  - a phase file missing Status inside a symlinked subtask;
  - one inside a real subtask under a symlinked top-level directory;
  - a symlinked phase file inside a real subtask.
- **TC-V6 (AC6)**: a tree with a subtask off-set file (`c-design-plan.md` in a chore
  subtask) and an unrecorded subtask. `off_set_files()`, `off_set_scan()`,
  `unrecorded_count()` and `malformed_type_headers()` contain no subtask.
- **TC-V7 (AC13, guard)**: a top-level `a-task-plan.md` without Status gives exactly
  one violation.
- **TC-V8 (AC12 unit, fail-first for the failure cases)**: the root cases.
  - Each of these gives one `WORKFLOW` violation labelled `implementation-guide`:
    - an unreadable `implementation-guide/`;
    - an unsearchable (non-empty) one;
    - a dangling symlink;
    - a regular file.
  - An absent root gives `()`.
  - A symlink to a valid tree gives no root violation, and its subtask phase file
    missing Status is still reported.

### Functional Test Cases: Status clamp (`t/tasklayout.t`, `t/validate-workflow.t`)
- **TC-C1 (FR7): `clamp_status_value` unit cases** in `t/tasklayout.t`.
  - Every value in the status set the validator uses passes: `CWF::TaskState`'s map,
    meaning the loaded config, else `%DEFAULT_STATUS_MAP`.
  - A 32-character value passes.
  - Each of these gives `undef`: ESC, U+202E, a 33-character value, a leading space,
    `Done!`, an embedded newline and a trailing newline.
  - In list context, a rejected value gives an empty list.
- **TC-V9 (AC14, fail-first): unsafe top-level name.**
  - **Given**: top-level directories named `1-x\e[31m` and `2-y\x{202E}z`, each with a
    phase file missing Status.
  - **Then**: each violation's `file`, `actual` and `fix` contain no ESC and no U+202E.
    Each label is `(unprintable task path)` plus the file name.
- **TC-V10 (AC14, fail-first): unsafe subtask segment.**
  - **Given**: `1-ok/1.1-a\e/` and `1-ok/1.2-b\e/`, each with a phase file missing
    Status.
  - **Then**: the labels carry `[1/1.1]` and `[1/1.2]` respectively, the two violations
    differ, and no field contains ESC.
- **TC-V11 (AC14, fail-first): unsafe Status values.**
  - **Given**: Status values holding ESC, U+202E, and a 60-character printable
    sentence.
  - **Then**: `actual` is `(withheld)`, and `fix` contains none of the raw text.
- **TC-V12 (AC14, part fail-first / part guard): ordinary invalid value.**
  - **Given**: a file with the invalid value `Done`.
  - **Then**:
    - `file` is `1-x/a-task-plan.md`, relative to `implementation-guide/` (fail-first:
      today it is absolute);
    - `actual` is `Done` (guard).

### Functional Test Cases: task inference (`t/taskcontextinference.t`)
Every case follows TC-8a's `_build_fixture` + `utime` pattern, applied to files only.
- **TC-I1 (AC15, fail-first):** every task's files are aged 12 h. The recency signal is
  null.
- **TC-I2 (AC15, fail-first):** two tasks' files share one recent mtime. Across 20
  calls to `get_all_signals`, recency `top` is always the lower task number.
- **TC-I3 (AC15, guard):** one task was touched now and three were aged 12 h. Recency
  `top` is the recent task.
- **TC-I4 (AC15, fail-first, owner decision):** two tasks have equal progress
  (identical Status mixes). Across 20 calls, progress `top` is always the lower task
  number.

The fail-first evidence for TC-I2 and TC-I4 must actually fail on today's code. If
hash order happens to agree across 20 calls, rerun under varied `PERL_HASH_SEED`, and
record that in `f-`.

### Functional Test Cases: system (`t/cwf-manage-phase-set-history.t`)
- **TC-S1 (AC12)**:
  - **Given**: the fixture repo, with `implementation-guide/` made unsearchable.
  - **When**: `cwf-manage validate` runs.
  - **Then**: the exit is non-zero, a `WORKFLOW` line names `implementation-guide`,
    and the security/other validator output still prints (TC-30 shape).

### Non-Functional Test Cases
- **Security (NFR4)**: covered by TC-W2, TC-W6 (symlinked start), TC-V5 and TC-V8
  (dangling root), plus clamping in TC-V4 and TC-C1/TC-V9 to TC-V12 (FR7).
- **Reliability (NFR5)**: TC-W5 (siblings continue), TC-W8 (bugs are not relabelled),
  TC-S1 (validate completes).
- **Performance (NFR1)**: no dedicated test. The full `prove -r t/` wall time stays
  within noise of the baseline run.
- **Regression**: `prove -r t/` in full, and `cwf-manage validate` on this repository
  diffed against the Step 1 baseline. The FR4 lines must be identical.

## Test Environment
### Setup Requirements
- `File::Temp` trees. `CWFTest::Fixtures::mode_guard` / `permissions_enforced` for mode
  changes, with a skip when running as root.
- `symlink` is available (POSIX only, per the project).
- There is no network and no database.

### Automation
- `prove -r t/` with no inline `PERL5OPT` (it is set in the settings environment).
- No CI change.

## Validation Criteria
- [ ] Every TC above passes. Fail-first evidence is recorded in `f-` for:
      - TC-V1, TC-V3, TC-V4 and TC-V8 (failure cases);
      - TC-V9 to TC-V11, and TC-V12's path half;
      - TC-I1, TC-I2 and TC-I4.
- [ ] `prove -r t/` is green.
- [ ] `cwf-manage validate` on this repository is green, and its FR4 lines equal the
      baseline.
- [ ] No sha256 violation after the manifest refresh.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass, plus TC-V10a. TC-V4's placeholder wording here is stale
(`(unprintable task path)` is correct, per `c-`).

## Lessons Learned
- Five tied candidates and 10 calls detect hash-ordered ties without `PERL_HASH_SEED`.
