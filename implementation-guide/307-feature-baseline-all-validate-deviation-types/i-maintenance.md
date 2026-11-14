# Baseline all validate deviation types - Maintenance
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: bdd6fa00f66c39c2f77bd936cb08a8a9d1599837

## Goal
Define ongoing maintenance, monitoring, and support requirements for Baseline all validate deviation types.

## Monitoring Requirements
- The BASELINE summary line on each `cwf-manage validate` run. A count that drops
  without a store change means entries went stale; a `not applied` or `applied only in
  part` line means a lookup or source failed and every item from that source prints.
- No automated alerting. A sha256 or permission violation is never baselinable, so it
  still stops the run.

## Maintenance Tasks
### Regular Maintenance Schedule
- **When the owner accepts a new deviation**: run `cwf-manage update-phase-baseline` in
  a terminal and commit `implementation-guide/phase-baseline.json`. Agents never write
  the store.
- **After an approval changes**: the approval entry is keyed on the exact approved set,
  so the changed one prints again until the owner re-runs the update.

### Preventive Maintenance
- A new validate deviation kind is added to `%KINDS` in `PhaseBaseline.pm` with its
  `subject`, `item` and `source`, and to `record_for`, in the same commit. Until then it
  prints in full and never reads as covered. `t/phase-baseline.t` "records: one per
  kind" must gain the kind.
- A kind that is removed is retired, not deleted: its store entries then read as stale
  and are counted, never named.
- `PhaseBaseline::store_file()` and `PhaseSetHistory::approvals_file()` feed the review
  floor; a rename of either moves the floor with it.
- Backlog: "Remove the validators' unused count accessors" (from f- round 1).
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using documented methodology.

## Incident Response
### Common Issues
- **An item prints that the owner accepted**: the store does not cover it yet, or the
  item changed. Run `--verbose-baseline` to see what is covered, then the update.
- **`update-phase-baseline` refuses**: it names the source gap (a validator or the
  reader gate failed). Fix that source; the update never writes a partial store.
- **A missing citation cannot be baselined**: it is `outside` — a path that leaves the
  repository, including any `..` after a symlink. Fix the citation.

### Troubleshooting Guide
- **Symptom**: a deviation is hidden that the owner never accepted.
- **Diagnosis**: `cwf-manage validate --verbose-baseline` lists each covered item and
  its entry; `git log implementation-guide/phase-baseline.json` shows who added it.
- **Resolution**: remove the entry by hand in a task the owner commits, and add a test
  for the key that matched.

## Documentation
### Runbooks
- The baseline: glossary "phase baseline" and "phase-set approval"; `cwf-manage` help.
- The review floor: `security-review.md`.
- What not to build (no auto-baselining of integrity signals): `hash-updates.md`.

## Success Criteria
- [x] Owner update and commit procedure recorded
- [x] Adding or retiring a kind documented
- [x] Common issues documented with resolutions

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
No new BACKLOG entry; the one follow-up from f- is already recorded.

## Lessons Learned
None.
