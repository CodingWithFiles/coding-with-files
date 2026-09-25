# delete-task refuses a task with no commits - Requirements
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
`/cwf-delete-task` can delete a task that has no commits yet, without weakening the
refusal to delete a task whose work is on main (restated from `a-task-plan.md` §
Goal).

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
### Core Features
Terms: a task **has no commits** when no commit has ever recorded any of its work — in
particular, its task directory appears in no commit. A task **is merged** when commits
of its own are reachable from main.

- **FR1 — A task with no commits is deletable.** When the task has no commits, the
  already-merged refusal does not fire, and the delete proceeds through the remaining
  checks and cleanup as today.
  - AC: a task created by `task-workflow create` on main's tip, with no commits, is
    deleted with exit 0; its branch, directory and stack entry are gone.
  - AC: the same holds when main has since moved past the task's branch point (the
    branch is a strict ancestor of main).
- **FR2 — A merged task is still refused, `--force` or not.** This includes a
  fast-forwarded merge (main's tip *is* the task branch's tip) and a merge main has
  since moved past.
  - AC: a task with one commit, fast-forwarded onto main, is refused, with and without
    `--force`; nothing is removed.
  - AC: the same task, with a further commit on main after it, is refused.
- **FR3 — The merged decision does not rest on editable task content alone.** The
  recorded Baseline Commit in `a-task-plan.md` is plain text; editing it must not turn
  a merged task into a deletable one. (Today Check 8 never reads it; a fix that made it
  decisive would add that trust.)
  - AC: a merged task whose recorded baseline has been edited to equal its branch tip
    is refused; nothing is removed.
- **FR4 — The refusal names the task's own commit.** A merged-task refusal cites a
  commit that is this task's, never another task's (the reported symptom).
  - AC: each FR2 refusal names a commit of the task under test.
- **FR5 — "Cannot tell" refuses.** Whenever the helper cannot establish which case it
  is in, it refuses and removes nothing. A git query that fails is "cannot tell" — its
  empty or non-zero result is never read as "no commits" or "not merged". This covers
  the existing Check 9 baseline causes (missing, malformed, unreachable) and every git
  query the merged decision makes, including telling "not an ancestor" apart from an
  error in the ancestry test (today `delete:199-200` reads both as "not merged").
  - AC: a baseline that is missing or malformed is refused; nothing is removed.
  - AC: a well-formed but unreachable baseline is refused; nothing is removed.
  - AC: a git failure during the merged decision (for example, no `main` ref) is
    refused; nothing is removed.

### User Stories
- **As a** CwF user **I want** to delete a task I created a moment ago against the
  wrong number, type or description **so that** I can recreate it correctly without
  hand-deleting branches and directories.
- **As a** CwF user **I want** the delete to keep refusing a task that has shipped to
  main **so that** archaeological main stays immutable.

## Non-Functional Requirements
### Performance (NFR1)
- N/A — a delete is an interactive one-off; at most a small constant number of
  additional git invocations.

### Usability (NFR2)
- A refusal message states the reason in terms the user can act on.

### Maintainability (NFR3)
- The rule separating "no commits" from "merged" is stated once in the helper, with
  the reason the ancestry test alone cannot make it.

### Security (NFR4)
- No new input reaches git or the filesystem: every value used is derived from the
  resolved task record or read from the task's own plan file with the existing
  40-hex validation. Trust in editable content is bounded by FR3.

### Reliability (NFR5)
- Fail closed — see FR2, FR5.

## Constraints
- Core Perl only; tests run under `prove -r t/`, against throwaway repositories, never
  this repository's branches or task tree.
- `.cwf/scripts/command-helpers/task-workflow.d/delete` is hash-recorded; its sha256 is updated per
  `.cwf/docs/conventions/hash-updates.md` and its mode kept at the recorded ceiling.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

No signals triggered.

## Acceptance Criteria
- [ ] AC1: FR1–FR5 acceptance criteria each pass as an automated test.
- [ ] AC2: the FR1 tests are shown failing against the unmodified helper before the
  fix, and passing after it (recorded in testing exec).
- [ ] AC3: `prove -r t/` is green with `t/task-workflow-delete-stack.t` unedited;
  `cwf-manage validate` is OK.

## Plan Review — requirements

Plan revision reviewed: `efc27a005cdf27da2e9fc7890329f2434bd17e1a`
Run key: `efc27a005cdf-1790356109`

### Security Review

**State**: findings

Summary: using the editable recorded baseline to decide "no commits" lets a forged baseline slip a merged task past the immutability refusal and delete its checkpoints branch; needs a check independent of the baseline or an explicitly accepted risk

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/requirements/efc27a005cdf-1790356109/security.md`

### Best-Practice Review

**State**: findings

Summary: the bugfix never requires its regression tests to fail before the fix, and two named boundary cases (a baseline off main, and a well-formed but unreachable baseline) have no acceptance test

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/requirements/efc27a005cdf-1790356109/best-practice.md`

### Improvements Review

**State**: findings

Summary: sound and small; the wrong-sha requirement, the reliability NFR, the full-suite-covered AC and the force constraint repeat other requirements and can be folded in

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/requirements/efc27a005cdf-1790356109/improvements.md`

### Robustness Review

**State**: findings

Summary: treating "no commits" as permission to skip the merged refusal means a failed git log (empty output, exit status unchecked) could delete a merged task; a baseline left behind by a fast-forwarded branch makes other tasks' commits count as this task's and get cited; most fail-closed causes have no tests

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/requirements/efc27a005cdf-1790356109/robustness.md`

### Misalignment Review

**State**: findings

Summary: the delete helper is cited by a short path that is not repo-relative, so no reviewer this round received its commit history; otherwise the plan reuses the existing checks

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/requirements/efc27a005cdf-1790356109/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR5 met (`g-testing-exec.md`). AC3 met with a deviation: one fixture line in
`t/task-workflow-delete-stack.t`, forced by the owner-chosen positive control.

## Lessons Learned
FR3 (editable content must not unlock a merged task) generalised: any input the
merged decision reads — baseline, config, environment, path mapping — needed the
same treatment, and each surfaced separately in review.
