# Normalise paths when preserving review reports - Rollout
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 52135f0d2982d13cec2440ec23d612c5f8d3fb8a

## Goal
Ship path normalisation of preserved review reports to main as one squash.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main.
- **Rationale**: nothing here is a runtime service. The hand-back hook and
  `review-report-preserve` use the rewrite from the next round they preserve; reports
  already committed are unchanged.
- **Rollback Plan**: revert the squash commit. No file format depends on it: a
  normalised report verifies the same way as a raw one.

### Pre-Deployment Checklist
- [x] Code review: f- three rounds, waived by the owner at the round limit; g- one
  round, its one finding applied
- [x] `prove -rQ t/` green (183 files, 3850 tests)
- [x] Security: f- round 3 and g- security lenses clean
- [x] Docs updated (glossary, `plan-review.md`, `security-review.md`); hashes refreshed;
  `cwf-manage validate` OK
- [x] No new helper, so no settings merge is needed

## Rollout Plan
- **This repo**: in effect once merged; the first round preserved after it is the check.
- **Installed projects**: on their next CwF upgrade. Hosts whose home or scratch cannot
  be resolved now refuse `location-undetermined` instead of writing raw paths.

## Monitoring
- After each round, grep the new preserved reports for the home, repo and scratch paths.
- Watch for `location-undetermined` and `copy-not-normalised` refusals, and for an
  `internal-error` from an unsettled rewrite, which would be a defect.

## Rollback Plan
### Triggers
- A preserved report that still holds a private path, or a refusal on a sound host.
### Procedure
1. Revert the squash commit on main.
2. Record the cause in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ships as one squash. No owner step.

## Lessons Learned
None.
