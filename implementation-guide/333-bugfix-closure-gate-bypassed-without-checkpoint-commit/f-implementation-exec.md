# Closure gate bypassed without checkpoint commit - Implementation Execution
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1 to 7 of the plan, in order.

## Step Results

### Step 1: Baseline
- **Actual**: medians of 5 at 823fe1db: checkpoint close 87.934 s, `control` 0.608 s, plain
  commit 0.582 s. Nearly all of the checkpoint close is cost that was there before, and it
  varies by several seconds, so g- also times the gate alone.
- **Deviations**: none

### Step 2: The at-commit judgement
- **Actual**: `closure` takes `findings => 1` with `end`; `_masked_same` replaces
  `_j_masked_same`; `commit_closed_refusal` added. Tests in `t/seal-closure.t`.
- **Deviations**: `task_context_at` takes optional `lower`/`rootless`, so the context at a
  commit reads seals from the same point as the HEAD context, and the two judgements agree
  (NFR3).

### Step 3: The closed reading
- **Actual**: `phase_close_state` added, `phase_closed` is its first value, `control` prints
  the cause. Read over the checkpoints branches of Tasks 326 to 332 and this branch, in a
  throwaway clone: every phase with a checkpoint commit reads as closed. Two kinds of phase
  read as not closed, both correctly: `j-`, which the squash closes, and `g-` of Task 326,
  whose branch has no `Complete testing exec phase` commit.
- **Deviations**: none

### Step 4: The commit judgement
- **Actual**: `commit_refusal` judges the three shapes. The reproducing case (TC-9) was run
  against a stand-in helper that accepts everything, and failed: the commit was made and
  HEAD moved. It passes with the code in place.
- **Deviations**:
  - `seals_judge` changed, which the plan did not list. With the plan file moved away in an
    earlier commit, the task has no origin, so the history check was skipped and a phase
    file set to 2.1 passed (TC-25). It now reads the history by the task's number when there
    is no origin. The same function serves the squash rule for tasks from before v2.2.
  - `_git`'s failure text names the real subcommand when the call starts with `-c`.

### Step 5: The helper and the hook part
- **Actual**: both written, registered, and the part installed in this repository.
- **Deviations**: the test's own `commit-msg` hook calls the fixture install's dispatcher
  directly, because the stock stub looks for the dispatcher in the repository being
  committed to. `CWFTest::PrivacyHome` also points `CWF::Seal` at the test home, so no test
  reads the owner's git configuration.

### Step 6: Docs
- **Actual**: glossary, `checkpoint-commit.md` § "Where the gate runs" and `INSTALL.md` § 4.
- **Deviations**: none

### Step 7: Validation
- **Actual**: the first full run failed in six files, all from one `validate` violation: a
  `split` on a bare newline in `CWF::Seal`. Corrected to `split /^/`. Reading the code back
  found one step missed: `commit-tree` ran without its own identity, so a commit whose
  identity came only from `git -c` could have been refused. Added, with a test.
  `cwf-manage validate` is OK.
- **Deviations**: the after-run of the timings needs committed code, so it is recorded in g-.

Changed test expectations: one, in `t/workflow-manager-control.t`, where the "not yet
committed" line now carries the cause. The two in `t/phase-closed.t` that the plan expected
to change did not need to.

The round-3 fixes to b-, c- and d- were made after those phases closed and are reviewed in
this phase's round.

### Review round 1
17 findings: 14 fixed, 3 minor ones declined (the reasons are in the reports). The ones that
mattered, each reproduced by a failing test before its fix:
- three ways past the commit-time check: a subject typed into `git commit -v`; a second
  phase file with the same name and an unreviewed letter; `implementation-guide` replaced
  by a link
- a phase closed by agent close stopped reading as closed once a later phase of its chain
  was waived. The limit decision now takes the seals of the commit being judged
- a finding deferred to `BACKLOG.md` was accepted with the entry on disk only. The file is
  now read from the commit being judged, so the entry must be committed, and retiring it
  later does not reopen the phase

`CWF::TaskState` and `cwf-claude-settings-merge` changed as a result, which the plan did not
list. The history check of Step 3 was run again with the same result.

Timings of the code before these fixes (0d3cc247), medians of 5: checkpoint close 93.693 s
(84.6 to 97.0), `control` 0.892 s, plain commit 0.590 s. g- judges them, on the final code.

### Review round 2
12 findings, all fixed. Two holes, each found by four lenses, came from round 1's own fixes:
- the message was cut at git's scissors line in every mode, so a subject below one was missed
- the check for an extra phase file was skipped when the task had two directories; renaming
  the phase file to another letter also got past

Both came from guessing, so the guesses were removed: a checkpoint subject starting on any
line of the message counts, and the phase letter comes from CwF's round table, never from a
file name. A comment character given with `-c` is now caught too, except inside a folded
subject.

### Review round 3 (the last)
7 findings: 6 to fix, 1 minor one declined. The phase closes by agent close, so the fixes are
made after its checkpoint commit and g-'s round reviews them:
- a message whose first line is only `Task`, with the rest of the subject on the next line,
  gets past the commit-time check (from round 2's rewrite)
- a checkpoint commit that removes, renames or moves its phase file gets past. d- chose
  this ("no phase file, not a checkpoint"); FR1 defines a checkpoint by its subject, so d-
  was wrong
- a line that only quotes a checkpoint subject is refused with a route that does not fit
- the glossary's closure gate entry lost the exception for `j-`
- the checks for an extra and for a misnamed phase file become one

In both of the first two the later closed reading still refuses the phase.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (g- confirms)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Both bugs are fixed: a commit that closes a reviewed phase over unreviewed work is refused
when it is made and is not read as closed later, and `control` reads a phase with nothing to
review as committed. Three review rounds; the last one's fixes go to g-.

## Lessons Learned
Round 1's fixes listed wrong shapes, and later rounds found the shapes the lists missed.
State the one accepted shape instead.
