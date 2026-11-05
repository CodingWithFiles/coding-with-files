# status view onto the walker - Testing Plan
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.2
- **Review Anchor**: aa61051226d7c16ac1df1c17463b5312488f6268

## Goal
Define test strategy and validation approach for status view onto the walker.

## Test Strategy
### Test Levels
- **Unit**:
  - `t/taskpath.t`: `skipped_subtree_text`, and `_warn_skipped`'s pinned line;
  - `t/workflowfiles-v20.t`: `list`'s `lstat` roster.
- **System**: new `t/status-aggregator-walker.t`. Each case runs the aggregator as a
  process (`run_cmd`) against a temp git repo, once per version (`v2.0`, `v2.1`).
  Exit codes and printed bytes are checked on stdout and stderr separately.
- **Acceptance**: b- AC1–AC7, traced in g-. The parent's AC10 (scratch clone,
  `.cwf/` swapped) and AC11 (timings) run in g-.

### Test Coverage Targets
- Every b- AC, and every case c- added beyond b- (S2 vanished, S4 resolution, S6
  no-fallback, S5 warning), has a named case below.
- Each non-guard case's red run is recorded in `f-` before its fix.
- No line-coverage tool (none in this project).
- Regression: `prove -r t/` green at every commit.

## Fixtures
All built with `CWFTest::Fixtures` in a temp directory. Shapes follow the parent
`e-` table.

| Name | Shape |
|---|---|
| `valid` | `1-chore-a`, `2-feature-b` (with `2.1-bugfix-c`, holding `2.1.1-chore-d`), `10-feature-e`. Configured Status values only. Timestamps pinned by `utime`; no commits. |
| `unreadable` / `unsearchable` | `valid`, with `2.1-bugfix-c` at `000` / `0400` |
| `root-000` / `root-0400` | `valid`, with `implementation-guide` at `000` / `0400` |
| `esc-name` | a valid task `3-feature-a\e[2J\x{9b}b` holding an unknown Status |
| `esc-status` | a valid task whose Status is `In\e[2J\x{9b}Progress` |
| `esc-unreadable` | `5-feature-p/5.1-feature-a\e[2Jb` at `000` |
| `self-loop` / `dup-siblings` | the parent `e-` shapes |
| `link-file` (v2.1) | `a-task-plan.md` → `<tmp>/target.md` (marker `MARKER-QX7`, an mtime that would reorder) |
| `link-file-v20` | v2.0 names. `b-requirements.md` → the marker target. A variant also holds a regular `requirements.md`. |

Permission fixtures skip when `permissions_enforced()` is false, and restore their
modes through `mode_guard`.

## Test Cases
### Guards (green on the unchanged code; Step 1)
- **TC-1 (AC6, FR5)**: valid trees are byte-identical.
  - **Given**: `valid`.
  - **When**: the d- Step 1 matrix is run with both versions:
    - no task-id: `--depth=0|1|-1`, `--limit=1`, each `--sort`, `--workflow`;
    - task-id `2` and `2.1`, by slug and by task-path, each with the default
      depth, `--depth=0`, `--depth=1` and `--limit=1`;
    - every run in text and in JSON.
  - **Then**: stdout, stderr and the exit code equal the literals captured from the
    unchanged scripts. Order puts `2` before `10`, and a `2` filter excludes `10`.
    The literals are never re-captured.
- **TC-2 (AC3, FR2)**: a broken tree stops the view.
  - **Given**: `self-loop`; `dup-siblings`.
  - **When**: both versions run at `--depth=0` and `-1`, text and JSON, under a 10 s
    alarm.
  - **Then**: exit 65; stderr carries `BROKEN TASK TREE`; stdout is empty.
- **TC-3 (AC4, v2.1 half)**: a linked phase file is not read.
  - **Given**: `link-file`.
  - **When**: v2.1 runs with `--workflow`, `--sort=date` and `--sort=modified`.
  - **Then**: `MARKER-QX7` appears nowhere, and the order equals the order without
    the link.
- **TC-4 (AC4, timestamps, v2.0)**:
  - **Given**: `link-file-v20` (no `requirements.md`).
  - **When**: v2.0 runs with `--sort=date` and `--sort=modified`.
  - **Then**: the order equals the order without the link.

### Fail-first
- **TC-5 (S3 wording)**:
  - **Given**: nothing.
  - **When**: `skipped_subtree_text('x')` is called. Separately, `enumerate_tasks`
    meets `unreadable` with no callback.
  - **Then**: it returns `skipping x and its subtasks — it could not be read`, and
    the stderr line equals today's byte for byte.
- **TC-6 (S6)**:
  - **Given**: `link-file-v20`, and its variant.
  - **When**: `WorkflowFiles::list` is called.
  - **Then**: `b-requirements.md` is not listed, and in the variant neither is
    `requirements.md`.
- **TC-7 (AC4, v2.0 `--workflow`)**:
  - **Given**: `link-file-v20`.
  - **When**: v2.0 runs with `--workflow`, text and JSON.
  - **Then**: `MARKER-QX7` appears nowhere, and `b-requirements.md` is not listed.
- **TC-8 (AC1)**: unreadable is reported, and the view carries on.
  - **Given**: `unreadable`; `unsearchable`.
  - **When**: both versions run with no task-id, text and JSON. Then with
    `--depth=0`, with `--limit=1`, and with task-id `10`.
  - **Then**:
    - exit 3;
    - every readable task is listed: in the full runs, `1`, `2`, `10`; in the
      filtered runs, the ones in scope;
    - text ends with `skipping 2-feature-b/2.1-bugfix-c and its subtasks — it could
      not be read`;
    - JSON has `unreadable: ["2-feature-b/2.1-bugfix-c"]`, and `tasks[]` holds no
      entry for it;
    - stderr matches neither `Use of uninitialized` nor `at \S+ line \d+`.
- **TC-9 (AC1, withheld name)**:
  - **Given**: `esc-unreadable`.
  - **When**: both versions run, text and JSON.
  - **Then**: exit 3. Text shows `(unprintable task path)`; JSON has
    `unreadable: [null]`. No 0x1B in either stream, and no `\u00` escape.
- **TC-10 (AC2)**: an unreadable root is an error.
  - **Given**: `root-000`; `root-0400`.
  - **When**: both versions run with no task-id, with task-id `2`, and with the slug
    task-id.
  - **Then**: exit 1; stderr starts `Error: cannot read the task root`; stdout is
    empty.
- **TC-11 (S4)**: an unreadable level met during resolution.
  - **Given**: `unreadable`.
  - **When**: both versions run with task-id `2.1.1`, which sits below the
    unreadable directory.
  - **Then**: exit 2; stderr is `Error: cannot enumerate tasks: part of the task tree
    is unreadable`; stdout is empty.
- **TC-12 (S2, named task unreadable)**:
  - **Given**: `unreadable`.
  - **When**: both versions run with task-id `2.1`.
  - **Then**: exit 3; stdout holds the header, no task rows, and the report line
    (the JSON holds an empty `tasks` and `unreadable`).
  - If resolution of `2.1` itself refuses (its parent lists it, so it should
    resolve), record the observed exit in `f-` and treat it as TC-11's case.
- **TC-13 (S2, vanished)**:
  - **Given**: `valid`, run under `PERL5OPT=-MCWFTestShim::VanishAfterResolve`,
    which removes the resolved directory after resolution.
  - **When**: both versions run with task-id `10`.
  - **Then**: exit 2; stderr is `Error: no task matches identifier`; stdout is
    empty.
- **TC-14 (AC5, FR4)**: unsafe names and Status values are clamped.
  - **Given**: `esc-name`; `esc-status`.
  - **When**: both versions run with `--workflow`, text and JSON.
  - **Then**, on stdout and on stderr, asserted separately:
    - no 0x1B and no 0x9B;
    - JSON has no `\u00` escape;
    - text shows `(withheld)` for the slug and the Status, and JSON `null` for
      `task` and `status`;
    - the stderr `Unknown status` line reads `in task 3, <phase file>`, and never
      contains `feature-a`.
- **TC-15 (S5 wording, safe value)**:
  - **Given**: a valid task with the Status `Weird` in one phase file.
  - **When**: v2.1 runs, then v2.0.
  - **Then**: stderr has `Warning: Unknown status "Weird" in task <num>, <phase
    file>`.

### Non-Functional Test Cases
- **Performance (NFR1, parent AC11)**: g- records the median of 3 wall times for
  `workflow-manager status`, text and JSON, under the 289.1 `.cwf/` and this tip's.
  No threshold; a noticeable slowdown is explained.
- **Security (NFR4)**: TC-3, TC-4, TC-7, TC-9 and TC-14. No fixture link points
  outside its temp directory.
- **Usability (NFR2)**: TC-5 pins the shared wording; TC-8 matches it in the report.
- **Reliability (NFR5)**: TC-2, TC-8 and TC-10–TC-13. No run exits 0 over a partial
  or empty answer.
- **Regression (parent AC10)**: in a scratch clone of this tip, compare
  `workflow-manager status` (text, `--format=json`) and `cwf-manage validate
  --verbose` under this tip's `.cwf/` and 289.1's (`c4c8dea5`). Three runs each.
  Check exit codes and non-empty output **before** comparing (289.2's lesson). Any
  difference must be the S5 warning wording, and is named in g-.

## Test Environment
### Setup Requirements
- Temp directories and repos come from `t/lib/CWFTest/Fixtures.pm`. Only the AC10
  scratch clone touches this repository, read-only, under
  `<scratch>/task-289.3/ac10/`.
- `PERL5OPT=-CDSLA` comes from the settings env. The shim (TC-13) is appended to it
  inside the test, not set inline on a command line.
- Not run as root: g- states whether the permission cases ran.

### Automation
- `prove -r t/`, bare, at every commit.
- `cwf-manage validate` after every checkpoint commit.

## Validation Criteria
- [ ] TC-1 to TC-15 pass on both versions, with each non-guard red run recorded in
      `f-`
- [ ] `prove -r t/` green; `cwf-manage validate` OK
- [ ] Permission cases ran (no skip), stated in g-
- [ ] Parent AC10 byte-identical, or each difference named; AC11 timings recorded

## Decomposition Check
No signal triggered (see c-).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-15 pass on both versions, plus TC-2b and the exit-255 case (g-).

## Lessons Learned
Golden literals captured once from the unchanged scripts, with no re-capture path in the
tracked test, made byte-identity (AC6) cheap to hold through every later edit.
