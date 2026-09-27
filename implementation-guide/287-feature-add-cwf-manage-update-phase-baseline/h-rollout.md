# Add cwf-manage update-phase-baseline - Rollout
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Review Anchor**: 1395dd3d4c4cab1b22dbaa318a88c4fbcae3ace4

## Goal
Ship `cwf-manage update-phase-baseline` and the validate filter, with this repo's first phase baseline recorded by the owner inside the task.

## Deployment Strategy
### Release Type
- **Strategy**: Direct release on merge; the store is opt-in per repo.
- **Rationale**: CwF is a local tool with no fleet. The filter is inert until a
  committed `implementation-guide/phase-baseline.json` exists (TC-19: output
  byte-identical to before the task with no store), so merging changes nothing
  on its own. Adopters opt in by running the command and committing the result.
- **Rollback Plan**: remove the store (`git rm` + commit) to restore unfiltered
  output instantly; revert the squash commit to remove the feature.

### Pre-Deployment Checklist
- [x] Code review: f- and g- changeset reviews run for every pass; the final
  round (g- Pass 5 round 3) returned no findings from either lens
- [x] All tests passing: `prove -r t/` 141 files, 2847 tests; five mutation
  checks killed
- [x] Security: no findings. The `$WHY` guard's comment now says it limits
  shape, not wording
- [x] Performance: AC15 Δ −0.05 s (limit 0.2 s)
- [x] Hash entries refreshed in-commit; `cwf-manage validate` OK
- [x] Rollback verified by construction: no store → today's output (TC-19)

## Rollout Plan
### Phase 1: This repo (owner-run, human-only, inside the task)
The agent never writes, commits or runs the baseline here. The owner ran these
on the task branch, from their own terminal, before the retrospective (g- Pass 4):
```
.cwf/scripts/cwf-manage update-phase-baseline
git add implementation-guide/phase-baseline.json && git commit -m "Task 287: phase baseline"
.cwf/scripts/cwf-manage validate
.cwf/scripts/cwf-manage validate --verbose
```
- **Success (AC1/AC2)**: plain `validate` no longer lists the baselined
  off-set / no-templates / root-commit lines; `--verbose` still shows them;
  SECURITY and approvals-store lines are unchanged.

### Phase 2: Adopters
- **Scope**: repos updating via `cwf-manage update`. Nothing changes until an
  owner runs the command and commits the store.

## Monitoring
- `cwf-manage validate` itself: a stale entry is reported, and a store that is
  unreadable, malformed or uncommitted is reported and applied to nothing.
- Watch for a refusal naming unchecked task directories: it persists until the
  owner fixes those directories.

## Rollback Plan
### Triggers
- A warning that should show is hidden by plain `validate`
- Any SECURITY or approvals line squelched (allowlist breach)
- `update-phase-baseline` writes after a partial scan

### Procedure
1. **Immediate**: `git rm implementation-guide/phase-baseline.json` and commit;
   plain `validate` returns to unfiltered output.
2. **Feature**: revert the Task 287 squash commit on a new task branch.
3. **Analysis**: record a BACKLOG bugfix with the reproducing tree.

## Success Criteria
- [x] Owner has run Phase 1 and committed the store (`4ef119c2`)
- [x] Plain `validate` quiet on baselined lines; `--verbose` shows them (g- Pass 4)
- [x] No rollback required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase 1 is done. The owner ran `update-phase-baseline` and committed the store as
`4ef119c2` (12 entries: 5 no-templates, 7 off-set). AC1 and AC2 passed in g- Pass 4,
and the output is unchanged through Pass 5. The first version of this file deferred
Phase 1 to "after the merge". That was wrong, and it was corrected by re-opening the
task.

## Lessons Learned
- An opt-in store with no-store-equals-today semantics made the rollout a no-op
  until the owner acts, so rollback needs no code change.
- A step only the owner may run is still a step inside the task. "The agent may not
  do X" means the owner does X now, not after the merge.
