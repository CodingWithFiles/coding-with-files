# Speed up phase close and test runs - Requirements
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2

## Goal
State what "faster" must mean for a phase close, `validate` and the test suite, and what must not change.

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
Correct over Efficient, by the full 30×: these are gates, and a faster gate that passes what it
should refuse is worth nothing. Simple over Efficient by about 10×: once the repeated work is
gone, further speed is not worth machinery that a reader has to understand.

## Baseline
Every count and close timing is taken on one fixed state: a temporary clone at Task 333's commit
`7fbaf7e6`, restored before each run, in which that task's d- phase is closed. The count depends
on the state, because it grows with the number of tasks and of the open task's seals.

To build it: clone with every branch (only Task 333's checkpoints branch holds `7fbaf7e6`), check
that commit out on the task's branch, put `.cwf` and `.githooks` from the code under test over it
and commit them, take the task's `plan-reviews` from `471518ca`, and set `core.hooksPath` to
`.githooks`, without which the commit-time gates do not run. The code under test is `09afcf2e`
for "before" and the final code for "after". The counts below were traced at `172d042a`, whose
`.cwf` and `.githooks` are the same as `09afcf2e`'s. `validate` alone is counted and timed on the
same state, after the close.

| | git calls | different | time, machine idle |
|---|---|---|---|
| Closing the phase, in all | 9,581 | | 84 to 96 s |
| of which the close's own gates | 166 | 51 | not measured apart |
| of which the `cwf-manage validate` it ends with | 9,415 | 1,565 | not measured apart |
| Suite, `prove -r -j16 t/` | – | – | about 124 s, 691 CPU-s (Task 319) |

"Different" compares the arguments only, so it is a lower bound: the same arguments can be
another question under another environment. The two processes share no answers, so about 1,620
is the floor for the whole close without reading less. The times are provisional until measured
as NFR1 says. Three questions make up most of the repeats: the common git directory (3,036
calls), one listing of the whole task history (175), and the open task's seals, read again for
each of about 174 task files.

## Functional Requirements
### Core Features
- **FR1**: Within one process, CwF does not repeat a git question for each task or each commit
  when the answer cannot have changed. A few cheap repeats are fine; the counts below decide.
  - Acceptance: a close makes at most 2,500 git calls and `validate` at most 2,000, counted on the
    Baseline's fixed state.
  - Acceptance: a test in the suite shows that calls about the repository as a whole do not
    increase when a fixture's tasks are doubled.
- **FR2**: Every gate gives the answer it would give if it had asked git afresh.
  - An answer fixed by full object ids may be reused at any time.
  - An answer that depends on `HEAD` or another ref, the index, the working tree, config or the
    environment is reused only inside one read-only operation, never across a write.
  - Where a directory's repository is may be reused for that directory and those git location
    variables.
  - Where answers are looked up by question, two calls are the same question only when
    arguments, directory, environment changes, input and error handling all match. In every
    case a read hardened against replace refs, grafts or an inherited `GIT_DIR` never takes its
    answer from one that is not.
  - The answers CwF already keeps for a whole process are covered too, when they come from git or
    depend on which repository is asked. The design lists them all and keeps or changes each, with a
    reason; known ones are `%HISTORY_V22` in `CWF::Seal`, the memo in
    `CWF::PhaseSetHistory::_historical_set` and `$_config_cache` in `CWF::WorkflowFiles`.
  - Acceptance: for each reused answer the design names which of these changes it depends on, and
    a test in one process checks, makes that change, then checks again: a new commit; `HEAD`
    moved to an existing commit; a file edited; a file staged; the working directory changed;
    another repository; an inherited git location variable; a plain read before a hardened one
    with a replace ref in place; config or another ref changed. Each fails when the earlier
    answer is reused. Each answer is tested once, where it is kept, and also through a gate when
    `HEAD`, another ref, the index or the working tree can change it. A change no reused answer
    depends on is listed as such in the design.
- **FR3**: `validate` prints the same lines and exits with the same status as before, and a close
  refuses what it refused before, with the same exit code and message.
  - Acceptance: old and new code, each installed with its own hash manifest, run against the
    Baseline's fixed clone and print the same output. The only difference allowed is a line about
    a file this task changed.
  - Acceptance: the same for one violation of each kind that `validate` reports from a validator
    whose git reads change, and for one refusal by each gate of a close whose git reads change,
    directly or through a shared helper. The gates are those `cwf-checkpoint-commit` runs, an open
    subtask and a check that could not run included. An existing test that asserts the exit code
    and message counts; missing ones are added.
- **FR4**: Every test that runs today still runs, with the same assertions.
  - Acceptance: before and after, compared by count and not as a set: how often each subtest name
    occurs, the assertions in each, and the assertions outside any subtest for each original
    file against the files it became. No new skip. Any difference is named in f- with the reason.
- **FR5**: The documented way to run the suite is parallel, once it is shown to be safe.
  - Acceptance: no test file writes anything in the real repository, its `.git` included, or a
    fixed path that another test file reads or writes. Any exception is named in f-.
  - Acceptance: `CLAUDE.md` gives the parallel command, with a job count for this project.
    `.cwf/docs/conventions/shell-hygiene.md`, which ships to other projects, tells the reader to
    use the project's own documented command and fixes no job count.

### User Stories
- **As** the developer **I want** a phase to close in seconds **so that** eight closes do not
  cost me a quarter of an hour in each task.
- **As** the developer **I want** the checks to do less work, not the same work on more cores,
  **so that** they are bearable when the machine is busy.

### Backlog entries covered
- "Closing a phase takes about 90 seconds, mostly repeated git calls": completed here.
- "Profile the slow test files and speed them up": completed here.
- "Split the slowest test files so the parallel suite stops waiting on one": completed here if
  the suite target is met, by splitting or otherwise.
- "Run the test suite under several environments in parallel, one worktree each": stays open;
  FR5 answers its question about `prove -j`.

## Non-Functional Requirements
### Performance (NFR1)
- Closing a phase, and `validate`: at most a third of the elapsed time before. Neither uses more
  cores to get there.
- The suite at `-j16`: at most half the elapsed time before, and at most three quarters of the
  CPU time, so that splitting files alone does not meet it.
- Measured as the median of three alternated pairs, baseline commit against final code, with
  nothing else running. The baseline times are measured in the same runs. Git call counts need
  no idle machine, so they are the primary measure.

### Usability (NFR2)
- No new option, setting or command is needed for a faster close or `validate`.

### Maintainability (NFR3)
- Each remembered answer has one home, beside the code that owns the question, which says what
  makes it safe to reuse. An answer passed down within one operation is preferred to one kept
  for the whole process.
- Net new production code is a goal of under 150 lines.

### Security (NFR4)
- No check is skipped, sampled, made optional or moved out of the close.
- Nothing remembered outlives the process: no cache file, and nothing read from the environment.
- A failed git call is never reused as an answer. Failed means it could not run, was killed, or
  gave an exit code its caller does not accept as an answer; an exit code that is the answer,
  such as "not an ancestor", may be reused under FR2.
  - Acceptance: for each reused git answer, the existing ones included, a test where git fails
    once shows the caller reporting the failure. For an answer kept beyond one operation, it also
    shows the next identical question asking git again.

### Reliability (NFR5)
- The suite passes in three parallel runs of the final code (NFR1's runs count), and any file
  that was split or had its set-up shared also passes when run alone.

## Constraints
- Core Perl modules only, and the oldest git CwF supports.
- Until the machine is otherwise idle: one heavy command at a time, `prove` at `-j4` or less,
  and no elapsed-time or CPU-time measurements.
- Hash-tracked files get their hash refreshed in the commit that changes them.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, two concerns
- [ ] **Risk**: no; FR2 is covered by tests
- [x] **Independence**: yes, test files could be done separately

One signal, so no subtasks.

## Acceptance Criteria
- [ ] AC1: git call counts meet FR1, and its doubling test passes
- [ ] AC2: each FR2 test fails when an earlier answer is reused, and passes on the code
- [ ] AC3: `validate` and the close's refusals are unchanged (FR3)
- [ ] AC4: no test or assertion is lost (FR4), and the parallel command is documented (FR5)
- [ ] AC5: NFR1's times, measured on an idle machine; if it is not idle in time, the owner
      decides whether the task waits
- [ ] AC6: the failed-call tests (NFR4) pass, and the suite passes as NFR5 says

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every requirement is met but NFR1's CPU figure for the suite (0.80, target 0.75), accepted by the owner.

## Lessons Learned
The CPU target was set before knowing where the suite's CPU time goes. A profile by file first would have
shown that one tool, not the test fixtures, holds most of what was left.
