# Fix regressions from recent CwF updates - Testing Plan
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Fix regressions from recent CwF updates.

## Test Strategy
### Test Levels
- **Unit**: `t/tasklayout.t`, `t/seal.t`, `t/limit-decision-units.t` — helpers and the
  limit decision on throwaway git repos.
- **Integration**: `t/workflow-manager-control.t`, `t/checkpoint-commit-staging.t`,
  `t/exec-size.t`, `t/seal-closure.t`, `t/task-workflow-delete-merged.t`,
  `t/cwf-manage-section-refs-guard.t` — the helpers run as commands on fixture tasks.
- **Regression**: the whole suite, plus `cwf-manage validate` on this repository.
- **One-off checks at g-**: the two NFR5 text searches, recorded in g- with their output.

### Coverage Targets
- Each FR has at least one failing-first test (d- Step 2); each refusal path has a case.
- Existing closure, `verify` and v22-rounds tests pass unchanged (NFR4, AC3).

## Test Cases
### Functional Test Cases
- **TC-1 (FR1, agent close route)**
  - **Given**: a plan phase (b-) and an exec phase (f-) at the round limit, every finding
    flagged `applied`, nothing staged.
  - **When**: `control`, then `cwf-checkpoint-commit`, then the next phase's work commit
    and changeset.
  - **Then**: `control` prints the new agent-close line; the close succeeds with round
    records only; the next changeset contains the fixed paths and `note agent-closed`.
    (`t/seal-closure.t`, `t/workflow-manager-control.t`.)
- **TC-2 (FR1a, g- at the limit)**
  - **Given**: g- at the limit with (a) a non-security `applied` flag, (b) that fix
    withdrawn and flagged `declined`, (c) a security finding flagged `declined`.
  - **When**: `limit_decision`, `control`, `cwf-checkpoint-commit`.
  - **Then**: (a) owner `flags`, "…is flagged applied in g-; no later phase reviews the
    fix", close refused with the waive route; (b) `agent-close`; (c) refused, as today.
    With `closed_under_old_rule` (validate), (a) reads `agent-close`.
- **TC-3 (FR1a, owner waiver route)**
  - **Given**: TC-2 (a), then the owner's waiver seal.
  - **When**: `control` (phase In Progress), `cwf-checkpoint-commit`, `control`.
  - **Then**: no owner question after the waiver; the close succeeds; then `continue` /
    `Next phase:`.
- **TC-4 (FR2, exec size)**
  - **Given**: a task with f- review seals (one superseded), one with only a Review
    Anchor, one with neither, one whose seal walk fails.
  - **When**: `cwf-exec-size`.
  - **Then**: start/end from the passing walk's oldest/newest f- seal; the anchor path
    unchanged; "anchor missing"; "helper error" (exit 1 from `--measure`).
- **TC-5 (FR3, empty close)**
  - **Given**: a phase whose file already reads Finished, nothing to stage, gate passes.
  - **When**: `cwf-checkpoint-commit`.
  - **Then**: an empty commit with the checkpoint subject; `cwf-active-hours` shows the
    boundary. A second close → "is already closed by <sha7>", exit 4, nothing written
    (b-, a-, a squashed task's j-). Gate refusal cases (unresolved finding, non-terminal
    round, unsealed work, g- applied without waiver) still refuse.
- **TC-6 (FR5, phase ends chain)**
  - **Given**: each case in d- Step 2's `t/workflow-manager-control.t` list.
  - **When**: `control`.
  - **Then**: closed → `continue` / `Next phase:`; not closed → `continue` / "commit the
    phase"; j- or squashed j- → "Task complete" `ask-user`; every owner condition and a
    `phase_closed` failure → `ask-user`; a g- subject-only commit with no own seal, and a
    hand-made first commit before an unreviewed phase → never `Next phase:`.
- **TC-7 (D5/D7 helpers)**: `t/seal.t` and `t/tasklayout.t` cases in d- Step 2.
- **TC-8 (D7, delete guard)**: a "Task N: Complete retrospective notes" commit is listed
  as non-checkpoint by `task-workflow delete`.
- **TC-9 (FR4)**: no cutover symbol or key text remains in `.cwf/` or `t/` (grep); a
  config setting both keys still validates; the gate note is gone.
- **TC-10 (FR6)**: the five titles are absent from BACKLOG.md and present under Task 327
  in CHANGELOG.md.

### Non-Functional Test Cases
- **NFR2 (messages)**: every new or changed message in TC-1–TC-6 is read once at g- for
  plain English and a named object.
- **NFR3 (size)**: `cwf-exec-size` at g-; production lines added ≤ 80.
- **NFR4 (security)**: TC-2, TC-5's refusals and TC-6's owner-condition cases; existing
  `t/seal-closure.t`, `t/seal.t` verify cases unchanged.
- **NFR5 (one-off searches at g-)**:
  - FR1: every agent-close text named in d- Supporting Changes agrees with the glossary
    `flag` entry (grep for "round limit" in those files, each read).
  - FR5: the pause paragraph is in `.claude/rules/cwf-owner-questions.md` and nowhere else
    restates it; it says only the owner's own message lifts the pause.
- **D1 evidence**: `cwf-manage validate` on this repository after D1: no historical g-
  phase turns red.

## Test Environment
- Perl core only; throwaway git repos via the existing `t/lib` fixture helpers
  (`CWFTest::ValidateTree` and the seal fixtures).
- `prove -rQ -j16 t/` in the background; `cwf-manage validate` from the repo root.

## Validation Criteria
- [ ] TC-1 to TC-10 pass
- [ ] Full suite and `cwf-manage validate` green
- [ ] NFR3 ≤ 80 lines
- [ ] Both NFR5 searches recorded in g-

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All TCs passed in g-.

## Lessons Learned
None.
