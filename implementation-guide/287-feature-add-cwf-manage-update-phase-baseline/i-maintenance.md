# Add cwf-manage update-phase-baseline - Maintenance
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Review Anchor**: 1395dd3d4c4cab1b22dbaa318a88c4fbcae3ace4

## Goal
Keep the phase baseline accurate and its allowlist closed as tasks are added.

## Monitoring Requirements
`cwf-manage validate` is the monitor; there is no service to watch.
- **Stale entries**: plain `validate` names each entry whose warning no longer
  occurs (or counts it when the task is unknown). Action: re-run
  `update-phase-baseline` and commit.
- **Store health**: an unreadable, malformed or uncommitted store is reported
  and applied to nothing, so output reverts to unfiltered. Action: fix or
  re-generate, then commit.
- **Performance**: AC15 budget is +0.2 s on `validate`; Task 287 measured
  Δ −0.05 s.

## Maintenance Tasks
### Owner-only operations
- `update-phase-baseline` and committing `implementation-guide/phase-baseline.json`
  are owner actions; an agent never runs or commits them in this repo.
- Re-run after a task legitimately adds a baselinable warning; review the
  `adding:`/`dropping:` lines before committing.

### Change rules
- **Allowlist** (`%KINDS` in `.cwf/lib/CWF/PhaseBaseline.pm`): only per-task
  history lines. Never add a SECURITY line, any approvals-store line, the
  owner-approved-difference line, repo-wide "history not checked" lines,
  not-committed, SECTION_REFS coverage, retired CONFIG keys, the
  unrecorded/malformed-header counts, or any row with withheld names. Widening
  it is a security change and needs its own task.
- Edits to `cwf-manage`, `PhaseBaseline.pm`, `CommittedStore.pm` or
  `WarningBaseline.pm` refresh their `script-hashes.json` entries in the same commit.
- New validate format strings stay in `cwf-manage`; the library returns data.

## Incident Response
### Common Issues
- **Update refuses: "N task director(ies) could not be checked"**: the named
  directories are unreadable; fix permissions or contents, then re-run.
  Unprintable names are counted as withheld — find them with `ls -b`.
- **Update refuses: history check could not run / git failed**: fix the git
  error (shallow clone, missing objects) first; a partial source never drops entries.
- **Baseline written but validate still noisy**: the store applies only once
  committed (HEAD-only read).
- **Store "does not parse"**: the committed JSON is malformed or names an
  undeclared kind; re-generate with the command.

## Follow-ups
- BACKLOG (Low): consolidate the duplicated task-tree test fixture builders (N7).
- Deferred: I4 (argument naming close to sort's `$a`, file-wide warnings
  silenced in `phase-baseline.t`, unchecked named arguments); I5 (docs present
  "never an agent" as a property rather than friction).
- Advisory, still open: N5 (`store_file()` exported, test-only caller); N6
  (`load_worktree` drops the parser reason).
- Closed in g- Pass 5: the `$WHY` comment, the 40-character cases, the `do $cm` read
  failure, the undefined-task guard, and the prefix handling (`_error_reason`).
- Watch: `_error_reason` strips a `[CWF] ERROR: ` prefix because library dies are
  worded both ways. If CwF adopts structured errors, replace it.

## Success Criteria
- [x] Monitoring defined (validate's own stale/store lines)
- [x] Owner-only operations and allowlist rules recorded
- [x] Common issues documented with resolutions
- [x] Owner has committed this repo's first baseline (h- Phase 1, `4ef119c2`)

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance plan written; follow-ups recorded above. This repo's first baseline is
committed (12 entries), and plain `validate` shows only the Task 260 approval line,
the baselined count line and `validate: OK`.

## Lessons Learned
Monitoring is built into the feature: stale and unreadable-store lines mean
drift surfaces on the next `validate` without a separate check.
