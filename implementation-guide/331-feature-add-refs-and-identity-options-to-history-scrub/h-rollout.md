# add refs and identity options to history scrub - Rollout
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for add refs and identity options to history scrub.

## Deployment Strategy
### Release Type
- **Strategy**: the usual CwF release: the maintainer fast-forwards `main`, tags and publishes; each project updates when it chooses.
- **Rationale**: one hand-run tool, nothing to run in stages. Both options are off by default, and `rewrite` never writes to ORIGIN, so a bad run costs only its DEST.
- **Rollback Plan**: see below.

### Pre-Deployment Checklist
- [x] Review rounds closed: f- at its three-round limit, g- clean in round 2
- [x] Full suite passing: 193 files, 3932 tests
- [x] `cwf-manage validate` OK; the helper's hash is current
- [x] Without either option, object ids, report and map are as before (TC-7)
- [x] Usage text and header comment cover both options and the new `verify` checks
- [ ] Merge, tag and release: the maintainer's, after j-

## Rollout Plan
### Stage 1: this repository
- **Scope**: `main` after the merge. No migration, no settings change.

### Stage 2: the downstream project that asked
- **Scope**: it updates to the release, then rehearses with `--refs-from` and `--identities` into a fresh DEST before its real run.
- **Success Metrics**: `rewrite` exits 0, and a later `verify DEST` on its own exits 0.
- **Before publishing the result**: check file names by hand for a listed term inside a longer word. The history scan can miss one (`BACKLOG.md`, "History scan misses a file name whose content another path already had"), and `verify` relies on that scan.

### Stage 3: other projects
- **Scope**: on their next update.
- **What changes for them without the options**: `verify` now also fails on a term in a ref name or object header, a malformed or missing report or map, an index acceptance record that differs from `HEAD`'s, or a rewritten commit or tag still reachable. A DEST that passed before can fail now; that is a real leftover, not a regression.

## Monitoring
None is automatic. The signals are the tool's exit code and `verify`'s failure lines.

## Rollback Plan
### Triggers
- `rewrite` without the options gives different object ids from the previous release.
- `verify` passes a DEST that still holds a term this task says it checks.
- ORIGIN changes during a run.

### Procedure
1. Discard the DEST. ORIGIN is untouched, so nothing else needs undoing.
2. Go back to the previous CwF release in that project, or revert this task's squash commit here (the tool, its test and its hash entry change together).
3. A scrubbed history already published cannot be recalled by a rollback: scrub again from ORIGIN and republish.

## Success Criteria
- [x] The tool is ready to release: every agent-side checklist item is done
- [ ] The downstream rehearsal verifies: after the release, in that project

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready for the maintainer's merge and release. Nothing has been deployed, and the options have been run only on test fixtures, not on a real repository.

## Lessons Learned
A stricter check changes verdicts for people who did not ask for the new options, so rollout has to say so.
