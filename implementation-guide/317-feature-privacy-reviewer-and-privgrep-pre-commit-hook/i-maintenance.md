# Privacy reviewer and privgrep pre-commit hook - Maintenance
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: ed4528aa07a31566559cc927307d997d15a7a002

## Goal
Keep the privacy rules, the commit check and the rewrite tool in step, and keep the
owner's term list and acceptance ledger out of the agent's reach.

## Monitoring
- `prove -rQ t/` covers it: `t/cwf-privgrep.t`, `t/privacy*.t`, `t/history-scrub.t`,
  `t/trust-files.t`, `t/taskstack-end.t`.
- Every commit runs `cwf-privacy-check`; every round runs the privacy step and the
  privacy lens. A refusal of a real leak is the system working; a refusal of a sound
  commit is a rule to tune.

## Maintenance Tasks
- **A new private term**: the owner adds it to their term list. Committed text then
  holds the term's label; history before it needs another rewrite run.
- **A new kind of private location**: add it in `private_locations` (shared by
  reports, phase files, the commit check and the rewrite), add a test, refresh hashes.
- **A generic finding** (a fixture, a public name): the owner accepts it with
  `cwf-privacy-accept`; never the agent, and never a private term.
- **TrustFiles limits**: the deny matches the protected names as written; the accepted
  limits are listed in `security-review.md`. Widening it is a backlog item.
- **The 45-entry baseline**: re-check it when a fixture or example it covers changes.

## Common Issues
| Symptom | Cause | Resolution |
|---------|-------|------------|
| commit refused: clear finding | own location or listed term in content, a file name or the message | let the fixer rewrite it, or write the label/placeholder |
| commit refused: ambiguous finding | a name only the owner can judge | owner accepts it, or it is fixed and the term listed |
| commit refused: scanner missing or faulted | privgrep not installed or broken | fix the scanner; never `--no-verify` |
| round will not open, exit 5 | an ambiguous finding in the changeset | put it to the owner, re-run |
| round will not open, exit 6 | a new or changed preserved report holds private text | owner runs `cwf-review-round-discard`, redo the round |
| `cwf-history-scrub` stops | a sealed record it cannot reseal | owner decides: `--reseal-broken` for that record, or fix the record |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Runbook covers the commit refusals, the round stops and the rewrite stop.

## Lessons Learned
None.
