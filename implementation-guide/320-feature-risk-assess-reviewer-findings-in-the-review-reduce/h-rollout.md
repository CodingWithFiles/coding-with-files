# Risk-assess reviewer findings in the review reduce - Rollout
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: 361187569a9ff3d9cf28d2260df6e5470cd4eb94

## Goal
Define deployment strategy and rollout plan for Risk-assess reviewer findings in the review reduce.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main (the owner's act).
- **Rationale**: nothing here is a runtime service. The rule rewrite in `plan-review.md`, the
  glossary entries, the five skills' `applied` wording and the helper's weight warning change
  together. The helper only warns, so no reduce that passed before is refused after.
- **Rollback Plan**: revert the squash commit. Author Response lines written in the new form
  read as ordinary prose to the old rule; no record format changed.

### Pre-Deployment Checklist
- [x] Code review: f- three rounds (round 3 clean on all six lenses); g- three rounds, each a
  best-practice correction of the skip count, recorded in g-
- [x] `prove -rQ -j16 t/` green: 193 files, 4159 tests, 0 failed, 7 environment skips
  outside this task's tests
- [x] TC-8 owner re-weigh of Task 318's findings in a fresh session: no security finding
  declined or down-weighted; one line per resolution
- [x] Hashes refreshed; `cwf-manage validate` OK
- [x] Owner skill edit applied and committed in g-

## Rollout Plan
### Stage 1: This repository
- **Scope**: live on the task branch; a new session loads the changed skills (skills are
  session-cached).
- **Success Metrics**: the next reviewed phase's Author Response lines carry
  `important|minor` and the helper prints no weight warning.

### Stage 2: Other CwF installs
- **Scope**: each install picks this up with `cwf-manage update` and a new session. No
  settings merge is needed.
- **Success Metrics**: no install reports a refusal from `cwf-record-finding-resolution`
  that it did not get before.

### Stage 3: Full use
- **Scope**: every plan and changeset reduce weighs findings by "Weighing a finding".
- **Monitoring**: see below.

## Monitoring
### Key Metrics
- **Weight warnings** from `cwf-record-finding-resolution`: a recurring one means the line
  form is unclear in the rule, not that the agent is careless.
- **Declines of important findings**: read the comparison on their lines at the next
  retrospective; a decline whose cost is not sized is the failure this task targets.

### Alerting
- A security finding declined or down-weighted without the owner: treat as a defect in the
  rule; the helper's existing security refusal still stands.

## Rollback Plan
### Triggers
- The new weighing lets a real defect through that the old rule would have fixed (revert).
- The warning fires on well-formed lines (fix forward: it never blocks).

### Procedure
1. **Immediate**: keep recording flags; the warning does not block.
2. **Rollback**: revert the squash commit; `cwf-manage update` in other installs.
3. **Analysis**: compare the declined finding's Author Response line with the defect.

## Success Criteria
- [x] Merge prepared on the task branch; the merge itself is the owner's act
- [ ] Other installs updated (after the owner releases)
- [x] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Rollout prepared: one squash commit for the owner to merge. Other installs follow on
update and a new session; nothing needs a settings merge.

## Lessons Learned
None.
