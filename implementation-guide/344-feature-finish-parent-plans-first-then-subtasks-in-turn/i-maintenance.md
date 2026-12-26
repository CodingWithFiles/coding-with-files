# Finish parent plans first, then subtasks in turn - Maintenance
**Task**: 344 (feature)

## Task Reference
- **Tracker ID**: internal-344
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/344-finish-parent-plans-first-then-subtasks-in-turn
- **Template Version**: 2.2

## Goal
Say what must be kept in step with the parent-first order, and how to find the cause when it holds a task.

## Monitoring Requirements
Nothing runs by itself. `workflow-manager gate --task-num=<n> --phase=f` is the diagnostic: it prints what
holds the task, or nothing.

## Maintenance Tasks
No scheduled task. When one of these changes, look at the other:
- **The form of `## Planned Subtasks`**: the reader (`planned_subtasks`), the `d-` template, the guide's section and
  `phases/implementation-planning.md` state it. A change must not make lists already written unreadable.
- **A new caller of the gate**: `nonterminal_children` returns three kinds of item. Print them with
  `format_blocked`; do not read a child's fields without checking the kind.
- **A new kind of branch name**: the gate finds a subtask's branch by the task number in its name.
- **The `Next phase:` or `Next subtask:` line**: nine phase skills name both, and TC-4.8 checks it.

## Incident Response
### Common Issues
- **A task cannot enter `f-`, and has no subtasks.** Its `## Planned Subtasks` still holds the template's text.
  Write `none`.
- **"is only there inside a code fence".** A code fence above the section was not closed.
- **A listed subtask was dropped.** Remove its line from the list, or write `none`, on the parent's branch.
- **Exit 5 although the planning looks finished.** The message names the phase that is not closed; often it is Finished
  but its checkpoint commit is missing.

## Known Limits
- A section removed whole, or under a heading that is not close to the right one, reads as "no list". The
  change shows in the diff that `f-`'s review reads.
- Only local branches are looked at. A subtask that exists only on a remote reads as not created.

## Success Criteria
- [x] The diagnostic is named
- [x] What to look at when related code changes is stated
- [x] Common issues have a way to a cause

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Nothing further to maintain. No follow-up entry comes from this phase.

## Lessons Learned
A section that code reads has several statements of its form, so they are listed together here.
