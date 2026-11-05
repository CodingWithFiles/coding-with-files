# agent-scope bounds only cwf subagents - Retrospective
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-05
- **Review Anchor**: 560f3df34eaa4dc7fe5f99ee86047250d60db22f

## Executive Summary
- **Duration**: 0.8 h active against 2.3 h estimated.
- **Scope**: As planned, plus one widening: the `cwf-` prefix matches in any case.
- **Outcome**: agent-scope bounds only CwF's own subagents. Other subagents abstain until
  per-agent scoping (slug-directory BACKLOG entry) restores them. Release unblocked.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 297` on 2026-10-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.1 | −0.1 |
| b Requirements | 0.3 | 0.1 | −0.2 |
| c Design | 0.3 | 0.1 | −0.2 |
| d Implementation plan | 0.3 | 0.1 | −0.2 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 0.5 | 0.2 | −0.3 |
| g Testing | 0.3 | 0.2 | −0.1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.3 | 0.8 | −1.5 |

- **Variance**: Under across every phase. The change was a one-predicate swap plus doc
  and test sweeps; estimates carried review-round overhead that did not materialise.

### Scope Changes
- **Additions**:
  - Case-insensitive prefix (`/aai`), from the f- robustness finding: `agent_type` is the
    dispatch string verbatim, so `CWF-…` would otherwise escape the bound.
  - FR3 dispatch-equality test also extracts the JSON `"subagent_type"` form.
- **Removals**: none. Unhashed `cwf-*.md` outside the roster and the load-failure deny
  were considered and left as is.
- **Impact**: none on timeline.

### Quality Metrics
- **Test Coverage**: every AC mapped to a TC; three red checks observed.
- **Defect Rate**: one pre-merge defect (case variant), caught by review.
- **Performance**: n/a.

## Code Review
No `code review:` disposition lines; every exec changeset was reviewed in full.

## What Went Well
- Narrowing in the safe direction made every review finding cheap to accept.
- The FR3 tests read the verified roster, so the "no CwF agent can dispatch" invariant the
  stopgap depends on cannot drift silently.

## What Could Be Improved
- The case-folding gap should have been caught at design, not f-.
- The deviation from the regex shown to the owner was only surfaced at the hand-off.

## Key Learnings
### Technical Insights
- Name-based gates need the question "which spellings resolve to the same agent?".
### Process Learnings
- A deviation from something the owner approved should be flagged when made, not batched.
### Risk Mitigation Strategies
- Recording the obligation (restore non-CwF bounding) in the BACKLOG entry the follow-up
  must close keeps the stopgap from becoming permanent.

## Recommendations
### Process Improvements
- None new.
### Tool and Technique Recommendations
- None new.
### Future Work
- Slug-directory / per-agent scoping (existing BACKLOG entry, amended): restore bounding
  of non-CwF subagents and remove or generalise the prefix gate.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-05
**Sign-off**: Claude Opus 5.5, for the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Task directory: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/`
- Checkpoint commits preserved on the task's checkpoints branch.
