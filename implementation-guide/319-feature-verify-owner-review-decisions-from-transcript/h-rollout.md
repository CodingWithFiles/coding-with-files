# Verify owner review decisions from transcript - Rollout
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: b88af24f71e0579c8fc19814fdee07b1ec31a274

## Goal
Define deployment strategy and rollout plan for Verify owner review decisions from transcript.

## Deployment Strategy
### Release Type
- **Strategy**: one squash commit on main (the owner's act).
- **Rationale**: nothing here is a runtime service. The recorder, `CWF::OwnerDialog`, the
  TrustFiles rules, the settings merge and the docs change together. Owner decisions taken
  after the merge use the dialog route; records written before it have no `path` line and
  read as before (AC6).
- **Rollback Plan**: revert the squash commit. Records written in the meantime carry a
  `path` line inside the sealed block; pre-319 readers skip lines they do not parse and the
  digest still covers them, so those records still verify.

### Pre-Deployment Checklist
- [x] Code review: f- four rounds (owner re-reviewed round 3 through the new dialog; round 4
  clean on all six lenses); g- two rounds, clean on security, best-practice and privacy
- [x] `prove -rQ -j16 t/` green (193 files, 4158 tests)
- [x] Live checks on the task branch: the transcript and owner-script denies refuse a Write;
  a real dialog decision recorded with its `path dialog` line; AC10 worst case 0.03 s
- [x] Docs and hashes refreshed; `cwf-manage validate` OK
- [x] "One-click owner consent for review dispositions" retired under 319 (owner decision)
- [x] Residuals named in security-review.md "Putting an owner choice", each owner-accepted

## Rollout Plan
### Stage 1: This repository
- **Scope**: done on the task branch. The owner ran `cwf-claude-settings-merge` and started
  a new session; the denies, the `--dialog`/`--question` grants and the hook are live.
- **Success Metrics**: the next owner decision is put as a question and records through
  `--dialog` with exit 0.

### Stage 2: Other CwF installs
- **Scope**: each install picks this up with `cwf-manage update`, then must run
  `cwf-claude-settings-merge` and start a new session. Until then `--dialog` refuses (exit 5,
  "control absent", naming the merge), and the owner route still works.
- **Success Metrics**: no install reports a `--dialog` refusal other than `control absent`
  before its merge.

### Stage 3: Full use
- **Scope**: every owner review decision goes through "Putting an owner choice".
- **Monitoring**: see below.

## Monitoring
### Key Metrics
- **Exit 5 or 6 from `--dialog`** after an owner answered: each names its kind on stderr.
  A run of `shape` or `unrecognised` means the harness transcript format changed.
- **Owner-route use**: records with `path owner-route` where a dialog was possible.

### Alerting
- `shape` or `unrecognised` on a normal answer: stop using `--dialog`, use the owner route,
  and open a task to re-read the transcript format (FR7: fail closed).

## Rollback Plan
### Triggers
- `--dialog` records a route the owner did not tap (a security failure: revert at once).
- The transcript format changes so that every `--dialog` refuses (not a rollback: the owner
  route covers it; fix forward).

### Procedure
1. **Immediate**: stop using `--dialog`; take decisions through the owner route.
2. **Rollback**: revert the squash commit; rerun `cwf-claude-settings-merge` to prune the
  `--dialog`/`--question` grants (they are pruned when the helper lacks them).
3. **Analysis**: compare the record's `path dialog session … call …` with the transcript
  to see what was accepted.

## Success Criteria
- [x] Merge prepared on the task branch; the merge itself is the owner's act
- [x] Live dialog decision recorded in this repository
- [ ] Other installs merged and updated (after the owner releases)
- [x] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Rollout prepared: one squash commit for the owner to merge. In this repository the settings
merge is applied and a live dialog decision recorded. Other installs follow on update with
one settings merge and a new session; until then `--dialog` refuses and the owner route
works.

## Lessons Learned
None.
