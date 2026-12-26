# Task Context Tracking

Signal-based inference system that identifies the current task and phase from multiple environmental signals without explicit state management.

## Quick Reference - Output Formats

### Conclusive (Exit 0)
All signals agree on current task:
```
current: conclusive
confidence: correlated
task_num: 37
task_slug: fix-inconclusive-inference-output-format
phase: g-testing-exec
workflow_step: g-testing-exec
```

### Inconclusive - Uncorrelated Signals (Exit 1)
Signals disagree:
```
current: inconclusive
confidence: uncorrelated
task_nums: 14,32,37
task_slugs: retro-suggest-updating,task-tracking-inference,fix-inconclusive-output
phases: j-retrospective,j-retrospective,g-testing-exec
workflow_steps: j-retrospective,j-retrospective,g-testing-exec
candidates: 3
reasons: branch_signal,recency_signal,progress_signal
```

### Inconclusive - No Signals (Exit 3)
No signals detected:
```
current: inconclusive
confidence: no_signals
task_nums: unknown
task_slugs: unknown
phases: unknown
workflow_steps: unknown
candidates: 0
reasons: none
```

### Error - Corrupt Task Stack (Exit 2)
The task stack breaks its rule (see [The Task Stack](#the-task-stack)): no task is
inferred from it.
```
current: inconclusive
confidence: error
error: task stack: the task stack is corrupt at line 1 (an extra line below the chain). Repair it: ...
```

## The Task Stack

The one full statement of the stack's rule. Every other description points here;
the code is `CWF::TaskStack` (`.cwf/lib/CWF/TaskStack.pm`), the one implementation.

**The file.** `.cwf/task-stack`, at the top of each worktree (each worktree has its
own), uncommitted (gitignored), with its lock `.cwf/task-stack.lock`. One task per
line, named by its dirname exactly (`{task-num}-{task-type}-{task-slug}`, the
task-path element), never by its number. The first line is the bottom, the last the
top. One other line is allowed, `DETACHED`, and only as the last: it says HEAD is
detached, over the frame beneath it. A missing file, an empty one and one holding
only a newline are all the empty stack.

**The rule.** Setting aside a `DETACHED` top, the stack is **valid** when it is empty,
or when its lines equal the top task's task-path, top-level task first, and the top
has not **ended**. Ended is the subtask gate's terminality (`CWF::SubtaskGate`: every
expected workflow file present, readable and Finished, Skipped or Cancelled), so a
finished subtask that no longer blocks its parent has also left the stack. Every
other stack is **corrupt**: a top that names no task, an ended top, a missing
ancestor, an extra or duplicate line, a blank line, whitespace or a CRLF ending, or
`DETACHED` below the top. A valid stack is **out of step** when it differs from what
HEAD implies: on a task branch, that task's task-path cut after its deepest task that
has not ended; on any other branch, empty; on a detached HEAD, the stack with
`DETACHED` on top.

**What changes the stack.** It records intent, so only deliberate acts move it:

| Act | Effect |
|-----|--------|
| Creating a task (`/cwf-new-task`, `/cwf-new-subtask`) | Refused unless a top-level task meets an empty stack, or a subtask its parent on top; a subtask out of order also needs a reason ([the order](../workflow/decomposition-guide.md#parent-first-then-subtasks-in-turn)); then the branch checkout puts it on top |
| Switching branch (`git checkout`, `git switch`, `git worktree add`) | The post-checkout part (`.githooks/post-checkout.d/10-cwf-task-stack`) makes the stack what HEAD implies; a detached HEAD pushes `DETACHED` |
| Ending a task (the status write that makes it ended, through `cwf-set-status` or `cwf-checkpoint-commit`) | Pops it; refused unless it is the top |
| Deleting a task (`/cwf-delete-task`) | Refused unless it is the top; pops it as the last step, leaving `DETACHED` over the parent, as HEAD is left detached |
| `task-stack sync` | What the post-checkout part does, for when it did not run |

Nothing else moves it: a rebase, bisect or file checkout, and delete's own detach,
change it only by the `DETACHED` frame. When a rebase ends or is aborted, git fires
no hook, so `DETACHED` stays over the branch's own frame; the next checking operation
sees HEAD attached to that frame's branch (a **clean return**) and drops the sentinel.

**What each operation does with it.** Creating, ending, deleting, `task-stack push`,
`peek` and `size`, and inference check the rule first: a corrupt stack is refused
with the line number and what is wrong, never skipped or reordered; an out-of-step
stack gets a warning and the operation goes on. Inference on a corrupt stack gives
`confidence: error` (above), and the planning write guard, which needs a conclusive
answer, then refuses crown-jewel writes until the stack is repaired. `pop`, `clear`
and `list` do not check: they are how a stack is inspected and repaired. A line that
names no task is shown by its number, never its content.

**Repairing it.** Switch to your task's branch (the checkout replaces a corrupt stack
and says what it replaced), or run `task-stack sync` there. Or rebuild it by hand:
`task-stack clear`, then `task-stack push <task>` for the top-level task and each
subtask down to yours. Never edit the file directly.

**Limits.** The post-checkout part runs only where git runs CwF's hooks (`INSTALL.md`,
"4. Git hooks"); where a hook manager owns the hooks, or on a commit from before CwF's
hooks were installed, run `task-stack sync` after switching. A session is told at its
start when CwF's hooks are not running.

## Signal Overview

### Task Inference Signals

| Signal | Purpose | Weight | Example |
|--------|---------|--------|---------|
| **branch** | Current git branch name | 100 | `bugfix/37-fix-output` → task 37 |
| **worktree** | Working directory path | 95 | `~/cwf-task-37/` → task 37 |
| **state** | The task stack's top ([The Task Stack](#the-task-stack)) | 85 | `.cwf/task-stack` top `37-bugfix-fix-output` → task 37 |
| **recency** | Recently modified files | 0-90 | Task 37 modified 5min ago = 85pts |
| **progress** | Work potential (cliff function) | 0-60 | 75% complete = 45pts (strong finish) |

**Note**: Workflow Status signal removed (Task 32) - low quality, heavily correlated with Progress, caused false negatives.

### Phase Inference Signals

| Signal | Purpose | Weight | Example |
|--------|---------|--------|---------|
| **step_status** | Current step status marker | 100 | `d-implementation.md` status="In Progress" |
| **step_recency** | Most recently modified file | 0-90 | `e-testing.md` edited 2min ago = 88pts |
| **workflow_order** | Sequential step progression | 70 | a,d,e Finished → f next |
| **command_context** | Command invoked | 80 | `/cwf-testing` → e-testing-plan |

## Correlation Logic

**Correlated**: All non-null task signals agree on top task → conclusive
- Example: branch=37, recency=37, progress=37 → Task 37 (Exit 0)
- Output: Singular fields (task_num, task_slug, phase)

**Uncorrelated**: Task signals disagree → inconclusive
- Example: branch=37, recency=32, progress=14 → Multiple candidates (Exit 1)
- Output: Plural fields (task_nums, task_slugs, phases, reasons)

**No Signals**: All task signals null/unavailable → inconclusive
- Example: On main branch, no recent work, empty state → Unknown (Exit 3)
- Output: "unknown" values

## Exit Codes

| Code | Meaning | Confidence | Output Format |
|------|---------|------------|---------------|
| 0 | Conclusive | correlated | Singular fields (task_num, task_slug, phase) |
| 1 | Inconclusive | uncorrelated | Plural fields (task_nums, task_slugs, phases, reasons) |
| 3 | Inconclusive | no_signals | "unknown" values |
| 2 | Error | error | `error:` line naming what is wrong (a corrupt task stack) |

## Signal Details

**Cancelled tasks**: recency and progress leave a cancelled task out before they rank. A task
is cancelled when its `a-` phase file reads `Cancelled` and every other phase file on disk reads
`Cancelled`, `Skipped`, `Backlog` or `To-Do`; a phase file that cannot be read, or has no
recognised status, keeps the task counted. The branch, worktree and state signals still name a
cancelled task. A task abandoned after work began still counts: to settle it, set every phase
that is not `Finished` to `Cancelled` or `Skipped` (a missing phase file counts as not started).

### Progress Signal (Cliff Function)

Task progress calculation uses **work potential** (not completion percentage):
- **0-100% complete** → Linear ramp: Higher completion = higher desire to finish
- **100% complete** → Cliff to 0: No work remaining
- **Blocked tasks** → 0: Cannot progress

**Formula**:
```
if complete >= 100: work_potential = 0  # Cliff
elsif blocked: work_potential = 0       # Can't progress
elsif active: work_potential = completion_pct  # Linear ramp
else: work_potential = 10               # Fresh task baseline
```

**Examples**:
- Task 75% complete → 75% work potential → 45pts (strong momentum!)
- Task 100% complete → 0% work potential → 0pts (cliff drop)
- Task blocked → 0% work potential → 0pts (can't work)

### Recency Signal (Exponential Decay)

File modification times with exponential decay:
- 0-5 min ago → 90pts
- 5-15 min ago → 85pts
- 15-30 min ago → 70pts
- 30-60 min ago → 50pts
- 1-2 hours ago → 30pts
- >2 hours ago → 10pts

## Field Definitions

### Common Fields (all scenarios)
- `current`: "conclusive" | "inconclusive" - Can inference determine single task?
- `confidence`: "correlated" | "uncorrelated" | "no_signals" | "error" - Internal correlation status
- `candidates`: integer - Number of candidate tasks (0, 1, or N)

### Conclusive Fields (current=conclusive)
- `task_num`: single integer - The determined task number
- `task_slug`: single string - The task slug
- `phase`: single string - The inferred phase (its file name without `.md`)
- `workflow_step`: the old name of `phase`, printed with the same value until v2.1 (`v2.0.314` is the last release that prints it)

### Inconclusive Fields (current=inconclusive)
- `task_nums`: comma-separated integers or "unknown" - Candidate task numbers
- `task_slugs`: comma-separated strings or "unknown" - Candidate task slugs
- `phases`: comma-separated strings or "unknown" - Candidate phases
- `workflow_steps`: the old name of `phases`, printed with the same value until v2.1 (`v2.0.314` is the last release that prints it)
- `reasons`: comma-separated signal names - Which signals contributed candidates

## Parsing Output

**Simple regex** (all formats):
```perl
/^(\w+): (.+)$/m
```

**Comma-separated values** (plural fields):
```perl
my @nums = split /,/, $task_nums;
my @slugs = split /,/, $task_slugs;
```

**Version detection** (backward compatibility):
```perl
if ($output =~ /^current:/m) {
    # v2 format (structured)
} else {
    # v1 format (conclusive only)
}
```

## Implementation

**Module**: `.cwf/lib/CWF/TaskContextInference.pm`
- `infer_task_context()` - Main entry point, returns context hash
- `get_all_signals()` - Collects all task inference signals
- `correlate_signals()` - Determines correlation status
- `format_output()` - Formats structured output for all scenarios

**Wrapper**: `.cwf/scripts/command-helpers/task-context-inference`
- Calls TaskContextInference.pm module
- Sets exit code based on confidence (0/1/3)
- Outputs formatted result to stdout

**Skills**: `/cwf-current-task` - the task stack and task context inference

## References

- **Task 32**: Initial implementation of signal-based inference system
- **Task 37**: Added structured output format for all scenarios (conclusive, inconclusive, no_signals)
- **Design docs**: `.cwf/docs/design/` (detailed signal specifications, scoring algorithms)
