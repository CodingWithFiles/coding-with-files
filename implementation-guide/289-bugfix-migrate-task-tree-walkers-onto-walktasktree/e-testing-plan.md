# migrate task-tree walkers onto walk_task_tree - Testing Plan
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.1
- **Review Anchor**: 9becb09b43674d56f55aa42e723e07d158e657e7

## Goal
Define test strategy and validation approach for migrate task-tree walkers onto walk_task_tree.

## Scope of this document
This is the **parent** testing plan. It fixes:
- the strategy and fixture conventions every subtask's `e-` follows;
- the shared fixture tree, so tests read alike across the four subtasks;
- the parent-level cases that only the integrated result can prove.

Each subtask's `e-` writes the per-site cases for its column of the AC ownership
table in `d-implementation-plan.md`. Every AC part is fail-first in exactly one
subtask. This revision replaces the first testing plan (three subtasks, no
broken-tree rule).

## Test Strategy
### Test Levels
- **Unit**: the `CWF::TaskPath` contract, in `t/taskpath.t`:
  - rules: `parse_dirname`, `is_task_shaped`, `$TASK_NUM_RE` via `validate` and
    `parse_branch`;
  - the check: `check_task_level`, `broken_tree` and its trap;
  - walking: `read_task_level`, walker `links`, the primitives, `find_base_dir`;
  - identity: the record builder.
- **Integration**: each consumer against a fixture tree, in its existing test file
  where one exists.
- **System**: commands run against an isolated git repo from
  `CWFTest::Fixtures::create_git_repo`: `cwf-manage validate`, `workflow-manager
  status`, `task-workflow delete`, `task-workflow next-num`, `task-context-inference`,
  and every hook script. This is the only level where exit codes and printed bytes
  are checked end to end.
- **Acceptance**: AC1–AC12, traced in the parent's `g-`.

### Coverage Targets
- Every AC part in the ownership table has a named test. It either failed before its
  fix, recorded in the owning subtask's `f-`, or is marked as a guard.
- No line-coverage tool (none in this project).
- Regression: `prove -r t/` green at every subtask checkpoint and at the parent tip.

## Shared fixture tree
Built per test with `create_task_dir` / `create_task_chain` in a temp directory, never
in the live tree (except the one live-tree guard, TC-P4).

**Valid shapes**

| Name | Shape | Exercises |
|---|---|---|
| `valid` | `5-feature-p/` with `5.1-bugfix-a/`, `5.2-chore-b/` | guards |
| `nondefault-base` | the same tree under a base path other than `implementation-guide` | D2 root recognition |
| `reviews-only` | a task holding only phase files and `plan-reviews/x/r.md` | FR4 guard |
| `linked-root` | `implementation-guide -> ./real-ig` (valid) | D5 |

**Broken trees (FR3)**

| Name | Shape | Exercises |
|---|---|---|
| `misnumbered` | `5-feature-p/6.1-feature-y/` | FR3 |
| `skip-level` | `5-feature-p/5.1.1-feature-y/` | FR3 |
| `dotted-top` | top-level `5.1-feature-y/` | FR3 |
| `dup-siblings` | `5-…/5.1-bugfix-a/` + `5-…/5.1-feature-b/` | FR3 |
| `dup-top` | `7-bugfix-a/` + `7-feature-b/` | FR3 |
| `word-type` | `5-feature-p/5.1-Feature-x/` | FR2/FR3 |
| `zero-top` | `01-feature-x/` | FR2/FR3 |
| `zero-nested` | `5-feature-p/5.01-feature-x/` | FR2/FR3 |
| `link-child` | `5-feature-p/5.1-feature-x -> ../9-feature-done` | FR3 |
| `self-loop` | `5-feature-p/5.1-feature-x -> .` | FR3, AC3 |

**Other hazards**

| Name | Shape | Exercises |
|---|---|---|
| `link-file` | `5-feature-p/a-task-plan.md -> ../elsewhere/plan.md` (inside the temp dir) | FR1, FR4 |
| `nested-in-reviews` | `5-feature-p/plan-reviews/5.1-feature-z/` | FR4 |
| `unreadable` | a subtask at mode `000` | FR5 |
| `unsearchable` | a subtask at mode `0400` (`r--`: listable, not searchable) | FR5 |
| `esc-name` | `5.1-feature-a\e[2J/` (broken by FR2; used for the banner) and phase file `a-\e[2J.md` in a valid task | FR6 |
| `esc-status` | `**Status**: In\e[2JProgress` | FR6 |
| `dangling-root` | `implementation-guide -> ./missing` | D5 |
| `shared-slug` | `3-feature-alpha/` + `7-bugfix-alpha/` | D7 guard |

Permission fixtures restore modes through `mode_guard`. They **skip**, with the reason
printed, when `permissions_enforced()` is false (running as root).

## Test Cases
### Parent-level functional cases
- **TC-P1 (AC10, FR10 guard)**: valid trees unchanged at each subtask tip.
  - **Given**: a scratch `git clone` at the subtask's merged tip.
  - **When**: `workflow-manager status` (text and `--format=json`) and `cwf-manage
    validate --verbose` are run, then `git checkout <289.1 tip> -- .cwf` and the same
    three are run again.
  - **Then**: each pair of outputs, and each pair of exit codes, is byte-identical.
    Run at the 289.2, 289.3 and 289.4 tips. At the parent tip it is replaced by
    `git diff --quiet <289.4 tip> HEAD -- .cwf` unless that diff is non-empty.
- **TC-P2 (FR10 guard)**: `task-context-inference` gives the same output under both
  `.cwf/` versions in the same clone.
- **TC-P3 (AC9)**: after 289.1:
  - the planning tree scan and the shipped `check_task_level` (TC-P4) both find no
    breach;
  - `git log --follow` on one phase file from each moved task reaches that task's
    first commit;
  - `validate` is `OK`, and `/cwf-status` shows `1-chore-rollup` with 1.1–1.3,
    Finished;
  - `validate --verbose` baselines the same warnings as before, under the new paths.
- **TC-P4 (289.2 guard, before wiring)**: the real `check_task_level` over this
  repository's live tree reports no breach.
- **TC-P5 (AC3, hooks)**: the hook set is every file under `.cwf/scripts/hooks/` plus
  `.cwf/templates/install/githooks/post-checkout.d/*`. Each is run against the
  `dup-siblings` fixture with a representative payload:
  - PreToolUse hooks exit 0 or 2;
  - the planning-write guard exits 2 with `tree:broken`;
  - every hook exits with its documented code, never 65 or 255;
  - no hook prints Perl's "used only once" warning.
- **TC-P6 (AC12)**: the call-shaped PerlConventions row flags a scratch
  `.cwf/lib/CWF/Probe.pm` that calls `list_task_dirs(` and is not on the allowlist,
  and passes this repository as merged. The hooks-trap row flags a hook that lacks
  the trap statement.

### Per-subtask cases (each written in its subtask's `e-`)
Each subtask gives Given/When/Then for its column of the AC ownership table, using
the fixture names above. Minimum sets:
- **289.1**: TC-P3 (the re-hierarchy), and the list of changed `**Task**:` fields
  checked against `validate`.
- **289.2**:
  - **AC2**: every broken-tree fixture is reported by `check_task_level` with the
    right rule, and `valid`/`nondefault-base` pass.
  - **AC3** for each entry point with `dup-siblings`: exit 65, the banner, no partial
    output. The entry points are resolution, the gate, `delete`, `next-num`,
    inference and `validate`. `validate` has two extra requirements:
    - with a tampered hashed file, the integrity section prints first;
    - `delete`'s swap-to-broken case at step E exits 2 through `die_partial`.
  - **AC4** (first): every `b-` AC4 case, including the swap seam asserting exit 2
    and the directory still present.
  - **AC5**: primitives, the gate, the history check and `record-phase-sets` with
    `unreadable` and `unsearchable`.
  - **AC6**: `esc-status` at the gate; `esc-name` in the banner and in `delete`.
  - **D5**: `dangling-root` croaks, and `linked-root` resolves.
  - **D7**: `shared-slug` is refused as ambiguous.
  - **Allocation**: `next-num` on a broken tree exits 65.
  - TC-P4 and TC-P5.
- **289.3**: the status view (text and JSON) with `self-loop` (ends promptly with
  exit 65), `unreadable` (row plus non-zero exit), `esc-name` in a valid task, and
  `link-file` (not read). Natural order is kept (`2` before `10`).
- **289.4**:
  - `validate` with `unreadable`: exactly one violation, exit 1;
  - `link-file`: not read;
  - `esc-name`: clamped;
  - each D11 site says "unreadable" on EACCES;
  - inference, the BACKLOG scan and `cwf-checkpoint-commit` with `esc-name` and
    `unreadable`;
  - TC-P6.

### Non-Functional Test Cases
- **Performance (AC11, NFR1)**: wall time of the three TC-P1 commands under both
  `.cwf/` versions, median of 3, recorded in each subtask's `g-`. No threshold; any
  noticeable slowdown is explained.
- **Security (NFR4)**: covered by the link, self-loop, ESC and dangling-root cases and
  by TC-P5. No fixture link points outside its temp directory.
- **Usability (NFR2)**: the banner's framing, rule names and fix text are asserted by
  string match in AC3. Unreadable messages keep `validate`'s wording.
- **Reliability (NFR5)**: the FR3, FR4 and FR5 cases; `delete` asserts the tree is
  unchanged after every refusal.

## Test Environment
### Setup Requirements
- Temp directories and git repos come from `t/lib/CWFTest/Fixtures.pm`
  (`create_git_repo`, `create_task_dir`, `create_task_chain`, `write_file`,
  `mode_guard`, `permissions_enforced`, `run_cmd`). Only TC-P4 reads the live
  `implementation-guide/`, and it never writes to it.
- `PERL5OPT=-CDSLA` comes from the settings env. Tests with non-ASCII literals
  `use utf8;`.
- TC-P1 needs only a local `git clone` into scratch; it never pushes or commits.
- TC-P5 runs hook scripts directly with a stdin payload. It does not rely on Claude
  Code registration.

### Automation
- `prove -r t/`, bare, at every subtask checkpoint and at the parent tip.
- `cwf-manage validate` runs after every checkpoint commit, so the TC-P6 rows guard
  every later commit.

## Validation Criteria
- [ ] Every AC part in the ownership table has a named passing test, with fail-first
      recorded in the owning subtask's `f-` (or marked guard)
- [ ] TC-P1 and TC-P2 byte-identical at each subtask tip; TC-P3–TC-P6 pass
- [ ] AC11 timings recorded
- [ ] `prove -r t/` and `cwf-manage validate` green at the parent tip
- [ ] Permission cases ran (not skipped) at least once, stated in `g-`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-P1–TC-P6 covered; TC-P1 repeated at the parent tip because 289.5 changed `.cwf/`.

## Lessons Learned
See j-retrospective.md § Key Learnings.
