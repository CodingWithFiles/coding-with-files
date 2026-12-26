# Finish parent plans first, then subtasks in turn - Retrospective
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-26

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the owner's guideline, with the check that enforces it, which closes one backlog entry
- **Outcome**: the order is stated in one place, a parent's exec waits for every subtask its `d-` lists, `control` names the
  next one, and a subtask created out of order needs a recorded reason

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 344` on 2026-12-26 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.3 | +0.2 |
| b Requirements | 0.3 | 0.2 | -0.1 |
| c Design | 0.4 | 0.1 | -0.3 |
| d Implementation plan | 0.4 | 0.1 | -0.3 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.7 | 0.3 | -0.4 |
| g Testing | 0.3 | 0.1 | -0.2 |
| h Rollout | 0.1 | 0.0 | -0.1 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.2 | open when measured | – |
| Unattributed | – | 0.0 | – |
| Total | 2.7 | 1.1 without j | – |

- **Variance**: under half the estimate. Only a- took longer than planned. No phase needed a third review
  round except b-, and no design had to be tried and dropped.

### Scope Changes
- **Additions**: `CWF::Seal` recognises a subtask's squash. Without it `control` could not name the parent's next
  step after a subtask, which the task promises.
- **Removals**: none
- **Impact**: 574 production edit-lines against 330 expected. The estimate left out the wording of each cause, the
  module's documentation and the guide's section.

### Quality Metrics
- **Test Coverage**: 28 planned cases, all passing; the gate's answer is unchanged for all 375 task directories here
- **Defect Rate**: one important finding from f- on, fixed in the same phase; the rest were minor
- **Performance**: not a requirement. git is asked for the branches only when a listed subtask is not in the checkout

### Code review
- **Waivers**: none.
- **Agent closes**: four. Each phase's last fixes were in the window of the next reviewed phase's round:
  - b-, 4 fixes, reviewed in c-.
  - c-, 4 fixes, reviewed in d-.
  - d-, 2 fixes, reviewed in f-.
  - f-, 4 fixes, reviewed in g-.
- No finding was declined. g- ended on a round with no findings, so no code change is unreviewed.

### Overrides
none

## What Went Well
- The check went into the one function that the phase entry, the phase commit and the squash already call, so
  none of them changed.
- Review found the one fault that mattered: a forgotten code fence made the list read as absent, and the gate opened.
- The comparison over every existing task showed that nothing under way or finished is held by the change.

## What Could Be Improved
- The first test for an unclosed fence passed on a fixture simpler than a real plan, and hid that fault.
- The fixes of f-'s first round left two sentences of the design stale, and three reviewers reported it.
- The code was written before its tests, against the plan, as in Task 343.

## Key Learnings
### Technical Insights
- Markdown fences that pair up prove nothing: a later block can close a forgotten one.
- "Not found" and "found, but where it does not count" need different answers when "not found" opens a gate.

### Process Learnings
- When a fix changes a rule, search the plans for the old rule in the same step.
- A guideline that agents must follow is stronger with a check at the point where it is broken, and a way past
  the check that leaves a reason.

### Risk Mitigation Strategies
- Lists already written, and tasks with none, were the main risk. A missing section keeps the old rule,
  and the comparison was run before the first change and after the last.

## Recommendations
### Process Improvements
None beyond the learnings above.

### Tool and Technique Recommendations
None.

### Future Work
None from this task. After some tasks with subtasks, the `Out-of-order Reason` lines will show whether the
exception is used as meant.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-26
**Sign-off**: the maintainer, on merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
The phase files and the review rounds in this directory.
