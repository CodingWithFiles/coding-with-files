# cwf-manage update upgrade fixes - Retrospective
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-27
- **Review Anchor**: d70fe20d81efe7c732ca77f6e8f6c7a658921014

## Executive Summary
- **Duration**: 2.0 active hours against 4.2 estimated (see Time and Effort).
- **Scope**: as planned: the clean-tree exemption and kept task stack, the owner-only
  laydown, a restore that spares kept files, and the steps left after an update (the code
  half of "Upgrade has no runbook"). Added: the trusted kept-path check before any release
  code runs, and its exit 5.
- **Outcome**: done. Ten planned cases plus one added in review pass; the full suite
  (183 files, 3827 tests) and `cwf-manage validate` are green.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 313.3` on 2026-11-27 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | -0.3 |
| b Requirements | 0.5 | 0.3 | -0.2 |
| c Design | 0.5 | 0.5 | 0.0 |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.3 | 0.0 | -0.3 |
| f Implementation | 1.5 | 0.9 | -0.6 |
| g Testing | 0.5 | 0.1 | -0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.2 | 2.0 | -2.2 |

- **Variance**: under in every phase. Active hours count interaction time, and most of
  the wall-clock went to background suite runs (about 10½ minutes each, eight of them)
  and reviewer agents, which the measure does not count.

### Scope Changes
- **Additions**:
  - The trusted kept-path check (c- D3b): `cwf-manage` refuses a release carrying a kept
    path, with exit 5, before the release's dry-run runs; `install.bash` repeats it.
  - The release lib dir is dropped from `@INC` while the steps print (f- review), so no
    module of the laid-down release runs in the trusted process.
  - Exit 5 after the tree changed is reported as an ordinary laydown failure (f- review).
- **Removals**: none. Three planned test shapes changed (no false-valued-exception
  injection, modes after the full install, a shell-free line runner), recorded in f-.
- **Impact**: more review rounds in f- (four, the owner choosing the fourth then waiving
  its review); no effect on the estimate.

### Quality Metrics
- **Test Coverage**: every AC1–AC9 maps to a passing case; one drift test checked by hand
  to fail when its source changes.
- **Defect Rate**: none found in g-; f- review found 39 issues across four rounds, all
  applied.
- **Performance**: not measured; the added work is a bounded walk of four directories.

### Overrides
- f- round 4: the owner waived the review of its fixes ("small follow-ons; g- security and
  best-practice reviewers see them"). g-'s two rounds then reviewed them: security clean,
  one best-practice finding applied.
- b-, c-, d-: each closed by the agent at the round limit with every finding applied; the
  fixes were reviewed by the next reviewed phase.

## What Went Well
- Pinning the kept set to the install manifest and the hook's plugin list, with drift
  tests, kept the code and its sources from diverging.
- The suite's no-shell rule forced a small shell-free runner for the printed lines, which
  also bounds what a printed line may contain.

## What Could Be Improved
- f- review rounds kept finding the same class twice: an escaping fix applied to one
  message and not its neighbours. Fixing the class at its choke point (one escape in the
  helper's top-level handler) closed it; the per-message fixes before it did not.
- A test added for a fix (the lib-dir guard) passed without the fix. Four reviewers caught
  it. Checking that a new test fails with the fix reverted would have saved a round.

## Key Learnings
### Technical Insights
- A guard keyed on a module-name prefix is not a guard on a directory: the release's lib
  dir preceded core paths, so any non-`CWF/` late load could come from it.
- `display()` maps its own output to itself, so escaping once in a top-level handler is
  safe alongside earlier escapes; escaping inside `die_msg` is not, because one message
  carries a deliberate newline.

### Process Learnings
- When a review finding names one instance of a class, fix the class and say so in the
  Author Response; the next round otherwise finds the sibling.
- Revert-and-run a new regression test before recording it as covering the fix.

### Risk Mitigation Strategies
- The trusted check running before release code meant a hostile release's own installer
  is never the only line of defence for kept files.

## Recommendations
### Process Improvements
- In exec review fixes, grep for the same pattern across the file before recording
  `applied`.

### Tool and Technique Recommendations
- Keep the shell-free printed-line runner (`CWFTest::Fixtures::run_printed_line`) as the
  way tests run commands the tools print for owners.

### Future Work
- `die_msg` does not escape; each caller must. A structured message (lines as a list,
  each escaped) would let it escape once without breaking deliberate line breaks. Not
  recorded as a backlog item: the remaining callers carry no data from a release.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-27
**Sign-off**: Claude Opus 5.5, with the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `changeset-reviews/`.
- Per-phase checkpoints on the task's checkpoints branch.
