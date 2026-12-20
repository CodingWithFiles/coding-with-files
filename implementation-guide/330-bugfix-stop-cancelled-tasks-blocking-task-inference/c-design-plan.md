# Stop cancelled tasks blocking task inference - Design
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Make the recency and progress signals answer as if cancelled tasks did not exist (b- FR1),
changing nothing else.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `.cwf/lib/CWF/TaskContextInference.pm`: changes. One private predicate, and one condition
  in each heuristic signal's collecting loop. Useful, for about ten lines.
- `state_done` and `state_achievable` in `.cwf/lib/CWF/TaskState.pm`: stay. The subtask gate
  and status display read them, so a change there would reach further for no gain.
- Their tests: `t/taskcontextinference.t` gains subtests; none is changed or removed.
  `t/planning-guard.t` and the guard's hook test stay.
- `.cwf/security/script-hashes.json`: changes, one digest.
- `.cwf/docs/context/state-tracking.md` (not named by a-, added by b- FR5): changes. The
  rule is stated once, in "Signal Details".

### D1: a predicate in the inference module
- **Decision**: a private `_is_cancelled($task_dir)` in `TaskContextInference.pm` answers b-'s
  definition. Both heuristic signals call it.
- **Rationale**: the rule is about who may be a candidate, and only inference asks that.
  Nothing else in CwF needs the answer.
- **Trade-offs**: Simple over a shared home in `TaskState.pm`. If a second caller appears,
  moving one function is cheap.

### D2: leave the task out before ranking
- **Decision**: a cancelled task never enters a signal's candidate list, as recency already
  does with finished tasks.
- **Rationale**: the signal then names its next-best task, which FR1 requires. Dropping the
  vote in `correlate_signals`, as the v2.0 rule does, would silence the signal and hide what
  ranked second.
- **Trade-offs**: Correct over reuse of the v2.0 path.

### D3: reuse the existing readers, and let doubt fail towards counting
- **Decision**: which phase files exist comes from `CWF::TaskLayout::compare`: `present`,
  `off_set`, and every `missing` entry whose reason is not `absent`. Each file's status comes
  from `CWF::TaskState::status_get`. The task is cancelled only if its `a-` reads exactly
  `Cancelled` and every file reads one of `Cancelled`, `Skipped`, `Backlog`, `To-Do`.
- **Rationale**: `status_get` reads through `CWF::IO::read_text`, which opens without
  following a symlink or blocking on a FIFO, and gives `Unknown` for a file that is not
  regular, unreadable, not UTF-8 or without a status. `Unknown` is not in the list, so each
  doubtful case counts the task with no branch of its own. The same holds for a status a
  project adds to its own list. A layout that cannot be determined is "not cancelled".
- **Trade-offs**: Correct and Simple together; the cost is reading each file separately.

### D4: ask only about tasks still in the running
- **Decision**: the predicate runs after the checks that already drop a task: 100% done for
  recency, no work potential for progress.
- **Rationale**: nearly every task in a long-lived project is finished, so only the few that
  remain are read again. This keeps NFR1 without a cache.
- **Trade-offs**: Efficient at no cost to the others; the order of two independent
  conditions does not change the result.

## System Design
### Component Overview
- **`_is_cancelled`**: one task directory in, yes or no out. No output and no state.
- **`_get_recency_signal`, `_get_progress_signal`**: skip a task the predicate names.
- **`correlate_signals`, deliberate signals, `_infer_phase`, guard**: unchanged.

### Data Flow
1. A heuristic signal lists every task and drops those with no work left, as today.
2. It drops the cancelled ones among the rest.
3. It ranks what remains; if nothing remains, the signal is null, as today.
4. `correlate_signals` compares the signals' top tasks, as today.

## Interface Design
- No public function, output field, configuration key or exit code changes.
- The verbose output no longer counts cancelled tasks in "top of N".

## Constraints
- `compare` may warn about a directory it cannot read. Both signals already call it for the
  same directories through `state_done`, and it warns once per directory, so there is no new
  warning.
- The `a-` file is the one `CWF::TaskLayout::plan_file_of` names, so no file name is fixed in
  the rule, and a v2.0 task's `a-` is found too. It is read first, and the other files only
  when it reads Cancelled. (A v2.0 task is never chosen either way: its
  vote is dropped after ranking.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [ ] Design review completed
- [ ] Integration points verified: both signals, `compare`, `status_get`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. Only inference changed; the completion measurements, the gate and the guard
were not touched.

## Lessons Learned
Leaving a task out before ranking is not the same as dropping its vote afterwards: the second
would also hide the task ranked below it.
