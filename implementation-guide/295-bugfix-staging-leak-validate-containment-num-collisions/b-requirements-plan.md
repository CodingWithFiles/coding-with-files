# Staging leak, validate containment, num collisions - Requirements
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what "fixed" means for the three defects in `a-task-plan.md` § Goal: the
intent-to-add staging leak, a validator die silencing `cwf-manage validate`, and
task-identifier collisions at creation. `fix-security` quarantine stays out of scope
(owner decision, parked).

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### A. Intent-to-add staging leak
Context: `security-review-changeset` stages untracked files in the **live** index with
`git add -N` and undoes it at exit. Today an undo that fails (e.g. a background git
holding `index.lock`) warns once and exits 0, leaving the entries staged;
`cwf-checkpoint-commit` then commits the whole index. SIGKILL skips the undo entirely.

- **FR1 — The live index is never changed.** A run of `security-review-changeset` leaves
  the live index byte-for-byte as it found it, on every exit path, SIGKILL included. The
  changeset it reports is unchanged: the same files (untracked ones included), the same
  line counts and the same cap decision as today. Any temporary state it needs lives under
  the task's scratch directory, never in the working tree.

  *Changed at requirements review (improvements finding 1):* the first draft required a
  bounded retry of the undo, a loud failure naming leaked paths, and a
  `cwf-checkpoint-commit` refusal as a SIGKILL backstop. Not touching the live index at all
  removes the undo, so all three are no longer needed. Verified in a throwaway repo: a
  copied index given the same `add -N` yields the same `--numstat` output, and the live
  index keeps the file untracked (probe script `ita-probe.sh` in this task's scratch
  directory, not committed).

### B. Validator containment in `cwf-manage validate`
Context: `cmd_validate` runs the two Security validators unguarded (`cwf-manage:834-837`),
then `_validate_tree` runs Consistency and Workflow unguarded and builds the remaining
validators into one list with no containment (`cwf-manage:977-989`). One die abandons the
report. The phase-set history check already shows the contained shape (an `internal-error`
violation, `cwf-manage:908-930`).

- **FR2 — One validator's failure costs only that validator.** When any validator fails,
  every other validator still runs and reports, and the failed one is reported as a
  violation that names it and carries the first line of its error. The run exits non-zero.
  - *Scope:* every validator: the Security pair, Consistency, Workflow and each element
    of the final list, present and future.
  - *Failure* means any die, whatever value it carries (false, empty or a reference), and
    a validator module that fails to load or compile.
  - The error text is rendered as `_error_line` renders it today (first line only,
    control bytes replaced), so a crafted message cannot forge report lines or emit
    terminal escapes.
- **FR3 — A broken task tree keeps its own path.** A broken-tree error (Task 289.2) is
  never contained by FR2, including when it is raised inside a contained validator: the run
  still prints the Security report and exits 65. A contained Security failure is part of
  that Security report.

### C. Task-identifier collisions at creation
Context: `task-workflow create` (`template-copier-v2.1`) accepts an explicit task-num and
checks only per-file existence. Since Task 289.2 a tree in which two siblings share a
number makes every later enumeration stop with exit 65. A shared slug makes slug-only
lookups ambiguous (`TaskPath.pm:821-835`).

- **FR4 — Task-num collision refused.** Creating a task whose task-num is already used by
  a different task at the same level is refused, naming the existing task.
- **FR5 — Slug collision refused.** Creating a task whose slug is already used by a
  different task anywhere in the tree is refused, naming the existing task. (The backlog
  entry's ask: "covering the task-num and also the task slug".)
- **FR6 — The check fails closed.** If any part of the task tree cannot be read, creation
  is refused, naming the unreadable path; a partial enumeration never passes as "no
  collision".
- **FR7 — Re-run is not a collision.** A re-run is creation for which a directory with
  exactly the requested name already exists in this tree. It is not refused.
- **FR8 — Refusal writes nothing.** A refused creation leaves no directory and no file,
  and exits non-zero.

*Dropped at requirements review (improvements finding 3, robustness finding 3):* a
branch-name collision check. `/cwf-delete-task` already deletes the task and checkpoints
branches, and CwF's linear single-developer flow does not leave an unmerged task on a
sibling branch. The check would cost a parse of every local branch on each create, and a
re-run exemption that let a branch-only duplicate through.

### User Stories
- **As an** adopter **I want** a phase commit to contain only what I staged **so that**
  another task's files never land in my history.
- **As an** adopter **I want** `cwf-manage validate` to always report its integrity results
  **so that** one faulty validator cannot hide a tampered file.
- **As an** adopter **I want** task creation to refuse a reused identifier **so that** I
  never build a task tree every helper then refuses.

## Non-Functional Requirements
### Performance (NFR1)
- No added git invocation on the normal path of any affected helper. The collision check
  reuses one task-tree walk.

### Usability (NFR2)
- Every new refusal or failure names what was found, the identifiers or paths involved,
  and what clears it. Paths and identifiers are rendered with control characters made
  visible, as `diag_path` does.

### Maintainability (NFR3)
- Reuse what exists: the `internal-error` violation shape, `_error_line`, and the
  `CWF::TaskPath` enumeration and identifier parsing. No second enumerator.
- Each FR has a test that fails before its fix (R1).

### Security (NFR4)
- **A failed integrity check is never a verified one.** If a Security validator dies, the
  markdown reader counts as unverified, so `cwf-manage validate` does not execute it (today
  `reader_verified` is "recorded and not flagged", which a contained die would satisfy).
- Containment must not lower the exit code of any run that today exits non-zero.
- Identifiers and paths from the tree are data: never interpolated into a shell command,
  and rendered safely when echoed.

### Reliability (NFR5)
- No new path may leave the index or the task tree changed after a refusal.
- Tests run against temporary repositories only; none writes to the live index, tree or
  scratch directory. No test depends on wall-clock timing.

## Constraints
- Core Perl only; POSIX tools only.
- Hashed files edited by this task have their `script-hashes.json` entries refreshed in the
  same commit (`hash-updates.md`).
- No new surface that silences a `cwf-manage validate` signal (`hash-updates.md` § What NOT
  to build).
- `fix-security` behaviour is unchanged (owner decision).

## Open-Decision Resolutions
Answers to `a-task-plan.md` § Open Decisions, proposed here for owner review:
- **Collision scope**: task-num per level and slug tree-wide (FR4–FR5). Branch names
  dropped (see § C).
- **Freed numbers**: no extra rule. `/cwf-delete-task` deletes only the most recent,
  unmerged task and its branches, so its number never reached a tag or the trunk;
  `next-num` handing it out again is harmless. **Owner decision:**
  `.claude/skills/cwf-new-task/SKILL.md:47` says "a number freed by deleting a task must
  not be handed out again", which the code does not do (robustness finding 6). Proposed:
  correct that sentence to "a number that reached history" in this task.
- **Existing collisions in `validate`**: not added. A shared number already stops every
  enumeration with exit 65 (Task 289.2); a shared slug is refused as ambiguous at lookup.
  Both are already reported where they bite.
- **Retry policy / checkpoint backstop**: no longer needed (FR1 never touches the live
  index). **Owner decision:** `a-task-plan.md`'s first success criterion is worded around
  "the intent-to-add undo"; its outcome is now FR1's.
- **Contained-die report**: an `internal-error` violation naming the validator; exit
  non-zero; every validator covered (FR2).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — three defects.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Unchanged from planning; the owner accepted one task.

## Acceptance Criteria
- [ ] AC1 (FR1): with untracked files present, the live index is byte-identical before
  and after a run, on normal exit and on the over-cap exit 2; and the run succeeds when
  the live index cannot be written at all, which shows there is no live-index write for a
  SIGKILL to interrupt (no timing involved).
- [ ] AC2 (FR1): the changeset output (files, line counts, cap decision) for a fixture
  with tracked and untracked changes matches today's output.
- [ ] AC3 (FR2): with any one validator made to fail (a die with a false value, a die with
  a reference, a module that will not load), `cwf-manage validate` prints every other
  validator's results plus a violation naming the failed one, and exits non-zero.
- [ ] AC4 (FR2): a die message holding a control byte and a second line is reported as one
  line with the control byte replaced.
- [ ] AC5 (NFR4): with a Security validator made to die, the markdown reader is not run.
- [ ] AC6 (FR3): a broken-tree error raised inside a contained validator exits 65 and
  prints the Security report, including a contained Security failure.
- [ ] AC7 (FR4, FR5, FR8): creation with a colliding task-num or slug exits non-zero,
  names the existing task, and leaves no directory.
- [ ] AC8 (FR6): with an unreadable task directory in the tree, creation is refused and
  names it.
- [ ] AC9 (FR7): re-running creation for an existing task succeeds as before.
- [ ] AC10: `prove -r t/` green; `cwf-manage validate` clean.

## Plan Review — requirements

Plan revision reviewed: `f6a3724b0862fea32437ed3a8f7be3b3d1615e42`
Run key: `f6a3724b0862-1791128334`

### Security Review

**State**: findings

Summary: the printed clearing command embeds attacker-chosen filenames unquoted (a wildcard ? where control bytes were) for a human or model to paste; the plan also does not forbid deleting index.lock, adding a bypass to the checkpoint refusal, or showing unscrubbed error text from a failed validator

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/requirements/f6a3724b0862-1791128334/security.md`

### Best-Practice Review

**State**: findings

Summary: lock-contention acceptance tests depend on wall-clock timing and will flake; validator-die containment does not require catching false/empty/object dies, which plain eval/$@ misses and would let a crashed security check count as verified

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/requirements/f6a3724b0862-1791128334/best-practice.md`

### Improvements Review

**State**: findings

Summary: copying the index and setting GIT_INDEX_FILE would never touch the live index, removing the retry, the undo-failure path and the checkpoint backstop; one validator requirement repeats the other; the branch-collision check mostly covers what task delete already does

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/requirements/f6a3724b0862-1791128334/improvements.md`

### Robustness Review

**State**: findings

Summary: checkpoint-commit's stray-intent-to-add check can run after status/stack writes and after `add -u` hides the entry; collision checks pass silently on a partially unreadable task tree; re-run exemption lets a branch-only duplicate through; lock-retry tests are timing-dependent and contention detection may depend on localised git text

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/requirements/f6a3724b0862-1791128334/robustness.md`

### Misalignment Review

**State**: findings

Summary: lock-contention retry policy already exists in review-report-preserve (_git_add_with_lock_retry) but FR1 defers inventing one; NFR3's unnamed "existing branch query" risks reusing the glob-matching branch_exists instead of parse_branch

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/requirements/f6a3724b0862-1791128334/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 and NFR1–NFR5 met. NFR1 relaxed by owner decision: one added git call in `security-review-changeset`.

## Lessons Learned
Read the identifier grammar before stating what a name can hold: the slug-grammar gap surfaced only in g-.
