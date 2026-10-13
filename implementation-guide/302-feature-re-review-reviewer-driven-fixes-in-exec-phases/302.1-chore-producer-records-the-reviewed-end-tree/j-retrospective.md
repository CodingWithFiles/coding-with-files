# Producer records the reviewed end tree - Retrospective
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-10
- **Review Anchor**: 4b28735a960956d10e1439dea1b6d5dccdea8bd4

## Executive Summary
- **Duration**: 2.4 active hours against 5.5 estimated.
- **Scope**: as planned (parent FR1–FR4, D-A, D-G). Additions: path batching (E2BIG), a
  fail-closed reset-spec guard, a `%GIT_Z_CALL_EXEMPT` update. No removals.
- **Outcome**: success. Every review round now builds, reviews and records the end tree E,
  emits `# window-record … end <E>`, and pins E under `refs/cwf/<task>/<run_key>`. 302.2 can
  consume it.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.1` on 2026-10-10 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | n/a | – | – |
| c Design | n/a | – | – |
| d Implementation plan | 0.5 | 1.0 | +0.5 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 3 | 1.1 | −1.9 |
| g Testing | 1 | 0.2 | −0.8 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 5.5 | 2.4 | −3.1 |

- **Variance**: d- ran over because of plan review. f- came in under despite three review rounds,
  because the tests in e- exposed both deviations early. g- was mostly re-running cases written in f-.

### Scope Changes
- **Additions**:
  - Untracked `add` and `check-attr` run in batches of 256 paths. Without this, a large untracked
    set hit E2BIG (robustness, round 2).
  - The reset-spec guard exits 1 when a rule pathspec is not an exclude spec (security and
    robustness, round 2). It cannot be reached from today's rule sources.
  - `%GIT_Z_CALL_EXEMPT` follows the changed body call, and the numstat exemption was dropped.
- **Removals**: none. Deferred work is under Future Work.
- **Impact**: about 40 lines of code; no change to the timeline.

### Quality Metrics
- **Test Coverage**: every parent § 302.1 case passes, and so does every addition in `d-`. The
  reset guard has no test (recorded in `f-` and `g-`).
- **Defect Rate**: the new tests found two defects during f-:
  - masking was applied to the wrong path set;
  - private-index mtime defeated git's racy-clean check.

  The review rounds found no correctness defects, only robustness, doc and style findings. None
  are known after release.
- **Performance**: about 1.2× the anchor version, under the 2× bar.

## What Went Well
- Writing the tests first paid off. TC-1.16 and TC-1.7 surfaced the two real defects, and neither
  one is visible from the diff.
- Hooks-off probe: running with the prefix removed showed both hooks fire. This proved TC "hooks"
  is not vacuous.
- Round 3 came back clean on security, improvements and robustness. The owner's "juice worth the
  squeeze" call closed f- after round 3 instead of a fourth round.

## What Could Be Improved
- Rounds 1–2 had all five lenses return `findings`. Most were doc/comment drift: POD, headers and
  exemption counts. A doc pass on the files a change touches, done before the first review, would
  have cut a round.
- The convention docs stated a count (the exemption counts) that drifts as code changes. Cut it.
- f-'s reset guard is untested because no rule source can trigger it. This is accepted, but it is
  a fail-closed path that nothing exercises.

## Key Learnings
### Technical Insights
- A private index copied from the live one must keep its whole-second mtime. A fresh mtime makes
  git treat same-second, same-size edits as clean.
- Masking has to run over what `add -u` stages, not over the anchor diff. A path committed after
  the anchor and then masked is absent from both ends.
- Argument-list limits apply to any path list that comes from the worktree. Batch it.

### Process Learnings
- After round 2, misalignment findings were mostly prose that restated code. Removing the
  restatement settles the finding for good; updating it only sets up the next drift.

### Risk Mitigation Strategies
- Risk 1 (the halt route between 302.1 and 302.2): the readers tolerate `end`. The halt test
  stayed green.
- Risk 2 (index corruption): the private index only, plus SIGINT/SIGTERM tests. No incidents.

## Recommendations
### Process Improvements
- Before the first exec review, grep the touched modules' POD and headers for the behaviour that
  changed.

### Tool and Technique Recommendations
- Use a scratch copy of the anchor version (`git archive <anchor>`) to compare performance
  between versions.

### Future Work
- Move the fourth `real_git` copy to `CWFTest::Fixtures` the next time that file is touched.
- The per-run disk cost of untracked files in keepalive refs belongs to the 302.5 sweep, which
  already owns it.

Both items are already owned by their places, so no new BACKLOG entry.

## Status
**Status**: Finished
**Next Action**: Merge into the parent branch (302)
**Blockers**: None identified
**Completion Date**: 2026-10-10
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Code: `4fd4c6d7`, `d7653f77`, `c56d73ab`, `f41ef613`, `1405dab0`, `b5833f25`.
- Review reports: `changeset-reviews/implementation-exec/` (three rounds).
