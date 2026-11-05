# Shared review rounds for every reviewed phase - Rollout
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.2
- **Review Anchor**: d6280a17755f982608c636f383ff1b2939ff99ce

## Goal
Define deployment strategy and rollout plan for Shared review rounds for every reviewed phase.

## Deployment Strategy
### Release Type
- **Strategy**: git. The owner fast-forwards 302.6 into 302's branch; 302 reaches main
  with its own retrospective. No service is deployed.
- **Rationale**: v2.2 is opt-in by format. The pool now writes `Template Version: 2.2`,
  so only tasks created after the merge are v2.2 (a subtask takes its top-level task's
  version, D10). Every v2.1 tree keeps the v2.1 path, with the D13 deprecation notice on
  stderr, until it is migrated.
- **Rollback Plan**: revert the squash commit. v2.1 trees are untouched by this task, and
  no tree in this repository is migrated here.

### Pre-Deployment Checklist
- [x] Code review: ten f- rounds, one g- round; dispositions in f-, g-
- [x] All tests passing: `prove -rQ t/` 164 files, 3441 tests (g-)
- [x] Security review: no open security finding (f- round 10, g- round 1)
- [x] Performance: NFR1 producer run 608 ms (g-)
- [x] Documentation: skills, agents, `.cwf/docs/` and the migration's usage updated (f-)
- [x] Migration dry run over this repository: TC-12 (g-)
- [ ] Archive ref `refs/archive/302.6-chore` removed: i- (TC-9)

## Rollout Plan
### Phase 1: This repository's new tasks
- **Scope**: tasks created on or after the merge (v2.2 from the pool)
- **Success Metrics**: `validate` OK; fix rounds review only the fixes; the round limit
  stops a round past the limit

### Phase 2: Migration of existing trees (Task 303)
- **Scope**: this repository's 275 v2.1 trees, run by Task 303
- **Owner decision first**: 78 trees are held by the v2.1 closure gate (g- TC-12):
  exclude them, or let a reason resolve a closure refusal on an already-committed
  Finished phase
- **Success Metrics**: migration exits 0; `validate` reports no provenance violation

### Phase 3: Other CwF installs
- **Scope**: each install upgrades and runs the migration as its own upgrade step
- **Monitoring**: the deprecation notice on v2.1 runs, and the migration's held-tree report

## Monitoring
- `cwf-manage validate`: `PhaseSetHistory` provenance (`modified-after-migration`,
  `not-committed`, `git-failed`)
- The migration's report: written / held per tree, with the open items listed

## Rollback Plan
### Triggers
- A v2.1 task behaves differently after the merge (FR7)
- `validate` reports a provenance violation on an unmigrated tree
- A v2.2 round grants closure that a v2.1 round would refuse

### Procedure
1. Stop new v2.2 tasks: revert the squash commit on 302's branch (or main).
2. A migrated repository goes back with `git revert` of the migration's two commits
   (mechanical, then judgement).
3. Record the cause under BACKLOG.

## Success Criteria
- [ ] 302.6 merged into 302 (owner)
- [x] No v2.1 behaviour changed (TC-7)
- [ ] Task 303 migration decision recorded (owner)
- [ ] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Nothing deployed in this phase: 302.6 ships by git. The migration has not run on this
repository (Task 303).

## Lessons Learned
None new.
