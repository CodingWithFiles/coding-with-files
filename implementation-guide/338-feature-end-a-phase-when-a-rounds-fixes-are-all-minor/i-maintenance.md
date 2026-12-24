# End a phase when a round's fixes are all minor - Maintenance
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for End a phase when a round's fixes are all minor.

## Monitoring Requirements
Nothing runs, so there is nothing to alert on. After about eight tasks, count from the kept rounds whether skipping a round
let defects through:

- Of the phases closed early, how many had an important defect found later in a fix made after the close? The baseline is
  from b-: of 32 rounds in Tasks 313 to 337 that would have closed early and had a next round, 4 of those next rounds found
  something important
- How many rounds were saved? Each phase closed early below the limit saves at least one
- Does the author weigh nearly everything minor? The author's weight now decides whether a round follows

A phase closed early shows as `AGENT-CLOSED` in the status walk, below the limit as well as at it.

## Maintenance Tasks
None on a schedule. The commit check loads only the modules on its list. When code it reaches starts to load another module,
add that module to the list in `cwf-commit-closure-check`, or the gate refuses. `t/commit-closure.t` goes through the hook
and catches it, if the new path is tested there.

## Incident Response
### Common Issues
- **`control` says to run another round, and the reason is a grade that cannot be read**: the reviewer wrote a grade in
  another form. Run the round; the reason names the finding
- **The commit is refused with "work changed since the last review"**: a fix was made before the phase was committed. Take
  the fix out and commit the phase, or commit the fix as work and run a round
- **A small finding turns out to matter after the close**: fix it in the current phase. Its reviewers see the change

## Success Criteria
- [x] The comparison can be repeated from what git holds
- [x] Likely problems have an answer


## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The check is described above.

## Lessons Learned
None.
