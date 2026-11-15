# Release prep for v2.0 - Testing Plan
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: b6bd0bd4fbd9f81413401d08a34cc685a0c16ff1

## Goal
Prove AC1–AC12 of `b-requirements-plan.md` with tests that are written first in each
d- step and kept in the suite. Record the three pre-change baselines that b- requires
to exist before any code changes: the detector verdicts that define "a v2.0 task"
(FR3), the tests that used v2.0 fixtures (NFR5, AC9), and the phase-set history values
(FR4, AC4).

## Test Strategy
### Test Levels
- **Unit**: TaskPath (`dir_is_v20`, `refuse_if_unsupported`, the refusal class),
  TaskLayout fallback, TaskStack, TaskContextInference, SubtaskGate,
  Validate::Workflow, PhaseBaseline, the settings-merge matchers.
- **Integration**: each helper run as a subprocess over a fixture repo: the
  single-task tier (exit 66, message on stderr), the sweeps (exit unchanged, task
  reported), the hooks (no deny), the dispatchers.
- **System**: `cwf-manage update` over a fixture install holding a v2.0 task (AC10);
  `cwf-manage validate` on this repo after the removal.
- **Acceptance**: the recorded searches and comparisons for AC1, AC2 and AC6–AC8,
  written to g-; AC12 as an owner step at g-.

### Test Coverage Targets
- Every AC has at least one automated test or one recorded check (table below).
- Every raise site and every skip site that d- names has a test over the v2.0
  fixture. Every print site has a hostile-dirname fixture.
- Regression: `prove -rQ t/` green after every d- step, as well as at g-.

## Baselines (recorded before code changes)
All three were taken from `b141fc40`. `git diff --stat b141fc40 HEAD -- .cwf t` is
empty at the time of recording, so HEAD's code is the baseline code. The detector was
run from `git archive b141fc40 .cwf`, not from the working tree.

### B1 — Detector verdicts (FR3's definition of "a v2.0 task")
Script: `baseline-detector.pl` in the task's scratch directory. It builds each fixture
and calls `CWF::TaskPath::detect_format`. "Header" means a `- **Template Version**:`
line under `## Task Reference`. v2.0 names: `a-plan.md`, `b-requirements.md`,
`c-design.md`, `d-implementation.md`. v2.1 names: `a-task-plan.md`,
`b-requirements-plan.md`, `c-design-plan.md`, `f-implementation-exec.md`.

| Fixture | Verdict at `b141fc40` |
|---|---|
| F1 v2.0 names, no headers | `'2.0'` |
| F2 v2.0 names, header 2.0 | `'2.0'` |
| F3 damaged v2.1 (no `a-`/`f-`), header 2.1 | `'2.1'` |
| F3b damaged v2.1 (no `a-`/`f-`), no headers | `'2.1'` |
| F4 both name sets, no headers | `'2.1'` |
| F5 empty directory | refused: `format-version-unknown` |
| F6 `plan.md` only | `'1.0'` |
| F7 v2.0 names, header 2.2 (disagrees) | refused: `format-version-mismatch` |
| F8 v2.0 names, mixed headers 2.0/2.1 | refused: `format-version-mixed` |
| F9 v2.2 complete | `'2.2'` |
| F10a mixed: v2.2 parent | `'2.2'` |
| F10b mixed: v2.0 child of a v2.2 parent | `'2.0'` |
| F11a mixed: v2.0 parent | `'2.0'` |
| F11b mixed: v2.2 child of a v2.0 parent | `'2.2'` |

So the v2.0 tasks are F1, F2, F10b and F11a, and no other fixture is. F7 and F8 keep
their refusals (FR3: the detector's own refusals take precedence). Under D3 they
resolve `'2.1'` in TaskLayout and pass `refuse_if_unsupported` (d- Step 3).

**Environment finding**: the v2.1 name set is read from the template pool. A detector
run without `.cwf/templates/` read F4 as `'2.0'`. Every fixture test must run where the
pool is present (the existing `t/` harness provides it); a test that copies only
`.cwf/lib` measures the wrong thing.

### B2 — Tests that used v2.0 fixtures at `b141fc40` (NFR5, AC9)
Search: `git grep -c -E` for the v2.0 names above, `e-testing.md`, `-v2.0`,
`VersionRouter`, `detect_version`, `'2.0'`, `"2.0"`, `migrate-v1-to-v2` and
`rollback-migration`, over `t/` at `b141fc40`. Hit counts in brackets.

`t/checkpoint-commit-staging.t` (1), `t/context-manager-version.t` (1),
`t/contextinheritance.t` (2), `t/data/status-aggregator-walker/golden.json` (4),
`t/inheritance-task-id.t` (3), `t/lib/CWFTest/Fixtures.pm` (2),
`t/migrate-v21-to-v22.t` (2), `t/phase-set-consumers.t` (6),
`t/phase-set-history.t` (12), `t/record-phase-sets.t` (1), `t/shell-paths.t` (1),
`t/status-aggregator-walker.t` (2), `t/task-reference-template-version.t` (2),
`t/task-state.t` (5), `t/tasklayout.t` (13), `t/taskpath.t` (4),
`t/validate-template-refs.t` (3), `t/versionrouter.t` (25),
`t/workflow-manager-control.t` (3), `t/workflowfiles-v20.t` (7),
`t/workflowfiles-v21.t` (1), `t/workflowfiles.t` (3).

This list, not d-'s floor, is AC9's authority. In f-, each hit is classified as one of:
re-fixtured to v2.1/v2.2; turned into a refusal assertion; kept unchanged because it
tests history (FR4) or detection (FR3); or removed because it tested removed code. The
classification is recorded in f-. The `t/phase-set-history.t` hits are kept unchanged
(B3).

### B3 — Phase-set history (FR4, AC4)
`prove -v t/phase-set-history.t` passes at baseline. These assertions over v2.0-carrier
commits are AC4's baseline, and each must pass unchanged after d- Step 6:

| Subtest (line) | Assertion | Baseline value |
|---|---|---|
| TC-13 `plan.md` → `a-plan.md` move (185–194) | `class_of(…, '6-bugfix-x')` | `agrees -` |
| TC-14 type-changed and carrier-changed (221–227) | `class_of(…, '13-bugfix-y')` | `differs carrier-changed` |
| TC-15 pre-Task-4 names (284–290) | `class_of(…, '14-bugfix-thing')` | `agrees -` |
| TC-16 per-task tokens (300–314) | `class_of(…, '31-feature-v20')` | `differs version-mismatch`, counted a violation |

## Test Cases
### Functional Test Cases
- **TC-1 (AC3a): the refusal over every B1 fixture.**
  - **Given**: each B1 fixture in a fixture repo.
  - **When**: `resolve_arg` names it; `refuse_if_unsupported` gets its full record and
    then its directory; `resolve_num`, `resolve_any` and `find_*` look it up.
  - **Then**: only F1, F2, F10b and F11a refuse: stderr message and exit 66 untrapped;
    under `$TRAP_BROKEN_TREE`, a die object that `is_unsupported_layout` accepts and
    `is_broken_tree` rejects. The lookups return `{format}` `'2.0'` and do not raise.
    An `enumerate_tasks` brief record and a `TaskLayout::resolve` hash make
    `refuse_if_unsupported` die (croak). F10a and F11b are unaffected by their mixed
    relative.
- **TC-2 (AC11): the message.**
  - **Given**: F1 under a hostile dirname (a control byte and an ANSI escape).
  - **When**: refused.
  - **Then**: one message, identical from every command, naming `v1.1.307`, both
    options (keep the task as history, or read it with `v1.1.307`) and `git rm -r`.
    It uses only glossary terms and plain English, and the dirname shows as
    `(withheld)`. It has no `BROKEN TASK TREE` banner and no exit 65.
- **TC-3 (AC3b): each single-task command over F1.**
  - **Given**: F1.
  - **When**: each of `context-manager hierarchy`, `context-manager inheritance`,
    `workflow-manager control`, `task-stack push`, `cwf-set-status`,
    `cwf-record-code-review-disposition`, `status-aggregator-v2.1 <num>`,
    `template-copier-v2.1`, and every acts-on-argument `resolve_num` caller in d-'s
    list (and in the Step 2 re-grep) is run on it.
  - **Then**: the message on stderr, exit 66, and F1's files byte-identical.
    `cwf-set-status` on a non-phase file still updates it.
- **TC-4 (AC3c): hooks.**
  - **Given**: F1 on top of `.cwf/task-stack`; separately, F1 as a sibling of a v2.2
    task in use.
  - **When**: each hook that resolves a task, and the `post-checkout` githook, runs.
  - **Then**: no deny; at most one notice. A write to the v2.2 task under `enforce` is
    allowed. A crown-jewel write with F1 on the stack is still denied. (The guard
    has no v2.0 rule: a write to F1's phase files is not tested as denied, c- D5
    owner decision.)
- **TC-5 (FR3 lookups): TaskStack, TaskContextInference, SubtaskGate.**
  - **Then**: `check` reports the stack corrupt with the shared message; `pop` works;
    `sync` on a v2.0 branch leaves an empty stack; creating a top-level task over a
    v2.0 top refuses as corrupt, not 66. Inference skips a v2.0 candidate. The gate
    is not blocked by a non-terminal v2.0 child, and prints a clamped notice.
- **TC-6 (FR3 mixed hierarchies).**
  - **Given**: F10 and F11.
  - **Then**: the F10b child is refused alone. Under F11, `context-inheritance-v2.1`
    exits 0, puts its notice on stderr, and its JSON marks the parent unsupported with
    a clamped label.
- **TC-7 (FR3 sweeps).**
  - **Given**: a tree holding F1 (top-level), F10b (nested) and v2.2 tasks.
  - **When**: `status-aggregator-v2.1` (text and JSON), `cwf-manage validate`, the
    `migrate-v2.1-to-v2.2` listing and `record-phase-sets` run over it.
  - **Then**: each v2.0 task is reported as unsupported under a clamped label; the
    others are processed; the exit is as without them; the JSON is well-formed, with
    no `workflow_files` and no share of a parent's progress. `validate` says
    "reported, not a violation" and the item can be baselined. A pool-read failure
    does not zero the count. A subtask format refusal goes to `@UNDETECTED`.
    `record-phase-sets` writes nothing into a v2.0 task.
- **TC-8 (D3): the TaskLayout fallback.**
  - **Then**: F5 and F6 → `'2.1'`; F3/F3b → `'2.1'`; F1 → `'2.0'`; F4 → `'2.1'`;
    F7 and F8 → `'2.1'` without dying; a `BrokenTree` or unknown error propagates.
- **TC-9 (AC4)**: the B3 assertions pass unchanged after d- Step 6.
- **TC-10 (AC5): settings prune.**
  - **Given**: settings with both `-v2.0` `Bash(…:*)` grants; without them; an adopter
    entry naming the same path in another shape; the live `--halt` scoped grant; one
    hostile entry (a control byte in the name) in each of the three shapes: hook
    command, hook allow and helper grant.
  - **Then**: both grants are removed and each is reported on its own line; nothing is
    reported when they are absent; the adopter entry and `--halt` grant are kept; the
    hostile entries are neither matched nor printed; no hook-only count line.
- **TC-11: the kept router (c- D5 pass 2).**
  - **Given**: `CWF::VersionRouter` with its routable set narrowed to `2.1`.
  - **When**: `detect_version` is given a record with `format => '2.0'` (the
    imported `resolve_num_first` overridden locally, since a real v2.0 fixture is
    refused first); the two dispatchers run with an argument and with empty argv.
  - **Then**: `detect_version` returns `v2.1`, and the test fails against the
    unnarrowed `/\A2\.[01]\z/`; both dispatchers run `-v2.1` with no shell. A named
    v2.0 task through either dispatcher exits 66 with the message, asserted once, in
    `t/inheritance-task-id.t` TC-2. `t/versionrouter.t` is re-fixtured, not removed
    (its B2 hits classify as re-fixtured or removed-with-the-v2.0-route).
- **TC-12 (AC10).** `cwf-manage update` on a fixture install holding F1 exits 0, and
  F1's files are byte-identical (compared by sha256 before and after).

### Non-Functional Test Cases
- **Security**: TC-2 and the hostile-dirname fixture at every print site (TC-5 to
  TC-7); TC-10's hostile entries; `cwf-manage validate` clean after the hash manifest
  update. A sha256 violation is surfaced, never smoothed.
- **Usability (NFR2)**: TC-2.
- **Reliability (NFR5)**: TC-12; AC9 against B2.
- **Performance (NFR1)**: none; the change removes work.

## Recorded checks (g-)
| AC | Check |
|---|---|
| AC1, AC2 | `design-alignment.md` §3 removal audit per name on the c- list (repo grep, templates/symlinks, validate, output artefacts) |
| AC6 | FR6 search of the listed docs for `v2.1`, `2.1`, `v2.0`, `a-plan.md` and "deprecated"; each hit's disposition |
| AC7 | FR7 search for "task tree", "trees" and "workflow step"; each hit's disposition |
| AC8 | FR8 name extraction against `cwf-manage help`, the `.cwf/scripts/` listing, the `CWF-PROJECT-SPEC.md` keys and the per-type symlink sets; no unmatched entry |
| AC9 | every B2 hit classified in f- |
| AC12 | owner runs `git rev-parse 'v1.1.307^{commit}'` and it equals `b141fc40…` |

## Test Environment
### Setup Requirements
- Fixture repos built by the existing `t/` helpers (`t/lib/CWFTest/`), with the
  template pool present (B1 environment finding).
- Fixtures F1–F11 as in B1, plus hostile-dirname variants.
- A fixture install for TC-12, as the existing `t/cwf-manage-update*.t` builds.

### Automation
- `prove -rQ t/` (run in the background at g-), per step and at g-.
- `cwf-manage validate` at the end of d- Step 6 and at g-.

## Validation Criteria
- [ ] B1–B3 recorded before any code change (this file)
- [ ] TC-1 to TC-12 passing
- [ ] Every B2 hit classified in f- (AC9)
- [ ] Recorded checks written to g- (AC1, AC2, AC6–AC8)
- [ ] AC12 run by the owner at g-
- [ ] `prove -rQ t/` and `cwf-manage validate` green

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
- A detector baseline taken without the template pool is wrong (B1 environment
  finding).
