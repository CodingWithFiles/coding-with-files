<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 308
     Window start: 1f93f8457207b77f76767685dcb7c8b99c7d6d72   Run key: 1f93f8457207-1794680309
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — expected_for_head treats a v2.0 branch task as unresolved, so checkout leaves an empty stack and sync is a no-op.
- robustness-2: applied — SubtaskGate skips a v2.0 child with a notice (it is history that can no longer be ended); the refusal message names git rm -r as the way to remove one.
- robustness-3: applied — @UNSUPPORTED is independent of the pool read and uses line 142's catch rule, routing subtask refusals to @UNDETECTED.

I reviewed `/home/matt/repo/coding-with-files/implementation-guide/308-feature-release-prep-for-v20/c-design-plan.md` (design, round 3) for robustness. I found three problems.

**What I checked.**
- **Earlier reports.** Both markers name robustness. The two requirements-phase findings are still honoured: exit 66 is distinct from 65, and D5's hook tier covers every hook that resolves a task. The two findings from last round are both applied in the current file. The raise site is now decided (D4): only the task the caller named raises. A v2.0 task on top of the task stack gets a corrupt-class verdict, and `pop` still works.
- **Changeset.** It holds only the plan file, so there was no code to apply the changeset rubric to. I did not need the source-history files.
- **Code read:**
  - `.cwf/lib/CWF/TaskPath.pm`: `_task_record` 681–694, `resolve_num_first`/`resolve_arg`/`_coalesce` 971–1059, `detect_format`/`format_of_phase_files` 1123–1176;
  - `.cwf/lib/CWF/TaskStack.pm`: `check`, `expected_for_head`, `sync_head`, `create_allowed`, `end_guard`, `checked`, `_corrupt`, `_resolve_line`;
  - `.cwf/lib/CWF/TaskLayout.pm` 399–442;
  - `.cwf/lib/CWF/SubtaskGate.pm` 140–171;
  - `.cwf/lib/CWF/Validate/Workflow.pm` 105–151;
  - `.cwf/lib/CWF/StatusAggregator/Core.pm` `view_scope`;
  - `.cwf/scripts/command-helpers/task-workflow.d/delete` 90–119;
  - the hooks that set the broken-tree trap.

**What holds up.**
- Raising on the `_coalesce` result comes after the must-agree check, so conflicting identifiers are still reported as a conflict.
- An untrapped exit inside `push_task`'s lock is released when the process exits.
- `view_scope` raises only for a named task, never for a whole-tree view.
- D3's `eval` plus `rethrow_if_broken` keeps errors that are not layout answers visible.
- In a v2.1 directory, a planted v2.0-header file turns into a mixed or mismatch refusal, which D3 maps to `'2.1'`. It cannot flip the task to v2.0.

## Findings

1. **Syncing the task stack on a v2.0 task's branch writes back the same v2.0 top that `check` then calls corrupt.** D5 says `sync_head` "replaces a v2.0 top as it replaces a corrupt one". But `sync_head` replaces the stack with `expected_for_head` (TaskStack.pm 343, 349–354). On a branch whose name matches a v2.0 task, `expected_for_head` resolves that task through `resolve_any`, which does not raise, and returns its chain with the v2.0 task on top (188–196). So checking out an old v2.0 task branch, which "keep it as history" invites, makes the post-checkout githook write a v2.0 top. After that, `create_allowed` and every other checked operation refuse as corrupt. `sync` cannot repair it, because it writes the same stack again. Only `clear` works, and only until the next checkout. Fix: have `expected_for_head` treat a task record whose `{format}` is `'2.0'` as `unresolved`, giving an empty stack with the one notice line. Add an AC3 fixture: checking out a v2.0 task's branch leaves the stack empty, and `task-stack sync` there is a no-op.

2. **A v2.1/v2.2 parent with an unfinished v2.0 subtask can never be finished, and nothing in CwF gets it out of that state.** `SubtaskGate::nonterminal_children` walks `find_children` and blocks the parent on any child that has not ended (SubtaskGate.pm 147–167). D5's list of callers that skip a `'2.0'` record names inference, the task stack, hierarchy walks and sweeps, but not the gate, so the gate's behaviour is undecided. If the gate blocks, the child cannot be ended, because `cwf-set-status` refuses with 66. It cannot be removed either, because `task-workflow delete` refuses with 66 and `delete_check` needs it on top of the stack, where it now reads as corrupt. That leaves the parent blocked for good. If the gate skips, a parent closes silently over unfinished work. Fix: decide it in D5. One option is that the gate reports a v2.0 child as an unsupported blocker, naming the way out (end or delete it with v1.1.307, or remove the directory by hand). The other is to exempt `task-workflow delete` from the single-task refusal. Either way, the refusal message (or the glossary entry for exit 66) should say how to get rid of a v2.0 task, not only how to keep it. Add a fixture: a v2.1 parent with a non-terminal v2.0 child, and a gate check that gives the stated outcome.

3. **`@UNSUPPORTED` could silently read zero.** Today's `@UNMIGRATED` loop calls `detect_format` only when `pool_version()` was read (Validate/Workflow.pm 131, 137). It covers top-level nodes only, and it dies on any error that is neither a format refusal nor an unreadable directory (142). D5 adds a loop over every node but does not say whether it shares the pool guard. Detecting v2.0 needs no pool version, so if the new list rides on that guard, a pool-read failure reports "0 task(s) use the unsupported v2.0 phase-file names", which is the quiet zero the existing comment warns against. Fix: state in D5 that `@UNSUPPORTED` does not depend on `$pool`. Its every-node `detect_format` should use line 142's catch rule, with subtask refusals going to `@UNDETECTED` (or an equivalent) rather than being dropped.

```cwf-review
state: findings
findings: 3
summary: syncing the task stack on an old v2.0 task branch rewrites the same v2.0 top that the check then calls corrupt, so the stack can never be repaired; a newer parent with an unfinished v2.0 subtask can never close because the child cannot be ended or deleted and the subtask gate's handling is undecided; the validate count of v2.0 tasks may share a guard that turns a pool-read failure into a silent zero
```