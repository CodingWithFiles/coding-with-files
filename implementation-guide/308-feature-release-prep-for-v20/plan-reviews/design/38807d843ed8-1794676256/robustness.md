<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 308
     Window start: 38807d843ed80f9e29860fca26554f3d96a5a195   Run key: 38807d843ed8-1794676256
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — raise site decided: only the named task (resolve_arg/resolve_num_first result plus four direct resolve_num callers); resolve_num/resolve_any/find_* never raise and their callers skip '2.0' records, so inference and the guard are unaffected by v2.0 siblings or parents.
- robustness-2: applied — TaskStack::check gives a v2.0 top a corrupt-class verdict with a pop/clear repair message; pop and sync work; create_allowed refuses with that message.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/308-feature-release-prep-for-v20/c-design-plan.md` (design, round 2).

**What I checked.** I read both earlier reports, and both markers name robustness. The requirements-phase report's two findings are still honoured: exit 66 is distinct from 65, and the hook tier covers the task-stack and v2.0-sibling cases. The four findings from last round's design report are all marked applied, and the current file shows each one:
- the refusal moved to a choke point, with the full helper list in D5;
- the guard denies, and `template-copier-v2.1` refuses, any `[a-j]-*.md` write into a v2.0 task;
- D3 wraps `detect_format` in `eval` and maps every outcome;
- `@UNSUPPORTED` walks every node.

The changeset holds only the plan file, so there was no code to apply the changeset rubric to. I did not need the source-history artefacts. I checked the D4/D5 choke point against:
- `.cwf/lib/CWF/TaskPath.pm`: `resolve_num` 620–663, `_task_record` 681–694, `resolve_any` 844–910, `resolve_num_first` 971–981, `find_parent`/`find_ancestors`/`find_children`/`find_descendants` 1315–1414;
- `.cwf/lib/CWF/TaskStack.pm` (`check`, `pop_task`, `sync_head`, `create_allowed`, `_resolve_line`);
- `.cwf/lib/CWF/TaskContextInference.pm` 75–234;
- `.cwf/lib/CWF/ReportPreserve.pm` 200–224;
- `.cwf/lib/CWF/StatusAggregator/Core.pm` 151–187;
- the hook scripts under `.cwf/scripts/hooks/`.

**What holds up.**
- `_task_record` has no TaskLayout dependency, so routing D3 through detection creates no cycle.
- Sweeps that enumerate get `brief` records and never reach detection.
- `ReportPreserve` catches a trapped refusal in its `eval` and reports `allocation-failed`, which is acceptable.

## Findings

1. **D4 leaves open which function raises, and the obvious candidates are reached by incidental lookups, not only by the task a user named.** D4 places the raise in "`resolve_num_first` / `resolve_any`, the record builder … d- names the exact function", and says only that sweep tree walks do not raise. Every hierarchy helper resolves through `resolve_num`: `find_parent` (via `resolve`), `find_ancestors`, `find_children`, `find_siblings` and `find_descendants` (TaskPath.pm 1324, 1340, 1387–1391, 1409). D5's mixed-hierarchy clause, which traps for the parent lookup, assumes they raise. In that case:
   - `TaskContextInference::infer_task_context` calls `resolve_num` on every uncorrelated candidate (line 88) and `find_ancestors($deepest)` (226). So a v2.0 sibling that appears as a recency or progress candidate, or a v2.0 parent of the v2.1 subtask in use, makes inference fail. In a helper it exits 66. In the write guard (trapped) the error passes `rethrow_if_broken` (141) and comes back as a generic `confidence => 'error'`. This contradicts D5's statements that "a v2.0 sibling changes nothing" and that the guard denies "only a write to a v2.0 task".
   - The same applies to `TaskStack`'s `resolve_any` calls on the branch name and on stack lines (finding 2).

   Fix: decide the raise site in this design. Raise only for the record handed back as the task the caller named: in `resolve_arg`/`resolve_num_first`'s `_coalesce` result, plus the direct `resolve_num` callers that act on their argument (`cwf-active-hours`, `checkpoints-branch-manager`, `migrate-v2.1-file-order`, `Backlog::resolve_task_title_from_dir`). Leave `resolve_num`/`resolve_any` returning a record whose `{format}` is `'2.0'` for the hierarchy, stack and inference lookups, and have those callers treat such a record as "unsupported, skip". Add AC3 fixtures:
   - a v2.1 subtask under a v2.0 parent, with an `[a-j]-*.md` write under `enforce` that must be allowed;
   - inference with a v2.0 task as a non-chosen candidate.

2. **A v2.0 task on top of the task stack cannot be popped, and it blocks creating new tasks.** D5 lists only `task-stack` push as single-task, and treats a v2.0 top as "no current task" in hooks. But every other stack operation resolves the top through `_resolve_line` → `resolve_any` (TaskStack.pm 506–511):
   - `pop_task` → `describe_line` (296, 252);
   - `check`, used by `checked`, which `create_allowed` (`/cwf-new-task`) and `end_guard` run (130, 368–375, 400);
   - `sync_head` → `check` and `expected_for_head` (341–343, 188).

   If D4 raises in `resolve_any`, then at the CLI `task-stack pop`, `task-stack sync` and task creation all exit 66 with a message whose advice ("keep it as history") does not remove the task from the stack. Only `clear` works, and nothing tells the user to run it. The post-checkout hook, which is trapped, also leaves the stale top in place instead of repairing it. This is exactly the post-upgrade state the requirements review flagged.

   Fix: give `TaskStack::check` an explicit verdict for a v2.0 top (corrupt-class, with the repair message `task-stack pop` / `task-stack clear`). Make `pop_task` and `sync_head` work without raising: pop describes the line without refusing it, and sync replaces the stack as it does a corrupt one. Add AC3 fixtures: with a v2.0 task on top, `task-stack pop` and `task-stack sync` succeed and creating a top-level task is refused with that repair message, not exit 66.

```cwf-review
state: findings
findings: 2
summary: the v2.0 refusal's raise point is left to the next phase, yet the task resolvers it would sit in are also used for parent, candidate and stack lookups, so a v2.0 sibling or parent breaks inference and the write guard; a v2.0 task left on the task stack cannot be popped or synced and blocks new-task creation, leaving clear as the only undocumented way out
```