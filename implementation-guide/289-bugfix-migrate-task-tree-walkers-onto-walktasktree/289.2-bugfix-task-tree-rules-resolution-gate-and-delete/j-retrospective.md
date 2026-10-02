# task tree rules, resolution, gate and delete - Retrospective
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-01
- **Review Anchor**: 48301e74794cd2ee6379ace4d6efc0d792ef7d73

## Executive Summary
- **Duration**: 1.6 active hours against a 7.3 h estimate (see Time and Effort).
- **Scope**: the parent's 289.2 scope (D1–D7), unwidened. One owner-approved move in:
  the inference fix, from 289.4 to 289.2 (recorded in the parent's `d-`).
- **Outcome**: all success criteria met.
  - `delete` refuses a task with anything beneath it, and a linked or unreadable
    target. A swap between check and removal keeps the directory (exit 2).
  - Every walk on a broken tree stops with exit 65 and the banner. Every hook traps
    it instead; the write guard denies with `tree:broken`.
  - The subtask gate no longer opens over a symlinked, unreadable or misnamed child.
  - AC12: output byte-identical to 289.1 on this repository's valid tree.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289.2` on 2026-10-01 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | −0.2 |
| b Requirements | 0.4 | 0.1 | −0.3 |
| c Design | 0.5 | 0.2 | −0.3 |
| d Implementation plan | 0.6 | 0.1 | −0.5 |
| e Testing plan | 0.4 | 0.0 | −0.4 |
| f Implementation | 4.0 | 1.0 | −3.0 |
| g Testing | 1.0 | 0.1 | −0.9 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 7.3 | 1.6 (j open) | −5.7 |

- **Variance**: about 4.5× under. The plans were thin because the parent's plans had
  already decided D1–D7, so a–e restated rather than designed. The estimate ratio
  matches Task 288 (5.75 h → 1.7 h) and 289.1 (1.3 h → 0.8 h): estimates in this
  series run 2–4× over measured active hours.

### Scope Changes
- **Additions**:
  - `CWF::TaskPath::reroot`: resolving the root (D5) broke three textual-prefix users
    (`ReportPreserve`, `record-phase-sets`, `PhaseSetHistory`). One was a security
    regression; all three now re-root.
  - `delete` checks the directory is gone after `remove_tree` (review finding: `safe`
    silently skipped a write-protected entry).
  - Blocker kind `hidden` (dot-named entries) in `delete`.
  - `0` and `10.0` are no longer canonical task numbers (D1 consequence).
- **Removals**: none. `_coalesce`'s now-unreachable branch was left in place and
  backlogged with the other dead code (`33ee7211`).
- **Impact**: none on the timeline; the regressions were found by planned tests.

### Quality Metrics
- **Test Coverage**: every AC (AC1–AC13) has a named case. 141 → 144 files,
  2874 → 2908 tests.
- **Defect Rate**: none found after g-. The f- review (five lenses) found real
  defects: the silent `safe` skip, the missing `PhaseSetHistory` re-root, and a
  `\s*` spanning lines. All were fixed in `95f3246a`.
- **Performance**: no slowdown. Inference went from 3.89 s to 1.73 s (one walk instead
  of a re-resolution per level).

## What Went Well
- **Commit isolation of the risky parts.** `delete` first, the check built (commit 3),
  postures (commit 4), then wired in its own commit (5). The live-tree guard passed
  before wiring, so the check never misfired on this repository.
- **Fail-first tests caught the real bugs**: the root resolution security regression
  (`t/report-preserve.t` TC-5), the buffered integrity report (TC-5.2), and the
  `exit $status != …` precedence bug.
- **AC12 rigour**: a scratch clone under both trees, compared byte for byte, and the
  vacuous first run discarded rather than reported.

## What Could Be Improved
- **The plan misstated a fact**: `d-` said the installed git hook copy lived outside
  git. It is tracked, so `validate` went red at commit 4 until the owner refreshed it
  in g-. One `git ls-files` in `d-` would have planned the owner step up front.
- **The first AC12 run passed vacuously**: `/usr/bin/time` is not installed, every
  command failed, and empty equalled empty. A comparison harness must check exit codes
  and output sizes before it compares.
- **Coverage lost**: duplicate numbers in *past* commits (history) are no longer
  tested, because the fixture that held them is now a broken tree.

## Key Learnings
### Technical Insights
- Resolving a path changes what textual-prefix checks see. Any consumer that
  compares a path against a textual root, or walks it for symlinks, must be found
  and re-rooted in the same change.
- An enforced invariant makes defensive code dead. Record it as it is found, not at
  the end.
- `remove_tree(safe => 1)` reports success while leaving entries behind. Check
  absence after the removal.

### Process Learnings
- When the parent's plans have already decided, the subtask's a–e are cheap. The
  estimate should reflect restating, not designing.
- An owner-only step found in f- is cheapest when stated as a blocker at once and
  run inside the task (it was, in g-).

### Risk Mitigation Strategies
- The "misfire locks the subtask out" risk was retired by the live-tree guard before
  wiring, as planned. It never triggered.

## Recommendations
### Process Improvements
- In `d-`, verify any "lives outside git" or "untracked" claim with `git ls-files`.
- Measurement harnesses (AC12 style) assert non-empty output and the expected exit
  codes before comparing.

### Tool and Technique Recommendations
- The shims (`DeleteSwap.pm`, `BrokenTreeAt.pm`) make race windows testable; reuse the
  pattern for other check-then-act paths.

### Future Work
- BACKLOG `33ee7211`: remove the code the invariant made unreachable.
- BACKLOG (this retrospective): restore test coverage of duplicate numbers in past
  commits for `PhaseSetHistory`.
- BACKLOG (this retrospective): decide whether `record_candidate` should skip every
  task under a symlinked task root.
- Retired: "A malformed subtask type makes the child invisible to the subtask gate"
  (a misnamed child is now a broken tree, and the gate stops).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-01
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-` to `e-` in this directory; reviews under `plan-reviews/` and
  `changeset-reviews/`.
- Implementation commits: `17b59afc` … `9c407a67`, review fixes `95f3246a`; checkpoints
  `c2d0e681` (f-), `48301e74` (g-), BACKLOG `33ee7211`.
- Test results: `g-testing-exec.md`.
