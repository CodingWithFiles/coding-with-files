# Stop cancelled tasks blocking task inference - Requirements
**Task**: 330 (bugfix)

## Task Reference
- **Tracker ID**: internal-330
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/330-stop-cancelled-tasks-blocking-task-inference
- **Template Version**: 2.2

## Goal
Stop inference offering a cancelled task as the current one, while every other disagreement
still shows.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
Useful (an abandoned task stops hiding the active one) over Simple by a small margin:
inference gains one rule about which tasks count. Correct is not traded: every other
disagreement still makes the result inconclusive.

## Definitions
"Heuristic signals" are recency and progress, which search every task. "Deliberate signals"
are branch, worktree and task stack, which name one task because someone chose it.
- **Cancelled task**: its `a-` phase reads Cancelled, and every other phase file on disk
  reads Cancelled, Skipped, Backlog or To-Do. `phases.md` defines Cancelled as "Task
  abandoned or superseded", and `a-` is the one phase every task has.
  - Absent phase files do not matter: the reported stub has only its `a-`.
  - Any other phase status (Finished, In Progress, Testing, Blocked) is recorded work, so
    the task still counts.
  - A phase file on disk that cannot be read, is not a regular file, or has no recognised
    status also means the task still counts. Doubt never drops a task.
- **Ended**: as `.cwf/docs/context/state-tracking.md` ("The Task Stack") defines it.

A task abandoned part-way (`a-` Finished, `d-` Cancelled, the rest at Backlog) therefore
still counts. That is intended: it is a leftover worth showing. To settle it, close every
remaining phase, which ends the task.

## Functional Requirements
### Core Features
- **FR1**: A heuristic signal answers as if cancelled tasks did not exist: it names its best
  remaining task, or nothing if none remains. A signal a cancelled task would have won is
  not silenced, because that would hide the disagreement ranked behind it.
- **FR2**: Every other disagreement still makes the result inconclusive, and the output
  still names every candidate. This covers a task that is started and not ended, and a
  never-started one: both point at something to fix. How signals are combined does not
  change.
- **FR3**: What a deliberate signal names does not change, whatever that task's status.
- **FR4**: Completion figures, the status display, the subtask gate, phase inference and the
  planning-write guard do not change.
- **FR5**: `.cwf/docs/context/state-tracking.md` states the cancelled-task rule.

### Owner decisions (asked during this phase's review)
- An inconclusive result is useful: "it indicates we have an issue (even if it's minor)".
- Of a never-started stub and a current task with no phase In Progress, the owner chose the
  stub as the one that must give inconclusive. So stubs stay candidates, and a task with no
  phase In Progress stays conclusive, its phase taken from the newest phase file as today.
- This narrows a-, which planned to exclude never-started stubs too; a- is amended.

### Decisions on a-'s open questions
- Cancelled: defined above.
- Ties: two started tasks between phases can tie on progress, and the lower number wins.
  This stays; the other task is not ended, so showing it is wanted.
- Where the rule lives: c- decides, within FR4.

### User Stories
- **As a** CwF user **I want** an abandoned task to stay out of the way **so that** the
  status line shows the task I am on.
- **As a** CwF user **I want** every other stray task to show up **so that** I find bugs and
  leftovers in the task history.

## Non-Functional Requirements
### Performance (NFR1)
- Inference on this repo (about 360 tasks) takes no more than 10% longer than before. It
  runs on every status line refresh and guarded write.

### Security (NFR4)
The planning-write guard (off by default) allows writes to `.cwf/` and `.claude/` only on a
conclusive result naming an exec phase. This task makes some inconclusive results
conclusive, so it widens what an enforcing project allows, in two ways:
- **Guessed phase**: with no phase In Progress, the phase comes from the newest phase file,
  so a task still in planning can read as in exec. A cancelled stub could mask that by
  chance. The owner was told of this exposure, and kept the phase rule as it is.
- **Heuristics only**: with no deliberate signal, dropping a cancelled task can leave
  recency and progress agreeing, or one of them alone. That is today's outcome whenever no
  cancelled task is in the way, so it is not a new kind of result.

In both, the signal that is dropped named an abandoned task and said nothing about the
current one. No phase file is read through a symlink, and a FIFO does not block inference.

### Reliability (NFR5)
- A task whose state cannot be assessed (phase files present, none with a recognised
  status) is treated as today: kept in recency, left out of progress. A task directory with
  no phase file at all is also treated as today: it counts as never started. An unreadable
  task directory still warns once.

## Constraints
- Hash-tracked files refresh their `script-hashes.json` entries in the same commit.
- Core Perl modules only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [ ] AC1 (FR1): a task between phases, on its branch and stack, beside a lower-numbered and
      more recently touched stub holding only a Cancelled `a-`, is inferred conclusively,
      and the reported phase is its newest phase file. The test fails before the fix.
- [ ] AC2 (FR1): the same when the cancelled task has all its phase files, the rest at
      Backlog, Skipped or Cancelled.
- [ ] AC3 (FR1): each of these still counts and gives inconclusive: a Cancelled `a-` beside
      a Finished, In Progress, Testing or Blocked phase; a Cancelled `a-` beside a phase
      file that is a symlink, cannot be read, has no recognised status, or is In Progress
      but outside the task type's set; a Finished `a-` with a later phase Cancelled.
- [ ] AC4 (FR2): a started, not ended, unrelated task that wins a heuristic signal gives
      inconclusive, naming both tasks. So does a never-started stub, and so does a
      started unrelated task ranked second in a signal behind a cancelled stub.
- [ ] AC5 (FR3): a checked-out branch for a cancelled task still votes for that task.
- [ ] AC6 (FR4): the status output for this repo's tasks is identical under the old and new
      code, both run against the same checkout. The subtask gate, the guard and the
      completion functions they read are not in the changeset.
- [ ] AC7 (FR5): `state-tracking.md` states the rule once.
- [ ] AC8 (NFR1): the median time of at least 10 runs each of the old and new code, against
      the same checkout, differs by no more than 10%.
- [ ] AC9 (NFR4): with the guard enforcing, a `.cwf/` write is still denied when a started,
      not ended, unrelated task disagrees. With and without a deliberate signal, the result
      beside a cancelled task is the same as if that task did not exist. A FIFO phase file
      does not block inference.
- [ ] AC10 (NFR5): the unassessable, empty and unreadable task directories behave as before.
- [ ] AC11: `prove -rQ t/` passes; `cwf-manage validate` shows no violation.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All acceptance criteria are met; AC6, AC8 and AC11 were measured in g-.

## Lessons Learned
Ask which cases must stay inconclusive as well as which must not: the owner's answer to that
cut the scope to cancelled tasks.
