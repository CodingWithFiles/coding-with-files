# review capture survives slow and lost rounds - Maintenance
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: 17e7bdca4f39ff5802032a0aa86a4c910ecd68b1

## Goal
Keep a slow round's verdict in its own round, and keep every path that loses a
report logged and documented.

## Monitoring
- `prove -rQ t/` covers it: `t/v22-rounds.t`, `t/review-runs.t`,
  `t/pretooluse-changeset-review-capture.t`, `t/subagentstop-changeset-review-capture.t`,
  `t/subagentstart-changeset-review-ledger.t`, `t/run-marker-contract.t`,
  `t/security-review-classify.t`, `t/checkpoint-anchor.t`, `t/artefacthelpers.t`.
- Each round: `held:` lines from the record step and `cwf-checkpoint-commit`, and
  skipped or refused captures in `.cwf/changeset-review-capture.log`.

## Maintenance Tasks
- **A new way to lose a report**: log it where the code can, and add it to "When a
  reviewer's report is discarded" in `.cwf/docs/skills/security-review.md`.
- **A new refresh refusal**: give it a cause name, list it under "Late reports" in the
  same file, add a test, refresh hashes.
- **`RUN_MARKER_TTL`**: it now limits only unledgered reviewers (the join limit). Do
  not lengthen it to save a slow round; the ledger already does.
- **`review-runs/` growth**: held reports and archived markers stay until a refresh
  takes them in. Pruning is the owner's open question on record growth.

## Common Issues
| Symptom | Cause | Resolution |
|---------|-------|------------|
| `held: <lens> … refresh` | report arrived after its round was recorded | `review-report-preserve --refresh` while that round is the latest and the lens `capture-absent` |
| refresh refused, `superseded` or Finished phase | a newer round, or the phase closed | the report stays held; use the newer round's verdict |
| `refresh-round-unusable` | latest round record cannot be used | run a new round |
| `held: <lens> untrusted` | file not vouched for by its capture record | do not take it in; investigate as tampering |
| `held: unknown (<why>)` | part of the listing failed | fix the named cause; a held report may be missing from the lines |
| lens `capture-absent`, report logged `late-unplaceable` or `expired` | no usable launch record or archived marker | re-run the round |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Runbook covers held reports, the refresh refusals and the report-losing paths.

## Lessons Learned
None.
