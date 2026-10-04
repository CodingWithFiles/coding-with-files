# Install and upgrade release blockers - Retrospective
**Task**: 292 (bugfix)

## Task Reference
- **Tracker ID**: internal-292
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/292-install-and-upgrade-release-blockers
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-04
- **Review Anchor**: e6b45fe34fb04c5ed72618ddb0d0a0fd77553e9e

## Executive Summary
- **Duration**: 3.0 active hours against 8.5 estimated (see Time and Effort).
- **Scope**: the six install/upgrade items, all live at baseline, all fixed. Widened in
  review: a resumable update (preflight plus resume marker) and a tamper refusal that
  never offers a re-run.
- **Outcome**: success. Fresh installs pass their own `validate`; upgrades leave a
  consistent index, insert the CLAUDE.md block without a false conflict, explain the
  sandbox instead of failing with EBUSY, honour the base path, and stop reporting v2.1
  tasks as out of date.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 292` on 2026-10-04 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 0.75 | 0.1 | −0.65 |
| c Design | 1 | 0.2 | −0.8 |
| d Implementation plan | 0.75 | 0.7 | −0.05 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 3 | 1.6 | −1.4 |
| g Testing | 1.5 | 0.4 | −1.1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 8.5 | 3.0 | −5.5 |

- **Variance**: 65% under despite four f- passes and three g- passes. Active hours
  count interactive time only; the review agents' wall-clock does not appear. The
  estimate priced the install test harness as the main cost, and the existing
  harness absorbed most of that.

### Scope Changes
- **Additions**:
  - Resumable update (f- Pass 3): a preflight run before laydown, and a resume marker so
    a failed update re-runs from its upstream source. Driven by review.
  - Tamper refusal (f- Pass 4): an integrity failure during update now refuses, says not
    to re-run or start Claude Code, gives restore steps, and leaves no marker.
    `fix-security` exits 3 for sha256/existence and 1 otherwise. Driven by a blocking
    g- security finding.
- **Removals**: none. The BACKLOG `cwf_source` entry was removed, not narrowed (a re-run
  now takes the source from HEAD).
- **Impact**: two extra f- passes; the update path gained the most code.

### Quality Metrics
- **Test Coverage**: every D3–D6 outcome has a test; TC-16–27 added for the passes.
  Not tested: the TTY preflight branch, a real chmod failure inside `fix-security`, and
  the failed `git add -f -- .cwf/version` branch.
- **Defect Rate**: one blocking security defect found at g- (re-run offered after a
  tamper signal), fixed in f- Pass 4. None open.
- **Performance**: one `fix-security` sweep added to install; inspected, not timed.

## Code Review Coverage
No `code review:` WAIVED/DEFERRED/HALTED lines: every exec round was reviewed. The one
exception in kind is the g- Pass 3 security fix (the "do not start Claude Code" wording),
applied at g- and asserted by TC-26 but not put through a five-reviewer f- round.

## What Went Well
- Verifying each BACKLOG entry against code at the baseline before planning: item 3
  turned out narrower than written.
- Fail-first proof on exported older trees showed each new test bites.
- The g- security review caught the blocking defect after five f- reviewers passed it.

## What Could Be Improved
- The update path's failure states were found by review, one pass at a time, rather
  than enumerated in b-/c-.
- The exit-code contract between install.bash and `fix-security` was implicit until
  Pass 4.
- Fail-first exports first showed four unrelated failures; a control export of the
  fixed tree was needed to attribute them to archive file modes.

## Key Learnings
### Technical Insights
- An integrity failure mid-update is a tamper signal: a re-run would execute the
  laid-down tree. Classify a failure by what its retry would run.
- Child exit status needs one decoder (`child_status`); three hand-rolled `$?` checks had
  drifted.

### Process Learnings
- Estimation for bugfix batches on an existing harness is pessimistic.
- The testing-exec security lens is not redundant with f-'s five reviewers.

### Risk Mitigation Strategies
- The settings-atomicity risk was handled by detect-and-explain, not a non-atomic
  fallback.
- The bootstrap coupling risk (install calling `cwf-manage`) was handled by making a
  failure loud and distinguishing tamper from chmod.

## Recommendations
### Process Improvements
- For multi-step update/install work, list each child exit code and the resulting user
  outcome in d-.
- Pair every fail-first export with a control export of the fixed tree.

### Tool and Technique Recommendations
- Reuse `child_status` for any new child-process call in `cwf-manage`.

### Future Work
- Owner decision: retire `base-path` entirely (undecided).
- Owner decision: the held advisory findings (test-helper duplication, the `.claude`
  target-list copies, the untested `git add` branch).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-04
**Sign-off**: the maintainer, with Claude Code

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Task directory: `implementation-guide/292-bugfix-install-and-upgrade-release-blockers/`
- Review reports: `changeset-reviews/` under that directory
- Checkpoint commits: `checkpoints/292-…` branch
