# Apply the FR8 review-round stopping rule - Retrospective
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-12
- **Review Anchor**: 418f961b6f5932f1193c36828507d234e3ace826

## Executive Summary
- **Duration**: 3.9 active hours against an 11 h estimate.
- **Scope**: as planned. At the round limit, the agent may close a phase whose findings
  are all minor and flagged. Security and designated findings, post-round changes and
  uncountable rounds still go to the owner.
- **Outcome**: the rule worked live. f- round 7 closed without an owner question. g-
  found and fixed one defect: the `note agent-closed` labels.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 305` on 2026-11-12 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | -0.5 |
| b Requirements | 1 | 0.4 | -0.6 |
| c Design | 1.5 | 0.5 | -1.0 |
| d Implementation plan | 1 | 0.4 | -0.6 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 4 | 2.1 | -1.9 |
| g Testing | 1 | 0.2 | -0.8 |
| h Rollout | 0.5 | 0.0 | -0.5 |
| i Maintenance | 0.5 | 0.0 | -0.5 |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 11 | 3.9 | -7.1 |

- **Variance**: every phase came in under its estimate. Active hours count the
  interactive time; the reviewer sub-agents run in the background, outside it.

### Scope Changes
- **Additions**: FR16, the ambivalence criterion for `raised`, which carries the owner's
  goal of fewer owner questions.
- **Removals**: below the limit, a backlogged security finding is still the agent's to
  settle. The owner kept this scope at b- (BACKLOG, Task 305 requirements review).
- **Impact**: none on the schedule.

### Quality Metrics
- **Test Coverage**: 14 of 20 cases pass in full, 4 in part, and TC-15 passed in i-.
  The partial sub-cases are listed in g-. The one security-relevant gap is an untested
  probe failure, which goes to the owner by construction.
- **Defect Rate**: one defect, found in g- (TC-9): the comma-joined labels were scrubbed
  to `?`.
- **Performance**: none required.

## Code review that did not happen (Step 6a)
- **b- WAIVED** round `0271e2c162bd-1794402757`. It superseded an earlier Re-review.
  The waiver still looks right: f- reviewed the code built from b-.
- **c- WAIVED** round `37a464b62140-1794410388`. All 12 findings were applied and
  security was clean, and the fixes fall in the d- window. Still right.
- **d- WAIVED** round `6320a36c1e5f-1794411949`. Three minor findings were applied, and
  security and robustness were clean. f- covered the code. Still right.
- **f- RE-REVIEW** at round `014aa7f73d4d-1794472026`. It superseded three earlier
  Re-reviews, so the owner chose Re-review four times in f-.
- **f- AGENT-CLOSED** at round `72a414c8e6c9-1794476532`: fixed unreviewed 0,
  dropped 1. The drop was best-practice-1, a comment above the wrong block in
  `security-review-changeset`. Its reason is in the report: moving the comment would
  change a hash-checked script after the round. g- reviewed that file again (the TC-9
  fix). The comment is still misplaced.
- No `flags: applied` or `raised` above zero on any latest round, and no unverified
  record.
- **The waivers are routine.** b-, c- and d- were each waived at round 3. That is the
  pattern this task targets. Under the new rule, b-, c- and d- would have needed owner
  questions only if a security or designated finding was open.

## What Went Well
- The rule ran on its own task. f- round 7 was an agent close with no owner question.
- One decision function, `limit_decision`, feeds all four readers (the gate, the status
  walk, `control` and `validate`). The agreement test then caught nothing that
  disagreed.
- The g- test pass found a real defect, which a two-line fix closed.

## What Could Be Improved
- f- took seven rounds and four owner Re-reviews. Most findings in the later rounds were
  about the previous round's fix, as Task 304 predicted.
- Seven planned cases had no test after f- and were added in g-. f- should write each
  e- case as it lands.
- The status walk's `flags:` line omits the dropped count, which only the
  `AGENT-CLOSED` line shows.

## Key Learnings
### Technical Insights
- A scrubbed field cannot carry a separator its own character class excludes. A list
  belongs in separate fields.
- Fixtures for a version-gated rule must set every phase file. A mixed set rightly reads
  as uncountable.

### Process Learnings
- Estimates in active hours run high for review-heavy tasks: the reviewers' time is not
  counted.

### Risk Mitigation Strategies
- Every route to the owner fails closed: a probe failure, a post-round change or an
  uncountable round all ask the owner.

## Recommendations
### Process Improvements
- Measure owner questions per task against the Task 304 baseline at the 2026-12-10 check
  (BACKLOG "Check the Task 305 round-limit inversion conditions").

### Tool and Technique Recommendations
- None.

### Future Work
- Show `dropped` on the status walk's `flags:` line (BACKLOG, added in this phase).
- Move the misplaced comment in `security-review-changeset` (best-practice-1, f- round
  7), folded into the same entry.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-12
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/305-apply-the-fr8-review-round-stopping-rule-checkpoints`
- Review reports: `changeset-reviews/` and `plan-reviews/` in this task directory
