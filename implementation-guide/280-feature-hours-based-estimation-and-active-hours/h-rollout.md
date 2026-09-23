# Hours-based estimation and active-hours measure - Rollout
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Review Anchor**: 1546964f266b81f13293d05d69bb02cef347b8dd

## Goal
Define deployment strategy and rollout plan for Hours-based estimation and active-hours measure.

## Deployment Strategy
### Release Type
- **Strategy**: a single release through the normal CwF route. The squash goes onto
  archaeological main, and installed projects pick it up at their next upgrade.
- **Rationale**: the change adds files and edits text. `cwf-active-hours` is new and
  advisory, and nothing calls it except the retrospective guidance. The template change
  applies only to tasks created after the upgrade. Existing wf files keep their
  day-effort blocks, and there is no template-version bump, so nothing migrates.
- **Rollback Plan**: revert the squash commit (below).

### Pre-Deployment Checklist
- [x] Code review: five-lens round at f-, two-lens at g-. The gaps are recorded in g-
  ("Review coverage gap"): the post-review fixes are unreviewed, and g-'s round saw a
  stub. The owner has seen both.
- [x] All tests passing: `prove -r t/`, 117 files, 2436 tests.
- [x] Security: f- security lens no findings. `cwf-manage validate` OK, with the new
  files hash-registered.
- [x] Performance: NFR1 is a target only. The live run took 5.0 s for 26 files.
- [x] Documentation: glossary entry, retrospective guidance and templates.
- [x] Monitoring: n/a. This is local tooling with no service.
- [x] Rollback plan: a revert of one squash commit; no state to undo.

## Rollout Plan
### Phase 1: This repo
- **Scope**: this task's own retrospective is the first consumer. It runs
  `cwf-active-hours 280` and records the figures (AC5).
- **Success Metrics**: exit 0, no shape change, and figures that agree with the
  structure-only check at f-.

### Phase 2: Installed projects
- **Scope**: projects that upgrade to the release carrying this task.
- **Settings**: the helper's `.claude/settings.json` allow entry comes from
  `cwf-claude-settings-merge`. Until that is re-run, a run prompts for permission. This
  affects convenience only.

### Phase 3: Full release
- Nothing further; no flags or staged enablement.

## Monitoring
### Key Metrics
- **Shape changes**: an exit 1 with `shape change:` means Claude Code's transcript format
  has moved. The retrospective records the refusal and no hours. That report is the signal.
- **Skip counts** on the diagnostics line (unreadable files, malformed lines). A
  rising count shows drift before a hard refusal.

### Alerting
None. The helper is advisory; a refusal shows up in the retrospective that ran it.

## Rollback Plan
### Triggers
- The helper refuses on a valid transcript format: false shape changes.
- The measure is materially wrong against a hand check.
- A security finding in the transcript reader.

### Procedure
1. For a helper fault, the retrospective records "not measured" and continues. Nothing
   depends on the figure, so no rollback is urgent.
2. For a revert, `git revert` the squash on a new task branch and refresh the hash
   manifest in the same commit.
3. Tasks created with the hours template keep it. The block is prose, so there is nothing
   to convert back.

## Success Criteria
- [ ] Deployment completed without issues (at merge; human action)
- [x] Monitoring: n/a
- [ ] First consumer run clean (this task's j-)
- [x] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The rollout is a merge of the squash, which is a human action. The first consumer run is
this task's retrospective.

A follow-up entry is in BACKLOG, staged with this checkpoint: "Share the
checkpoint commit subject between its writer and its two readers", from f-'s
misalignment finding 6, which the owner asked to record.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
