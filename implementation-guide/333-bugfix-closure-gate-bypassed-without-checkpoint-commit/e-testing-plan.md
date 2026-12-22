# Closure gate bypassed without checkpoint commit - Testing Plan
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

## Goal
Show that no `git commit` form closes a phase the gate refuses, that a phase closed with
nothing to review reads as closed, and that every other commit is left alone
(`b-requirements-plan.md` FR1–FR7, NFR1–NFR4).

## Test Strategy
### Test Levels
- **Unit**: `CWF::Seal` functions called directly on fixture repositories
  (`t/seal-closure.t`, `t/phase-closed.t`, the first half of `t/commit-closure.t`)
- **Integration**: real `git commit` through the dispatcher, hook part 16 and the helper
  (`t/commit-closure.t`)
- **System**: this task's own commits from f- on, made with the part installed; the full
  suite
- **Acceptance**: each acceptance criterion in b- has a case below

### Test Coverage Targets
- Every refusal cause in Step 4 of d- has a case that matches the cause on stderr
- Every accept rule (FR5, NFR4 scope) has a case
- Every gap closed by a c- or d- review finding has a case
- The existing suite passes. Three existing expectations may change, each because FR6
  changes the reading: `t/phase-closed.t` ("a g- subject with no own seal", "checkpoint
  commit above an own seal") and `t/workflow-manager-control.t` ("a subject with no own
  seal"). Any other changed expectation is a defect until explained in f-

**Every refusal case (R)** asserts four things: `git commit` fails, HEAD did not move, the
index is unchanged, and stderr holds the expected cause. Each has an accepted twin (A) in
the same fixture that differs only in the fault, so a broken fixture or an early die
cannot pass it.

## Test Cases
### Functional Test Cases
**The closure judgement at a commit (FR6, NFR3): `t/seal-closure.t`**
- **TC-1**: `findings => 1` without `end`
  - **Given** a task context; **When** `closure` is called with `findings` alone; **Then** it dies
- **TC-2**: findings are judged at a past commit
  - **Given** a commit whose tip round has an unflagged finding; **When** judged there;
    **Then** refused, and accepted once flagged
- **TC-3**: the own-file mask
  - **Given** a tip seal on a plan phase; **When** only that phase file's Status line
    changes; **Then** it closes, at a commit and in HEAD mode. A change to another line, or
    to another plan phase's file, refuses

**The closed reading (FR6): `t/phase-closed.t`, `t/workflow-manager-control.t`**
- **TC-4**: the Medium bug
  - **Given** a phase with an empty range, closed by `cwf-checkpoint-commit`; **When**
    `control` runs; **Then** it names the next phase
- **TC-5**: a close made past the hook
  - **Given** a checkpoint commit made with `--no-verify` over changed work, and one over an
    unflagged finding; **When** read; **Then** `(undef, cause)`, the cause names the path or
    the finding, and `control` prints it
- **TC-6**: reopening
  - **Given** a phase closed at C, then a later passing seal of it; **When** read; **Then**
    not closed, with "reopened it"; closed after a second checkpoint. A newer seal of
    another phase does not reopen it
- **TC-7**: the return shape
  - **When** `phase_close_state` is called in list context in every case above, and for a
    v2.1 task, a phase with no chain and one with no checkpoint; **Then** always two values
- **TC-8**: a header downgrade that got past the hook reads as not closed

**Checkpoint commits (FR1, FR2): `t/commit-closure.t`**
- **TC-9** (R, seen to fail before the code exists): f-'s checkpoint subject over code changed
  since its last seal, by plain `git commit`. Cause: "work changed since the last review or
  waiver". A: the same commit after a passing round
- **TC-10** (R): one case per other cause: an untracked file under review; an unflagged finding;
  an owner condition at the round limit
- **TC-11** (R): TC-9's fault by `-a`, by a pathspec that hides unreviewed work already in HEAD,
  by `--amend` of an accepted checkpoint, and by a merge commit
- **TC-12** (R): records that differ from the commit: an unstaged flag; an untracked record;
  an ignored, untracked record; a change under `assume-unchanged`, and under `skip-worktree`
- **TC-13** (R): `git add -N` of a record and of a file under review, each plain, under
  `skip-worktree` and under `assume-unchanged`; and a tracked file under review moved, then
  its new name added with `-N`
- **TC-14** (R): two directories for the task's number
- **TC-15** (R): the checkpoint subject folded over two lines; and hidden behind a comment
  line that git strips
- **TC-16** (R): the index's a- header reads 2.2 while the working tree's reads 2.1
- **TC-17**: agreement (NFR3)
  - **Given** each accepted case except `--amend`; **When** the commit is read with
    `phase_close_state`; **Then** closed at that commit. A review seal reworded into a
    checkpoint subject by `--amend` reads as not closed

**Squash commits (FR3)**
- **TC-18** (R): the tree differs from the checkpoints tip; the subject is not `Task <num>:
  <title>`; the message has a `CwF-Seal` trailer; the headers are downgraded. A: a good squash
- **TC-19** (R): the exemption cannot be bought: no checkpoints branch; one at HEAD; one with
  only an unrelated commit; a task with no `a-task-plan.md` in its history
- **TC-20** (R): an earlier commit planted `docs/<num>-chore-x/`
- **TC-21**: the printed route works
  - **Given** TC-19's missing branch, refused after a soft reset; **When** the route is
    followed step by step; **Then** the squash is accepted
- **TC-22** (A): a v2.1 task's squash, on a branch with history and on an unborn one; a
  subtask's squash; a `--no-ff` merge and an octopus merge that bring in a good squash

**Format changes (FR4)**
- **TC-23** (R): a phase file's version removed, set to 2.1, set to an unknown one; the file
  replaced by a symlink. A: the header left alone
- **TC-24**: a newer format that keeps rounds
  - **Given** such a version added to the round rules for the test only; **When** a header
    moves to it; **Then** accepted
- **TC-25** (R): the two-commit downgrade: move `a-task-plan.md` away, then set the phase to
  2.1 under its checkpoint subject. Only the second commit is refused

**Commits left alone (FR5)**
- **TC-26** (A): `cwf-seal work` with Status Finished, a round's seal, a waiver, and
  `cwf-checkpoint-commit` for a plan phase and an exec phase, as one full b- flow that ends
  with b- read as closed
- **TC-27** (A): `Task 9999: …` with no such task; a first commit in an unborn repository that
  adds a phase file; a v2.1 task's f- checkpoint; an a- or e- checkpoint

**Docs and options (FR7)**
- **TC-28**: the helper takes `--message` only; any other option exits 2
- **TC-29**: the glossary, `checkpoint-commit.md` and `INSTALL.md` § 4 say where the gate runs
  and list every gap in b- FR7 and c- § "Gaps the docs name" (read by eye in g-)

### Non-Functional Test Cases
- **Performance (NFR1)**, TC-30: Step 1's script, before and after, medians of 5. A plain
  commit costs at most 0.2 s more; a checkpoint close and a `control` call at most one gate
  run more
- **Security (NFR4)**:
  - TC-31 (R): a die inside the judgement, and failed format detection for a staged phase
    file, each refuse a checkpoint commit
  - TC-32 (A): a work commit with a `Task <num>:` subject passes while another phase file of
    the task is unreadable
  - TC-33 (R): a modified helper, and a modified module, exit 2 and refuse. The accepted cases
    run the real helper with the templates present, so a module missing from its list fails here
  - TC-34: a path holding a space, a quote, a `$` and an escape byte under review is refused
    with a cause that prints it safely, and nothing in it runs
- **Usability (NFR2)**, TC-35: each refusal names the phase or task, the cause and one route; a
  structured refusal prints its own route, never two
- **Reliability**, TC-36: with the index lock held, the refusal carries git's own message; a
  lock released within the retry is accepted
- **Exit codes**: direct helper runs give 0, 1 and 2, which `git commit` hides

## Test Environment
### Setup Requirements
- Throwaway repositories from `CWFTest::Fixtures`, with `isolate_git`, so no developer git
  config or `~/.cwf` is read (`CWFTest::PrivacyHome`)
- A small install built from `CWFTest::GitHooks`: the dispatcher, part 16 only, every
  helper and module, the whole templates tree, `cwf-privgrep` with its rules, and hashes
  recorded for all of them
- TC-32 and any other permission case is skipped, by name, when run as root
- No database is involved

### Automation
- `prove -rQ -j16 t/`, run in the background; `cwf-manage validate`
- TC-29 and TC-30 are run by hand in g- and recorded there

## Validation Criteria
- [x] TC-1 to TC-36 pass, and TC-9 was seen to fail first
- [x] The full suite passes, with only the named expectations changed
- [x] NFR1 medians recorded against 823fe1db and within bounds
- [x] `cwf-manage validate` OK
- [x] This task's own commits from f- on pass through the installed part

## Decomposition Check
No signals triggered: one new test file and additions to three.


## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-36 pass; see g-.

## Lessons Learned
Pairing each refusal with an accepted twin kept broken fixtures from passing as refusals.
