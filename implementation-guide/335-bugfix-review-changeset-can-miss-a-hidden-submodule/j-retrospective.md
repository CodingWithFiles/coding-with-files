# Review changeset can miss a hidden submodule - Retrospective
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-23

## Executive Summary
- **Duration**: 1.1 active hours, estimated 1.4
- **Scope**: the backlog entry, and one gap found next to it: a newer git leaves the same submodules out
  when staging.
- **Outcome**: no ignore setting hides a submodule's change from a review round, the closure gate, the
  commit hook, a seal or the squash. Where git itself leaves one out, CwF stops and names it.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 335` on 2026-12-23, with j- still open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.3 | 0.2 | -0.1 |
| c Design | 0.2 | 0.2 | 0.0 |
| d Implementation plan | 0.2 | 0.1 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.3 | 0.4 | +0.1 |
| g Testing | 0.1 | 0.1 | 0.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.1 | 0.0 | open |
| Unattributed | – | 0.0 | – |
| Total | 1.4 | 1.1 | -0.3 |

- **Variance**: close; the estimate came from Task 332's measured hours for the same fix elsewhere.

### Scope Changes
- **Additions**:
  - A check after staging, for a git that leaves a submodule out (FR5).
  - `git status` in task deletion, the squash guard, the format migration and `cwf-manage update`.
- **Removals**: none
- **Impact**: most of the production lines over the goal are the staging check

### Quality Metrics
- **Test Coverage**: every answer in every place a setting can live. 198 files, 3,999 tests.
- **Defect Rate**: one important defect and one real minor one found in review (f-, round 1); none in testing.
- **Performance**: no target; one more git call per `cwf-seal work` and per v2.1 round.

### Overrides
- **Size**: net 57 production lines against the goal of 40. Correct over Simple: the staging check.
- **Declined** (f-, round 1): one minor finding, raised by two reviewers. `Seal.pm` now has three short loops
  that read `git diff --raw`; sharing one would edit two working gate functions to save a few lines.

No waivers. **Agent close**: b- and c- closed at their round limit with four fixes and one that their own rounds
had not reviewed. The next phase's first round covered each.

## What Went Well
- The tests ran on the old code first and showed the defect through CwF's own helpers, which the backlog entry
  had only inferred.
- One rule in the function every git call already uses fixed most of the calls at once.
- Taking out each part in turn showed that every part has a test that needs it.

## What Could Be Improved
- c- stated what git skips when staging more narrowly than git's source does, and the code followed it. The
  security reviewer read the source again and found the difference.
- When f- renamed a function, c- was corrected in one place out of five. That cost a review round.

## Key Learnings
### Technical Insights
- `git diff`, `git status` and `git add` each treat an ignored submodule differently, and by version.
- With `:(top)` in a path given to git, `./x` and absolute paths match nothing, without an error.
- A shell background job ignores SIGINT, and so do the tests it starts.

### Process Learnings
- After a rename, search the task's own phase files as well as the code.

### Risk Mitigation Strategies
- Expected answers were measured on a repository with no setting, so none was written by hand.

## Recommendations
### Process Improvements
- When a design rests on another program's source, quote the condition from it and do not paraphrase it.

### Future Work
- "The interrupted-round test fails when the suite is a shell background job" (backlog, Low)
- The staging check has run only against a stand-in for the newer git. Run `t/hidden-submodule.t` there when
  such a git is at hand.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-23
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, results and review reports: this directory
- Per-phase commits: `bugfix/335-review-changeset-can-miss-a-hidden-submodule-checkpoints`
