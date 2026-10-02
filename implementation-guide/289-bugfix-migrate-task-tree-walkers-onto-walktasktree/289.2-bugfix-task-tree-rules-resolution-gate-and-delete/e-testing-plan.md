# task tree rules, resolution, gate and delete - Testing Plan
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.1
- **Review Anchor**: af003443237f94cd7777291de1eebb4246b6e39c

## Goal
Define test strategy and validation approach for task tree rules, resolution, gate and delete.

## Test Strategy
The parent's `e-` fixes the levels, the fixture conventions and the fixture names
(`valid`, `dup-siblings` and the rest; parent `e-` § "Shared fixture tree"). This file
gives the 289.2 cases, keyed to this subtask's `b-` AC numbers and to the `d-` step
whose commit adds them. Each case fails before its step's change and passes after,
unless it is marked **guard**. The red run is recorded in `f-`.

### Test Levels
- **Unit** (`t/taskpath.t`): the rules, the check, the object and its helpers, the
  primitives, the record builder and resolution.
- **Integration**: the gate, history, inference and the write-guard decision, each in
  its existing test file.
- **System**: commands run against a `create_git_repo` fixture repo, where exit codes
  and printed bytes are checked. The commands are `task-workflow delete`,
  `next-num`, `context-manager hierarchy`, `workflow-manager gate`,
  `task-context-inference`, `cwf-manage validate`, and every hook script.
- **Acceptance**: AC1–AC13, traced in `g-`.

### Coverage Targets
- Every AC has at least one named case below, and every case names its AC.
- Regression: `prove -r t/` green at every one of `d-`'s eight commits.
- Permission cases run, not skipped, at least once (not as root). `g-` says so.

## Test Cases
### Step 1 — `delete` (`t/task-workflow-delete-containment.t`)
Given a fixture repo with one most-recent, unmerged task `5-feature-p` on its branch,
at the top of the stack:
- **TC-1.1 (AC1)**: when it holds one of the following, `delete` exits 1, names the
  blocker (rendered), and leaves the tree, both branches, `HEAD` and the stack
  unchanged:
  - a symlinked file;
  - a symlinked directory;
  - a `000` subdirectory;
  - an `r--` subdirectory;
  - `plan-reviews/5.1-feature-z/`;
  - a dot-named symlink;
  - a dot-named `000` directory;
  - a dot-named directory holding a task.
- **TC-1.2 (AC1)**: when the target is itself a symlink, `000`, `r--`, missing or not
  a directory, `delete` exits 1 and changes nothing.
- **TC-1.3 (AC1, guard)**: a task holding only phase files and `plan-reviews/x/r.md`
  is deleted: exit 0, directory gone, stack popped.
- **TC-1.4 (AC1)**: the swap shim at Call 2. Each case expects exit 2, the directory
  present, the branches gone, the stack entry kept, a message containing "kept", and
  no "rerun". The shim does one of:
  - (a) replaces the whole directory with a clean one;
  - (b) adds a symlink inside the directory;
  - (c) adds a nested task inside the directory;
  - (d) returns `()`.
- **TC-1.5 (AC6)**: an ESC-named entry beneath the target. The refusal output carries
  no byte 0x1B.
- **TC-1.6 (AC7)**: `delete` holds no `-d $full_path` test, and a `000` target at
  step E is not skipped as vanished. This is TC-1.4 with a mode change, not a swap.

### Step 2 — the name rule (`t/taskpath.t`)
- **TC-2.1 (AC9)**:
  - `validate` refuses `01`, `5.01` and `0`, and accepts `1` and `10.2`;
  - `parse_dirname` refuses `5.1-Feature-x`, `01-feature-x` and `5.01-feature-x`;
  - `parse_branch('feature/01-x')` returns `()`.
- **TC-2.2 (AC9)**: `resolve_num('01')` is undef. A leading-zero argument to
  `next-num --parent=01` is refused as invalid.
- **TC-2.3 (AC9, guard)**: `shared-slug` resolved by the slug `alpha` is refused as
  ambiguous, naming both numbers.
- **TC-2.4 (guard)**: `canonical_task_num` answers as it did for canonical numbers,
  so `t/backlog-structure.t` passes unchanged.

### Step 3 — the check, unwired (`t/taskpath.t`)
- **TC-3.1 (AC2)**: `check_task_level` over each broken fixture reports the breach
  with its rule:
  - `misnumbered` and `skip-level`: `misnumbered`;
  - `dotted-top`: `misnumbered`;
  - `dup-siblings` and `dup-top`: `duplicate`;
  - `word-type`, `zero-top` and `zero-nested`: `bad-name`;
  - `link-child` and `self-loop`: `task-shaped-link`.
- **TC-3.2 (AC2, guard)**: `valid` and `nondefault-base` report nothing.
- **TC-3.3 (FR3)**: in a child process, untrapped `broken_tree` exits 65 and its
  STDERR starts `[CWF] BROKEN TASK TREE`. Trapped, it dies with a
  `CWF::TaskPath::BrokenTree`.
- **TC-3.4 (S1)**: `rethrow_if_broken` re-dies on the object and returns on a string
  that contains the banner text.
- **TC-3.5 (AC6)**: a breach entry holding ESC renders as `?` in the banner.
- **TC-3.6 (AC10, guard)**: every task level of the live `implementation-guide/`
  passes `check_task_level`. Read-only.

### Step 4 — postures (`t/validate-perl-conventions.t`, `t/hooks-broken-tree.t`, `t/taskpath.t`)
- **TC-4.1 (AC11)**: a scratch hook, and a scratch git part, each without the trap
  line, are flagged. This repository passes.
- **TC-4.2 (AC3, hooks)**: each file under `.cwf/scripts/hooks/`, and
  `post-checkout.d/10-cwf-task-stack`, is run on `valid` with a representative
  payload. Each exits with the code its own test asserts, and STDERR has no "used
  only once". This is a guard at Step 4; Step 5 repeats it on `dup-siblings`
  (TC-5.6).
- **TC-4.3 (S1)**: each of the six prefix traps, given a `BrokenTree` whose banner
  holds the prefix text, rethrows the object unchanged.

### Step 5 — wiring (`t/broken-tree-entry-points.t`, `t/pretooluse-planning-write-guard.t`, `t/planning-guard.t`)
- **TC-5.1 (AC3)**: on `dup-siblings`, each of the following exits 65, prints the
  banner on STDERR, and prints nothing on STDOUT:
  - `context-manager hierarchy 5.1`;
  - `workflow-manager gate --task-num=5 --phase=f`;
  - `task-workflow delete 5.2` (Call 1);
  - `task-workflow next-num --parent=5`;
  - `task-context-inference`.
- **TC-5.2 (AC3)**: `cwf-manage validate` on `dup-siblings` exits 65. With a tampered
  hashed file, the integrity violation line precedes `[CWF] BROKEN TASK TREE`.
- **TC-5.3 (AC3)**: `validate` on a breach whose entry name holds the unreadable
  prefix exits 65, not 1 or 255.
- **TC-5.4 (AC3)**: `delete`, when the shim introduces `dup-siblings` only at Call 2,
  exits 2, not 65.
- **TC-5.5 (AC3)**: a misnumbered task beneath a `000` directory is reported as
  unreadable, and the command does not exit 65.
- **TC-5.6 (AC3)**: the TC-4.2 hook run, repeated on `dup-siblings`. Also:
  - the write guard in `enforce` denies with reason exactly `tree:broken`, both
    through a phase-file path and when only the stack-top resolution meets the
    breach;
  - the reason holds no fixture name;
  - `observe` permits and logs the token;
  - a payload the guard denies on `valid` is still denied.
- **TC-5.7 (AC13)**: `zero-top` exits 65. After `git mv 01-feature-x 1-feature-x`,
  and changing `**Task**: 01` to `1` in its files, `context-manager hierarchy 1` and
  `validate` do not exit 65.

### Step 6 — identity, gate, history, inference
- **TC-6.1 (AC4)** `t/subtask-gate.t`:
  - a non-task-shaped symlinked child is ignored, so the gate opens with the real
    children terminal;
  - a task-shaped symlinked child makes the gate exit 65;
  - a symlinked phase file blocks (**guard**).
- **TC-6.2 (AC5)** `t/subtask-gate.t`: `unreadable` and `unsearchable` children each
  block, and the refusal names them.
- **TC-6.3 (AC6)** `t/subtask-gate.t`: `esc-status` renders `(withheld)`, and the
  output holds no 0x1B.
- **TC-6.4 (AC5)** `t/taskpath.t`:
  - `list_task_dirs` on `r--` croaks with the prefix;
  - `resolve_any('9')` succeeds with `5.1` at `000`;
  - `resolve_num('5.1.2')` croaks unreadable;
  - `resolve_any` by a slug whose only match is readable, with a subtree skipped,
    returns the unreadable reason;
  - `find_children('99')` is `()`.
- **TC-6.5 (AC8)** `t/taskpath.t`:
  - `linked-root` resolves and walks;
  - `dangling-root` croaks with the unreadable prefix, and `context-manager
    hierarchy 1` on it does not exit 65 and does not say "not in a CWF repo".
- **TC-6.6 (AC5)**:
  - `t/phase-set-history.t`: an unreadable subtask gives a `tree-unreadable`
    violation naming it;
  - `t/record-phase-sets.t`: it names the directory and exits non-zero.
- **TC-6.7 (AC4)** `t/taskcontextinference.t`:
  - a symlinked `a-task-plan.md` whose target says `In Progress` does not make
    `a-task-plan` the inferred step;
  - a FIFO named `b-requirements-plan.md` does not block, and returns within the
    test's alarm.
- **TC-6.8 (FR8, guard)**: the existing `t/taskpath.t`, `t/subtask-gate.t` and
  `t/taskcontextinference.t` cases pass unchanged. That covers record shapes, order,
  and the gate message on a valid tree.

### Step 7 — `_safe` fold
- **TC-7.1 (FR6, guard)**: `t/cwf-apply-artefacts.t` and
  `t/cwf-apply-artefacts-hooks.t` pass unchanged.

### Non-Functional Test Cases
- **Performance (NFR1, AC12)**: in `g-`, parent TC-P1's three commands under the
  289.1 and 289.2 `.cwf/`, median of 3 wall times each. No threshold; a noticeable
  slowdown is explained.
- **Security (NFR4)**:
  - the link, dot-named, swap, prefix-name, ESC and dangling-root cases above;
  - TC-5.6's name-free deny reason;
  - no fixture link points outside its temp directory.
- **Usability (NFR2)**: banner header, rule names and fix text by string match in
  TC-3.3 and TC-5.1. The S7 wording in TC-1.4.
- **Reliability (NFR5)**: the repository-unchanged assertions of TC-1.1 and TC-1.2,
  and TC-1.4's positive allow.

### Acceptance (in `g-`)
- **AC12**: parent TC-P1/TC-P2 at this branch's tip. It uses a scratch `git clone`
  under `<scratch>/task-289.2/ac10/` and `git checkout c4c8dea5 -- .cwf`. The output
  must be byte-identical under both `.cwf/` trees: `workflow-manager status` (text
  and `--format=json`), `cwf-manage validate --verbose`, and `task-context-inference`.
  Plus `prove -r t/`.

## Test Environment
### Setup Requirements
- `t/lib/CWFTest/Fixtures.pm`: `create_git_repo`, `create_task_dir`,
  `create_task_chain`, `write_file`, `mode_guard`, `permissions_enforced`,
  `run_cmd`.
- The swap shim `t/lib/CWFTestShim/DeleteSwap.pm` is loaded through `PERL5LIB` plus
  `PERL5OPT -M…`, appended, never replacing the settings' `-CDSLA`
  (`t/phase-set-consumers.t:21-77`).
- Hook runs feed a JSON payload on STDIN and set `CLAUDE_PROJECT_DIR` to the fixture
  repo. They never rely on Claude Code registration.
- The write-guard cases set `sandbox.planning-write-guard` in the fixture's
  `cwf-project.json`. It is `off` in this repository.
- Only TC-3.6 reads the live tree, and it writes nothing.

### Automation
- `prove -r t/`, bare, at every commit.
- `cwf-manage validate` after every commit; the TC-4.1 row then guards later commits.

## Decomposition Check
Not triggered beyond `a-`: the cases map onto `d-`'s eight commits.

## Validation Criteria
- [ ] Every case above passes, and each non-guard case has its red run recorded in `f-`
- [ ] `prove -r t/` and `cwf-manage validate` green at every commit
- [ ] Permission cases ran, not skipped
- [ ] AC12 byte-identical, with timings recorded in `g-`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All cases pass (`g-testing-exec.md`). The fail-first cases found the root-resolution
security regression and the buffered integrity report.

## Lessons Learned
A comparison harness must check exit codes and output sizes first: the first AC12 run
passed vacuously because `/usr/bin/time` was missing.
