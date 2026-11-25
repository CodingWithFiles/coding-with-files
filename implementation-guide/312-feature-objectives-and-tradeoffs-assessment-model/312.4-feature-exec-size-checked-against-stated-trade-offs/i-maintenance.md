# Exec size checked against stated trade-offs - Maintenance
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 6d4e690e9ed369d8338d2b5d9a4b709333f82e72

## Goal
Keep the size comparison and the Overrides section accurate as the review cap and the
phase set change.

## Monitoring
- g-'s `### Size against plan` and j-'s `### Overrides`, read at each retrospective.
- `t/exec-size.t` and the changeset suites in `prove -rQ t/`.

## Maintenance Tasks
- **Revisit the 1.5 factor** once several tasks have recorded outcomes. Change
  `$FACTOR_NUM`/`$FACTOR_DEN` in `cwf-exec-size` and the sentence in
  `testing-execution.md` together, and refresh both hashes.
- **Cap changes come for free**: `--measure` shares `assemble_rules` with the
  normal run, so no edit is needed here when what the cap counts changes.
- **A new token** in `cwf-exec-size` needs a case in `t/exec-size.t`.

## Common Issues
| Symptom | Cause | Resolution |
|---------|-------|------------|
| `no comparison: f- not closed` in g- | f- not committed as Finished | commit f-'s close, re-run |
| `measurement failed: anchor rejected` | f-'s anchor not reachable from HEAD (after a squash, say) | run in g-, before j-'s squash |
| `measurement failed: helper error` | `--measure` exited non-zero or printed something else | run `security-review-changeset --measure --task-num=<n>` and read its stderr |
| permission prompt on each run | settings grant not regenerated | owner runs `cwf-claude-settings-merge` |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Runbook covers every no-comparison token.

## Lessons Learned
None.
