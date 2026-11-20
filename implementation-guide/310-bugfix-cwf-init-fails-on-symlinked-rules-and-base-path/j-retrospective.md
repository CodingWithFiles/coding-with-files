# cwf-init fails on symlinked rules and base-path - Retrospective
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-20
- **Review Anchor**: d255f8dfbbb109995b332cc23d1fd827f18061fb

## Executive Summary
- **Duration**: 1.9 active hours against a 2.9 h estimate.
- **Scope**: Both fresh-install defects were fixed as planned:
  - the rules-bundle SHA check now passes on a symlinked `.claude/rules/`;
  - the `.gitattributes` entry is written when `base-path` is absent.

  g- also widened scope: `cwf-apply-artefacts` now validates every manifest path,
  `container` and marker at load. The `container` gap was older than this task.
- **Outcome**: Success. A fresh `/cwf-init` completes. The full suite passes (178
  files, 3743 tests), and the new tests fail against the pre-fix base `aa981283`.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 310` on 2026-11-20 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.3 | 0.4 | +0.1 |
| c Design | 0.3 | 0.3 | 0.0 |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.3 | 0.0 | -0.3 |
| f Implementation | 0.7 | 0.5 | -0.2 |
| g Testing | 0.5 | 0.5 | 0.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.9 | 1.9 (j open) | -1.0 |

- **Variance**: The total came in under the estimate. Most of the time went on review
  rounds (b, c, f and g each reached the round limit), not on writing code. The 0.0
  figures for a and e mean the work fell below the tool's resolution, not that none was
  done.

### Scope Changes
- **Additions**:
  - g- round 1 moved the printable-ASCII check into the load-time validator, so it now
    covers every strategy. Tests TC-B3u and TC-B3v.
  - g- round 2 found the embedded-block `container` path traversal and raw markers,
    which predate this task. The owner chose to fix it now: `container` is held to the
    dest allowlist and markers to printable ASCII. Tests TC-B3w and TC-B3x.
- **Removals**: None.
- **Impact**: About 0.2 h and one extra review round. A write outside the repo is closed.

### Quality Metrics
- **Test Coverage**: Every refusal cause and every base-path outcome has its own case
  (TC-B3a–x, TC-G1–G7). `t/cwf-apply-artefacts.t` has 70 tests.
- **Defect Rate**: The review rounds found no defects in the fix itself. Their findings
  were hardening and one gap that predates the task.
- **Performance**: n/a.

## Code Review Record
Copied from the status walk. Nothing is left out.
- **b**: AGENT-CLOSED at round `25363cc88cf2-1794990000`. Six fixes there, including
  security-1, were not reviewed in b-. The c- rounds re-reviewed the plan that carried
  them. The owner chose RE-REVIEW of round `1ff10e8cdf7d-1794948695`; that record is
  now superseded.
- **c**: AGENT-CLOSED at round `843e6961d884-1795020199`. Three fixes there, including
  security-1, were not reviewed in c-. d- reviewed the plan built on them. The owner
  chose RE-REVIEW of round `7c065d27a6a8-1794990656`.
- **f**: the owner WAIVED round `e7f8d4251dc2-1795090560`. An earlier re-review record
  is superseded. g- reviewed the whole changeset again, so that waiver still looks right.
- **g**: the owner WAIVED round `2f9e303d56e1-1795185979`. That round had no findings
  from security or best-practice. Nothing follows g-, but the fix the waiver covers was
  the code reviewed in that round, so the judgement holds.
- No round reports `flags: absent`, `unverified` or `raised`.

## What Went Well
- The FR6 baseline proof: running the new tests against the pre-fix base in a worktree
  that was removed afterwards showed they catch the defect.
- The changeset security review found a real path traversal that predated the task.

## What Could Be Improved
- Four phases ran to the round limit. Each needed the owner's waive or re-review, and
  each gave rounds the owner had to answer.
- `workflow-manager control` kept printing `ask-user` after the owner's waive, in both
  f- and g-. The commit helper accepted the commit, so the output was misleading but
  did not block.

## Key Learnings
### Technical Insights
- Every manifest field that becomes a path or a message has to be validated at load.
  Before this task `container` reached the filesystem with no check.
- Comparing hashes through a symlinked directory needs the resolved file, not the link.

### Process Learnings
- When a review finding predates the task, it goes to the owner as a fix-now or
  backlog choice. Here fix-now cost one extra round.

### Risk Mitigation Strategies
- An installed (symlinked) layout in the tests caught what this repo's own checkout
  layout hid.

## Recommendations
### Process Improvements
- Fix the `control` ask-user-after-waive behaviour (backlog item "control keeps
  answering ask-user after the owner re-reviews a raised flag"; this task adds the
  waive case to it).

### Tool and Technique Recommendations
- Test install code against a symlinked layout as well as this repo's checkout.

### Future Work
- The `control` item above.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-20
**Sign-off**: The maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `changeset-reviews/` and the
  plan-review directories.
- Checkpoint commits on `bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path-checkpoints`.
