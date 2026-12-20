<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 330
     Window start: 276401552df93f52d9e336dafb5b854d90e96489   Run key: 276401552df9-1797789022
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Simple: one crown_decision sub beside run_guard replaces the three copies

# Misalignment review: task 330, implementation-exec

**Subject**: the changeset ending at 8d74e462, reviewed against the alignment set. This is the first round, so there is no prior report.

**Degradation**: the set's header shows `dropped: 0` and `defects: 1`. The `applies-when` text for `central-template-pool` was truncated, so I read that file directly. Its condition is met, because the change acts on a task's phase set, and I checked the change against it. No other entry is degraded.

## What I checked

**Reuse in `.cwf/lib/CWF/TaskContextInference.pm`**
- `_is_cancelled` is built from existing owners:
  - `CWF::TaskLayout::plan_file_of` names the plan file.
  - `CWF::TaskLayout::compare` says which phase files exist.
  - `CWF::TaskState::status_get` reads each status.
- It has no directory listing, `-f` loop, type sniff or status regex of its own. That follows `.cwf/docs/abstractions/central-template-pool.md` (consumers ask `CWF::TaskLayout`), and it tests `determined` before dereferencing the lists.
- No existing helper already answers the question:
  - `CWF::TaskState::status_is_terminal` and `CWF::SubtaskGate::task_is_terminal` ask whether a step or task has ended. A lone Cancelled `a-` with absent phases has not ended.
  - `_get_all_statuses` is private, ignores off-set files, and folds unreadable files into a count.
- `%NO_WORK` is not a copy of an existing set. The terminal set includes Finished and excludes Backlog and To-Do. The percentage map puts Skipped at 100.
- Leaving the task out before ranking matches the 100% gate already in `_get_recency_signal`. The plan records why the v2.0 vote-dropping path was not reused.
- The "present plus non-absent missing" expression resembles one in `_get_all_statuses`. That is two uses with different results (names against a count), so I do not propose extracting it.

**Conventions whose condition is met**
- `docs/conventions/perl.md`: `use utf8;` is present, only core modules are used, and there is no raw I/O, shell spawn or `glob` under `.cwf/`. `use List::Util ();` with qualified calls matches `Seal.pm`, `TaskState.pm` and `PerlConventions.pm`.
- `.cwf/docs/conventions/hash-updates.md`:
  - The module's digest entry changes in the same changeset, with no `permissions` key added, which is right for a library module.
  - I have no tool to compute a digest, so I did not confirm the value. `cwf-manage validate` settles that, and f- records it as OK.
- `.cwf/docs/conventions/standing-requirements.md`: the trade-offs are stated in the named objectives.
- `.cwf/docs/glossary.md` and `phases.md`: "phase file", "off-set" and the status names are used as defined. "Cancelled task" is defined once, in `state-tracking.md`, which is also where "ended" is defined.

The remaining entries (worktrees, scratch paths, session hygiene, subagent tools, git path output, renames and so on) do not apply to this change.

**Tests**
- They use `CWFTest::Fixtures` for repos, writes, git and the permission probe, and reuse the file's own `_write_status` and `_signal`.
- `_put_task` is justified: `create_task_dir` fixes the directory name, and `create_task_chain` gives every file one status.
- `perl.md`'s `glob` rule binds `.cwf/`, not `t/`, and other tests already use `glob`.

## Findings

1. **The guard test adds a third copy of the same `$decision` closure**

   In `t/pretooluse-planning-write-guard.t`, the new subtest (lines 344-348) defines a closure that runs the guard on an Edit of `.cwf/scripts/x`, decodes the JSON and returns the permission decision or `allow`. The same closure is already in the Task 283.2 subtest (lines 296-300) and the Task 308 subtest (lines 323-327).

   The file keeps its shared steps as file-level subs (`mkrepo`, `run_guard`, `payload`, `read_log`), so this one diverges from the file's own pattern at the third use. One sub beside `run_guard`, taking `$tmp` and `$hook`, would replace all three. It would touch two existing subtests, which d- and e- said would not change, though no assertion would alter. Leaving it costs only duplication in one test file.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the production change reuses the existing phase-layout and status readers and follows project conventions; only the planning-write-guard test repeats, for the third time, a closure that reads the guard's allow/deny decision and could be one shared sub
```