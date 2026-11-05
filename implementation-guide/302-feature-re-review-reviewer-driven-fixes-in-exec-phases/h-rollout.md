# Re-review reviewer-driven fixes in exec phases - Rollout
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.2
- **Review Anchor**: b49d5e406fca5d332e966f633318801d00479c0d

## Goal
Define deployment strategy and rollout plan for Re-review reviewer-driven fixes in exec phases.

## Deployment Strategy
### Release Type
- **Strategy**: git. 302.1–302.6 are already fast-forwarded into this branch; the owner
  merges 302 to main after its retrospective. No service is deployed.
- **Rationale**: two populations, two paths.
  - v2.1 tasks (every tree in this repository today) get 302.1–302.5 at once: the
    reviewed end is recorded, fix rounds review only the fixes, and closure refuses
    content after the last round. The two-round rule stays (owner, 302.6 `c-`).
  - v2.2 tasks (created after the merge) get 302.6: shared rounds for b/c/d/f/g and a
    configurable round limit, default 3. v2.1 runs print the deprecation notice.
- **Rollback Plan**: revert the squash commit on main.

### Pre-Deployment Checklist
- [x] Code review: each subtask's f-/g- rounds; parent f- waived over cap (integration
  only), parent g- three rounds, last clean
- [x] All tests passing: `prove -rQ t/` 164 files, 3441 tests (g-)
- [x] Security review: no open security finding (g- round 3)
- [x] Every FR traced to a passing case (g- TC-P.2)
- [x] AC3 live on the merged tree: closure refused a post-round edit (g- TC-P.1)
- [x] Documentation: skills, agents and `.cwf/docs/` updated in the subtasks
- [ ] Archive ref `refs/archive/302.6-chore` removed: i-

## Rollout Plan
### Phase 1: This repository, v2.1 rules
- **Scope**: every task opened or resumed after the merge
- **Success Metrics**: `validate` OK; a fix round's window starts at the last round's
  end; closure refuses post-round edits; no third round without the owner

### Phase 2: v2.2 tasks and the migration (Task 303)
- **Scope**: new tasks from the pool; the 275 v2.1 trees, migrated by Task 303
- **Owner decision first**: the 78 trees held by the v2.1 closure gate (302.6 g- TC-12)
- **Success Metrics**: migration exits 0; `validate` reports no provenance violation

### Phase 3: Other CwF installs
- **Scope**: each install upgrades, then runs the migration as its own upgrade step
- **Monitoring**: the deprecation notice and the migration's held-tree report

## Monitoring
- `cwf-manage validate` (provenance, hashes, permissions)
- Closure refusals (`post-round-change`) and owner-choice stops in task sessions
- The retrospective's code-review line per phase (waivers, deferrals)

## Rollback Plan
### Triggers
- Closure refuses a phase whose content a round did review
- A fix round's window includes content an earlier round already reviewed
- `validate` reports a provenance violation on an unmigrated tree

### Procedure
1. Revert the squash commit on main (or the branch it reached).
2. A migrated repository reverts the migration's two commits.
3. Record the cause in BACKLOG.

## Success Criteria
- [ ] 302 merged to main (owner)
- [ ] Task 303 migration decision recorded (owner)
- [ ] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Nothing deployed in this phase: 302 ships by git, the owner's merge.

## Lessons Learned
A fast-forward checkout leaves hash-tracked files above their recorded permission
ceiling (24 files here); `fix-security` clears it, but `.claude/agents/` needs the owner.
