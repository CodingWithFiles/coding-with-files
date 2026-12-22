# Closure gate bypassed without checkpoint commit - Requirements
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

## Goal
Define what must hold so that (1) a commit cannot close a reviewed phase that the
closure gate would refuse, whichever command makes it, and (2) a phase that closed
correctly with nothing to review reads as closed. See `a-task-plan.md` § Goal.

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
Correct over Efficient, by a wide margin: every checkpoint or squash commit pays one more
closure judgement (FR1, FR3, NFR1), and every `workflow-manager control` call pays one
judgement at a past commit (FR6), so that "closed" means the same whichever command made
the commit. Correct over Simple, a little: the judgement now runs at commit time and at
a past commit as well as in the helpers. No task-specific weighting factors.

## Functional Requirements
Terms:
- A *reviewed phase* is a phase of a v2.2 task that closes only on a review round's seal
  or the owner's waiver (in code, `CWF::TaskState::keeps_rounds`).
- A *checkpoint commit* is a commit whose subject is a phase's checkpoint subject
  (`Task <num>: Complete <phase stem, spaced> phase`, e.g. `Task 333: Complete
  requirements plan phase`, as `cwf-checkpoint-commit` writes it). It is
  what closes a phase; a phase file's Status is set Finished earlier, in the work under
  review, and setting it is not a close.
- A *squash commit* is a commit that adds a top-level task's directory, one that none of
  its parents holds at that path, with `j-retrospective.md` Finished: the test the closed
  reading already applies to a squash, which no format header can declare away (c-
  security-1). A directory for the same number elsewhere does not change that, so
  renaming a finished task's directory is refused too (d- robustness-3). A task is before
  v2.2, and its squash left alone, only when the commit's tree is its checkpoints
  branch's tip and that branch's history never gave it a 2.2 header; otherwise the squash
  is judged, so one with no checkpoints branch, or an unrelated one, is refused. A
  subtask's squash is not one: seals cannot verify it
  today (backlog: "A subtask's squash commit never verifies"), it never reads as closed,
  and its parent's exec chain reviews its work.
- The *closure gate* is the judgement `cwf-checkpoint-commit` and `cwf-set-status` apply
  today (glossary, `closure gate`). Its meaning does not change in this task.

### Core Features
- **FR1 — Refuse a checkpoint commit the gate would refuse.** A checkpoint commit for a
  reviewed phase, made with `git commit` (including `--amend`, `-a`, a pathspec, and a
  merge commit) with the repository's CwF git hooks active, is refused when the closure
  gate refuses that phase. The check is a CwF `commit-msg` hook part (glossary, `hook
  part`), beside the privacy part, so the message is known. It judges the commit as a
  child of HEAD: git gives a hook no sign of `--amend` (tested: no variable, and
  prepare-commit-msg reports `message` for `--amend -m`). Decision (owner, 2026-12-22,
  in session): judge as a child of HEAD; an amend accepted there can only read as not
  closed under FR6, never closed over unreviewed work, and the docs name it. The
  refusal names the phase with the gate's cause and route, the words
  `cwf-checkpoint-commit` prints.
  - AC: a plain `git commit` with f-'s checkpoint subject over code changed since f-'s
    last seal is refused with "work changed since the last review or waiver"; the same
    commit after a passing round is accepted.
  - AC: one test per other cause class the gate gives: untracked work under review,
    unresolved findings on the tip seal, the round limit.
  - AC: refused too for `git commit -a`, `git commit <pathspec>` and `git commit --amend`
    of an accepted checkpoint commit that adds unreviewed work.
  - AC: every case FR1 accepts, other than an `--amend`, reads as closed under FR6 once
    committed; a review seal reworded into a checkpoint subject with `--amend` reads as
    not closed under FR6.
- **FR2 — What the gate reads is what is committed.** The gate judges the working tree,
  the index and untracked files together, as it does today; a checkpoint commit is also
  refused when a record the gate reads to judge findings or the round limit (the phase
  file, the round's records) differs between the commit being made and the working tree.
  - AC: a flag recorded in the working tree but not staged, so the commit would carry an
    unresolved round, refuses the checkpoint commit.
- **FR3 — The squash.** A squash commit is accepted exactly when the squash judgement
  `checkpoints-branch-manager verify` applies after it would accept it, message included;
  otherwise it is refused with that judgement's cause.
  - AC: the squash of a correctly closed task is accepted; refused when its tree differs
    from the checkpoints branch tip, when its subject is not `Task <num>: <title>`, and
    when its message carries a `CwF-Seal` trailer.
- **FR4 — A commit cannot take its task out of review.** For a task that is v2.2 in HEAD,
  a commit is refused when it removes a phase file's `Template Version`, or changes it to
  a format whose reviewed phases keep no review rounds, or to one CwF does not recognise.
  A change to a newer format that keeps rounds is accepted. Format is judged from HEAD
  and the commit. Deleting or moving a phase file is outside FR4; FR6 reads such a phase
  as not closed.
  - AC: a commit that sets f-'s header to 2.1 and carries f-'s checkpoint subject over
    unreviewed work is refused; made past the check, FR6 reports f- as not closed.
  - AC: a header change to a newer format that keeps rounds is accepted.
- **FR5 — Leave other commits alone.** A commit that is neither a checkpoint commit nor a
  squash commit, and changes no `Template Version`, is not refused by this check. Work
  commits that set Status Finished (`cwf-seal work`), seals and `cwf-checkpoint-commit`'s
  own commits are accepted whenever they are today; NFR4 alone can refuse one, and only
  when it may be a checkpoint, squash or format-change commit.
  - AC: the existing test suite passes unchanged; the full b- flow (work commit with
    Status Finished, review round, seal, flags, fix round, checkpoint) passes at every
    step and b- reads as closed afterwards.
- **FR6 — "Closed" means the gate accepts it at that commit.** A reviewed phase reads as
  closed (to `workflow-manager control`, `cwf-checkpoint-commit` and any other caller of
  that judgement), whether or not the hooks are installed, when, and only when, the
  newest checkpoint commit of that phase on HEAD's first-parent history, or the task's
  squash commit, is one the closure gate accepts at that commit: every check the gate
  makes, the work as that commit holds it and the records (phase file, round records,
  flags) as they stand now. Decision (owner, 2026-12-22, in session): records as they
  stand now; FR2 makes them equal to the commit's when it is made, and a later edit to a
  closed round's records is visible in history.
  The task's format there is judged from history as seals already judge it
  (`CWF::Seal::seals_judge`, `first_v22`), with the same cause and route, so a header
  downgrade that got past FR4 still reads as not closed.
  - AC: a task whose g- range is empty, closed by `cwf-checkpoint-commit`: `control
    --current-phase=g-testing-exec` names the next phase, not "Finished but not yet
    committed".
  - AC: a checkpoint commit made past the check (`--no-verify`, or plumbing) over
    unreviewed work, and one made over a round with unresolved findings, leave `control`
    reporting the phase as not closed.
  - AC: a phase closed by a plain `git commit` that FR1 accepted reads as closed.
- **FR7 — CwF offers no way around the check.** No CwF option, environment variable or
  config key skips it. The routes git itself offers are documented as the remaining gap
  at commit time: `--no-verify`; `core.hooksPath` changed, unset or overridden with `-c`;
  plumbing (`commit-tree` and `update-ref`); `rebase`, `cherry-pick` and `am` replaying a
  commit; a fast-forward to a commit made elsewhere; an `--amend` that rewords a commit
  into a checkpoint subject; an `--amend` of a squash; a checkpoints branch replaced by
  one whose headers never read 2.2 (which FR6 does not catch); a comment character set
  with `-c`
  that hides the subject; and an edit to the gate or hook
  files that also rewrites their recorded hashes. FR6 catches each of them afterwards,
  except the replaced branch and an edited gate; the docs
  say so.
  - AC: the glossary's `closure gate` entry and `.cwf/docs/skills/checkpoint-commit.md`
    § "The closure gate" say where the gate runs (both helpers, commit time, and the
    closed reading), list these routes, and say what FR6 catches afterwards.

### User Stories
- **As the** repository owner **I want** a phase closed only over reviewed or waived
  work, whichever command the agent used to commit **so that** the review record means
  what it says.
- **As an** agent driving the workflow **I want** `control` to name the next phase after
  a correct close **so that** I do not stop on a false "not committed".

## Non-Functional Requirements
### Performance (NFR1)
- Measured as the median of 5 runs, on this repository, at the Baseline Commit
  (823fe1db, before the change) and at the task's tip, for the same three operations: a
  `cwf-checkpoint-commit` close of a phase, a plain commit that is neither checkpoint nor
  squash, and one `workflow-manager control` call. A gate run is timed as the median of 5
  runs of the closure judgement alone on the same state.
- A plain commit takes no more than 0.2 s longer than at the baseline. A checkpoint
  commit and a `control` call each take no more than one gate run longer.

### Usability (NFR2)
- A refusal says which phase, why, and what to do, in plain words, on stderr, with a
  non-zero exit.

### Maintainability (NFR3)
- The commit-time refusal, `cwf-checkpoint-commit` and `control` never disagree on
  whether a phase may close or has closed, for the same content.
- New behaviour has tests in `t/`; hash-tracked files get their hash refreshed in the
  same commit.

### Security (NFR4)
- Fail closed, within scope. A commit is in scope when its subject begins
  `Task <num>:`, when it stages a path shaped like a phase file under a task directory,
  or when it has the squash shape; it leaves scope when HEAD and the commit both show
  the task is not v2.2, or when a subject names a task with no directory in either
  (unless the commit has the squash shape). A failure to decide scope counts as in
  scope. A commit in scope that is, or may be, a checkpoint, squash or format-change
  commit is refused, with the cause and a repair route, on any failure in the check or
  the gate; other commits in scope are not refused by a failure. A commit out of scope
  is never refused by this check.
  - AC: a work commit with a `Task <num>:` subject that stages no phase file passes
    while a phase file elsewhere in the task is unreadable; a checkpoint commit is
    refused when the gate dies, and when format detection fails for a staged phase
    file; a `Task 9999: …` commit in a repository with no task 9999 passes.
- No path, subject or report text from the repository reaches a shell unquoted.

## Constraints
- Perl core modules only. No installation step for users beyond the git hooks INSTALL.md
  § "4. Git hooks" already sets up.
- The commit-time check (FR1–FR4) needs CwF's hooks; without them commits behave as
  today. FR6 applies with or without hooks. Tasks before v2.2 behave as today.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one judgement, applied
      at commit time (FR1–FR4) and read back afterwards (FR6).
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly; they share code and
      tests.

No signals triggered.

## Acceptance Criteria
- [x] AC1: FR1–FR5 tests pass: refused and accepted checkpoint commits (each cause class,
      `-a`, pathspec, amend), unstaged records, the squash cases, the header downgrade,
      the full b- flow untouched.
- [x] AC2: FR6 tests pass: empty-range close reads as closed; closes past the check over
      unreviewed work or unresolved findings do not.
- [x] AC3: FR7's docs updated in both places.
- [x] AC4: NFR1 timings recorded against the baseline and within bounds; NFR4's scope
      tests pass.
- [x] AC5: full suite passes; `cwf-manage validate` OK.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Three review rounds, all findings applied: round 1 (19) reshaped FR2 and FR5; round 2
(9) moved the close from a Status change to the checkpoint subject and squash shape;
round 3 (8, at the limit, agent close) added the amend parents, the format rules and
NFR4's scope limits. The round-3 fixes were made after the checkpoint commit; the c-
review covers them.

## Lessons Learned
Defining a checkpoint by its subject alone was right: d- narrowed it, and that was a bypass.
