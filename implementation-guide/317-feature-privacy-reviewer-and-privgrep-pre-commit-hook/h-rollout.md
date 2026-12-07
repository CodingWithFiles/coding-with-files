# Privacy reviewer and privgrep pre-commit hook - Rollout
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: ed4528aa07a31566559cc927307d997d15a7a002

## Goal
Ship the privacy reviewer, the commit-time privacy check and the history rewrite tool,
then let the owner rewrite this repository's history.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main, then the owner's history rewrite.
- **Rationale**: nothing here is a runtime service. The commit check is already live on
  this branch; the privacy lens joins every round opened after merge. The rewrite is
  destructive and published, so it runs once, by the owner, on a DEST the rehearsal
  has already proved.
- **Rollback Plan**: before the rewrite, revert the squash commit. After it, the
  pre-rewrite repository (kept as ORIGIN) is the rollback; GitHub keeps the old SHAs
  and PR refs, which the owner has accepted.

### Pre-Deployment Checklist
- [x] Code review: f- and g- rounds closed; g- round 6 clean on all three lenses
- [x] `prove -rQ t/` green (190 files, 3,936 tests) after g- round 3; later rounds
  re-ran the changed test files
- [x] Security: owner chose re-review at each round limit; accepted risk for the
  TrustFiles limits recorded in `security-review.md`
- [x] Docs and hashes refreshed; `cwf-manage validate` OK
- [x] AC6 rehearsal on a clone passed twice (`verify` clean, validate, statuses and
  `prove` green on a fresh clone of DEST)
- [x] Agents, skills and settings are installed by the owner; nothing for the agent
  to merge

## Rollout Plan
1. **Merge** (owner): squash the task to main.
2. **Rewrite** (owner): run `cwf-history-scrub` with ORIGIN this repository and a
   fresh DEST, `--reseal-broken` for the two records named at g-; then `verify`.
3. **Swap** (owner): replace the working repository with DEST; check forks, other
   local clones and backups for the old history; force-push and re-create tags and
   releases.
4. **Installed projects**: the privacy reviewer arrives on their next CwF upgrade.
   They get no privgrep hook (scope decision: hooks are for this repository only).

## Monitoring
- Each commit: `cwf-privacy-check` refusals that are not real leaks (false positives)
  or faults; a missing scanner must refuse, not pass.
- Each round: privacy findings put to the owner, and any exit 5/6 stop at round open.
- After the rewrite: `privgrep tree` on the new tip reports only the 45 baselined
  findings.

## Rollback Plan
### Triggers
- A leak reaches a commit, or a sound commit is refused with no route past it.
- The rewrite's `verify` fails, or DEST fails validate, statuses or `prove`.
### Procedure
1. Before the rewrite: revert the squash commit on main.
2. During or after it: discard DEST and keep ORIGIN; do not force-push.
3. Record the cause in BACKLOG.md.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to merge. The merge, the rewrite and the swap are owner steps after the task.

## Lessons Learned
None.
