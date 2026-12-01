# Normalise paths when preserving review reports - Maintenance
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 52135f0d2982d13cec2440ec23d612c5f8d3fb8a

## Goal
Keep the rewrite covering every private location a preserved report can carry.

## Monitoring
- `t/report-preserve.t`, `t/review-report-preserve.t` and `t/v22-rounds.t` in
  `prove -rQ t/`.
- A privacy scan of new preserved reports before each commit; a hit means a location
  the rewrite does not cover.

## Maintenance Tasks
- **A new private location** (another scratch root, say): add it in
  `private_locations`, give it a `%KIND_RANK` and a form, document it in the glossary's
  preserved-report table, add a test, and refresh both hashes.
- **The Not covered list** in the glossary is the scope; widening it is a backlog item,
  not a silent edit.
- **The boundary classes** (`$NAME`, `$PATH_TAIL`, `$DASHED_TAIL`) decide near misses;
  any change needs the near-miss subtests re-run.

## Common Issues
| Symptom | Cause | Resolution |
|---------|-------|------------|
| `refused (location-undetermined)` | home or scratch has no user-database entry or `realpath` fails | fix the host, re-run the preserve helper |
| `refused (copy-not-normalised)` | the committed copy, or its Author Response, still holds a raw path | rewrite the path in the copy, re-run |
| `internal-error` naming "did not settle" | a rewrite defect | record it in BACKLOG.md with the input; do not raise `$MAX_PASSES` to hide it |
| a raw path in a preserved report | a location outside the four kinds | add the kind (above) |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Runbook covers both new refusal causes and the defect path.

## Lessons Learned
None.
