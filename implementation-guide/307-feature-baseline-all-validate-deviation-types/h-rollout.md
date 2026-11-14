# Baseline all validate deviation types - Rollout
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: bdd6fa00f66c39c2f77bd936cb08a8a9d1599837

## Goal
Define deployment strategy and rollout plan for Baseline all validate deviation types.

## Deployment Strategy
### Release Type
- **Strategy**: git. The owner merges 307 to main after its retrospective. No service is
  deployed.
- **Rationale**: the change is in `cwf-manage validate`, `update-phase-baseline`, the
  validators, `PhaseBaseline.pm`, the review floor and their docs. Existing store entries
  still apply (TC-10), so no store needs migrating. A new kind prints in full until the
  owner runs `update-phase-baseline`.
- **Rollback Plan**: revert the squash commit on main. The pre-307 code has not been
  tested against a store holding the new kinds; whatever it does with them, it shows the
  items rather than hiding them, or it refuses the store. The owner commit `a171ad99`
  can be reverted with it if needed.

### Pre-Deployment Checklist
- [x] Code review: f- closed at round 4 (owner re-review) with an agent close; g- clean
- [x] All tests passing: `prove -rQ t/` 175 files, 3652 tests PASS (g-)
- [x] `cwf-manage validate` OK; `BASELINE - 33 item(s) baselined`; no sha256 or
  permission drift
- [x] Security: no open security finding; f- round 3 closed the `..`-after-symlink
  citation escape
- [x] Docs updated: glossary, `hash-updates.md`, `security-review.md`, `COMMANDS.md`,
  `cwf-manage` help; hashes refreshed
- [x] Owner acceptance (AC11): store updated in a terminal and committed (`a171ad99`)

## Rollout Plan
### Phase 1: This repository
- **Scope**: every `cwf-manage validate` run after the merge.
- **Success Metrics**: a plain run prints one BASELINE summary line; a new deviation
  still prints in full; `--verbose-baseline` lists each covered item.

### Phase 2: Sibling CwF installs
- **Scope**: on the next release. Each install's owner runs `update-phase-baseline` in a
  terminal to cover its accepted items; until then they print in full, as now.

## Monitoring
### Key Metrics
- The validate output length on this repository against the pre-307 run.
- Any `BASELINE - … not applied` or stale-entry line in later tasks.

### Alerting
- None automated. A sha256 violation is never baselinable and still stops the run.

## Rollback Plan
### Triggers
- A deviation hidden that the owner did not baseline.
- A sha256 or permission violation absorbed by the baseline.
- A citation outside the repository baselined.

### Procedure
1. Revert the squash commit on main.
2. Re-run `cwf-manage validate` and compare with the pre-307 output.
3. Record the cause in BACKLOG.md.

## Success Criteria
- [x] Merge-ready: tests and validate green
- [ ] Owner merges to main
- [ ] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Merge-ready; the owner merges.

## Lessons Learned
None.
