# Weigh each requirement before review - Maintenance
**Task**: 336 (feature)

## Task Reference
- **Tracker ID**: internal-336
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/336-weigh-each-requirement-before-review
- **Template Version**: 2.2

## Goal
Find out whether plans get simpler, and catch the new step going stale.

## Monitoring Requirements
Nothing runs, so there is nothing to alert on. After about eight tasks with a requirements phase, count
from git and compare with the baseline in a-task-plan.md:

| Tasks 328–335 | First draft | At close |
|---|---|---|
| Functional requirements | 46 | 53 |
| Lines of requirement text | 569 | 886 |

- For the first draft, use the first commit of each `b-requirements-plan.md`. It now holds what the
  owner then struck, so the strikes show as the difference
- Also count the `Owner's strikes:` lines that say "none". If nearly all do, and authors delete little,
  the step has become a ritual

This is worked out from git when wanted, as the owner chose. No counts are kept in the plans.

## Maintenance Tasks
None on a schedule. If the wording of the standing "no answer means stop" line changes, the copies in
the requirements skill change with it, and `t/owner-question-rule.t` fails until they do.

## Incident Response
### Common Issues
- **A requirement was struck by mistake**: only the owner brings it back. It is in the last draft
  committed before the `Owner's strikes:` line
- **The agent asks again after a resumed session**: the line is written after the cuts, so a session
  that stopped in between asks again about what is left. Answer it again; nothing is lost
- **The step was skipped**: the plan has no `Owner's strikes:` line. Run the requirements phase again if
  it is still open; if it is closed, strike by telling the agent in the current phase

## Success Criteria
- [x] The comparison can be repeated from what git holds
- [x] Likely problems have an answer

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The check is described and is in the backlog.

## Lessons Learned
None.
