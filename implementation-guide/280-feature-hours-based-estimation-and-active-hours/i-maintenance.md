# Hours-based estimation and active-hours measure - Maintenance
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Review Anchor**: 1546964f266b81f13293d05d69bb02cef347b8dd

## Goal
Define ongoing maintenance, monitoring, and support requirements for Hours-based estimation and active-hours measure.

## Monitoring Requirements
This is local, advisory tooling with no service, so there is no uptime or alerting. Each
retrospective run is the check:
- **Refusals**: an exit 1 with `shape change: <key> on <kind>` means Claude Code's
  transcript format has changed.
- **Drift**: rising `unreadable` or `malformed lines` counts on the diagnostics line.
- **Plausibility**: a total far below the calendar span is expected, because human waits
  are excluded. A total above it is a defect.

## Maintenance Tasks
- **On a Claude Code upgrade**: no action unless a retrospective reports a shape change.
- **Rule constants**: `GAP_CAP` is stated in the glossary and the code, which point at
  each other. Change both together.
- **Checkpoint subject**: `parse_boundaries` depends on the `cwf-checkpoint-commit` subject.
  BACKLOG entry "Share the checkpoint commit subject between its writer and its two
  readers" covers that. Until then, a subject change must update `ActiveHours.pm` and
  `task-workflow.d/delete` too.
- **Baseline parsers**: BACKLOG entry "Move the three inline Baseline Commit parsers onto
  TaskState::baseline_get".
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) as usual.

## Incident Response
### Common Issues
- **Shape change refusal**
  - **Symptom**: exit 1, `shape change: <key> on <kind> (<file> line <n>)`.
  - **Diagnosis**: inspect the named line's key structure only, never its content.
  - **Resolution**: update the per-kind check and its matrix test in
    `t/active-hours.t`, then refresh the hash.
  - **Meanwhile**: the retrospective records "not measured" and does not substitute
    estimates.
- **Permission prompt on run**
  - **Cause**: `.claude/settings.json` lacks the allow entry.
  - **Resolution**: re-run `cwf-claude-settings-merge`.
- **Pre-filter off**
  - **Symptom**: "mtime pre-filter off (baseline absent|malformed|unreachable)".
  - **Effect**: the run is slower, and the result is the same.
  - **Resolution**: fix the task's Baseline Commit line if it is wrong.
- **Time in the wrong phase**
  - **Cause**: checkpoint commits that are unreachable or rewritten; boundaries come from
    `git log --all`.
  - **Resolution**: expected after a squash with deleted checkpoints; see the glossary's
    "What it cannot see".
- **Permission-prompt waits counted as active**
  - A known undetected case, recorded in the glossary. It is not a defect.

## Performance Optimisation
Linear in transcript bytes, after the mtime and `/<num>-` pre-filters. If the projects
directory grows until NFR1 slips, the next step is a tighter pre-filter, not a cache.

## Documentation
- `.cwf/docs/glossary.md#active-hours`: the rule, what it cannot see, advisory only.
- `cwf-active-hours --help`.
- Retrospective guidance: `cwf-retrospective/SKILL.md` Step 7 and
  `workflow-steps/retrospective.md`.

## Success Criteria
- [x] Monitoring: the retrospective run is the check (no service)
- [x] Maintenance procedures documented
- [x] Common issues documented with resolutions
- [ ] Performance within NFR1 over time (observed per retrospective)

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance is by exception. Each retrospective run shows the helper's state, and the
two coupling risks have BACKLOG entries.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
