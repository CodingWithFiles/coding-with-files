# simplify walker and delete - Requirements
**Task**: 291 (chore)

## Task Reference
- **Tracker ID**: internal-291
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/291-simplify-walker-and-delete
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for simplify walker and delete.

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

The owner's decisions of 2026-10-02 are applied (see a-task-plan.md): the net-SLOC gate deliverable is removed, untracked wf phase files are allowed, and `exclude` is dropped.

**One walker (deliverable 1)**
- **FR1**: The walker chooses which subdirectories it descends into and yields by basename alone, using one compiled pattern, **include**.
  - The default is every name.
  - The pattern is matched as given against the whole basename. Callers anchor it with `\A…\z`, never `$`.
  - A comment where `include` is handled says that an `exclude` pattern could be added there if an honest use case appears.
  - An unknown option, or a non-pattern `include`, is refused.
- **FR2**: No other selection mechanism remains: no `select` callback and no `dotfiles` switch. The single listing point keeps skipping dot-named entries, so `list_task_dirs`, `list_md_files`, `list_files` and each node's `files`/`links` behave as today. `on_unreadable` is not a selection mechanism and is kept unchanged.
- **FR3**: Every current caller gives the same results as at the baseline. That covers `Validate::Workflow`, `Validate::Consistency`, `TaskPath::_task_walk`/`enumerate_tasks` and `StatusAggregator`. Their existing tests pass unchanged, including the unreadable-directory and dot-entry cases. The walker description in `docs/conventions/perl.md` is updated to the new contract.

**Delete (deliverable 2)**
- **FR4**: Before anything changes, delete asks git for the state of the task directory, with ignored files and every untracked file listed. The only records allowed are untracked **wf phase files of this task**, directly in the task directory.
  - A wf phase file is a name in the phase set that `CWF::TaskLayout::resolve` gives for the task directory, which is the sole owner of that answer (default fallback included).
  - An undeterminable layout allows no name, and the refusal says to remove the files by hand.
  - Delete refuses, naming each offending path, when git reports any other record, writes to stderr, or exits non-zero.
  - Examples, all refused: a modified or staged file, an ignored file, any other untracked file (in a subdirectory or not), an untracked dot-name or a non-phase-named symlink, and an unreadable directory (git warns on stderr).
  - Git reports a symlink exactly like a file, so a phase-named untracked symlink is allowed and unlinked. That is harmless: unlink removes only the link.
  - The phase set comes from a file inside the directory being deleted, so an edited record can only widen the allowance to other direct children of that same directory. This is accepted.
  - Tracked, unmodified content is the task's own committed work and is removed with the task, as its branch is. A nested task is refused by check 5 (leaf).
- **FR5**: When HEAD is not the task branch, delete refuses before changing anything if the task directory holds any file tracked at HEAD. Removal would leave such a file behind.
- **FR6**: Removal removes the tracked files (by moving HEAD off the task branch), then the untracked files FR4 allowed, then the emptied directory.
  - Nothing is re-checked after FR4, because TOCTOU is out of scope (NFR4).
  - If a removal fails, or the directory still exists afterwards (for example an empty subdirectory, or a special file git does not report), delete exits 2. It names the file or directory and the error, says to remove what remains by hand and then rerun, and keeps the task-stack entry.
- **FR7**: A rerun after an FR6 partial failure runs the same checks. It completes when what remains is allowed, or refuses and names it. Once the directory is gone, a rerun pops the task stack (`finish_removed_task`, unchanged).
- **FR8**: Everything else in delete is unchanged:
  - the `GIT_DIR`/`GIT_WORK_TREE`/`GIT_COMMON_DIR` refusal, as it is today (see NFR4)
  - checks 1–10, including check 8's symlinked-ancestor guard and its merged/trunk refusals, which still run before FR4
  - steps A, C, D and F

  A symlinked target is refused by FR4, because git reports it as a record that is not an allowed file.

**Lint (deliverable 3)**
- **FR9**: PerlConventions row 8 (`task_tree_listing`) is unchanged outside `CWF::TaskPath`. Inside `CWF::TaskPath`, the file may contain exactly one directory-listing site, the single listing point of FR2, and a second one is a violation.
  - There is deliberately no exemption: a false positive is fixed by narrowing the detector.
  - Raw listings in other modules (for example `TaskLayout::compare`, `WorkflowFiles`) stay out of scope, as now.
  - The row's comment and `docs/conventions/perl.md` say so.

### User Stories
- **As the** maintainer **I want** one walker whose quirks are options **so that** a quirk never becomes a second walker.
- **As the** maintainer **I want** delete to rely on git's own view of the directory **so that** the safety check is a few lines I can read, not a hand-rolled tree audit.

## Non-Functional Requirements
### Performance (NFR1)
- No requirement: delete and validate run once per command, on small trees.

### Usability (NFR2)
- Every refusal says what to do next in one message.

### Maintainability (NFR3)
- **STRICT, for this task only:** the net production SLOC from the Baseline Commit to the final commit is below zero. Zero or above fails the task.
  - Production code is `.cwf/lib` and `.cwf/scripts`. Blank lines, `#` comment lines, POD and anything after `__END__`/`__DATA__` are not counted.
  - It is measured with the scratch counter, not shipped tooling, and recorded in g-testing-exec.md.
  - The running net is checked after each implementation step. The target is −80 or lower, and it is advisory: if the net is above −80 once the delete step has landed, implementation stops and asks the owner. The gate is AC4's "below zero".
- Tests that only exercised removed code are deleted, not ported: the DeleteSwap shim, the swap and identity cases, and the `delete_blockers` unit cases.

### Security (NFR4)
- Delete removes only tracked files and the untracked wf phase files FR4 allowed. Every other entry stays where it is.
- TOCTOU (directory swap) is out of scope for single-developer CwF ([[project-cwf-single-developer-scope]]). No re-check or identity guard is kept; this deliberately reverses Task 289.2 S6.
- Out of scope for the same reason, because the developer sets them deliberately:
  - git environment redirects beyond the three refused today (`GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_CONFIG_*`)
  - the index's `assume-unchanged`/`skip-worktree` bits, which hide edits from git status

  The three-variable refusal stays because it has a recorded incident behind it (Task 284).
- Git output is read NUL-separated (`-z`), and every git call is list-form. Paths in refusals are rendered through `diag_path` (control bytes made inert).

### Reliability (NFR5)
- An FR4 or FR5 refusal leaves the working tree, refs, HEAD and task stack unchanged. Git's index stat refresh is not counted as a change.

## Constraints
- Core Perl only, `use utf8;`. Git is the only external tool.
- Hashed scripts are updated through the normal hash-update path. A sha256 violation is surfaced, never smoothed.
- Every review finding is weighed against its SLOC cost (NFR3). A finding that only an added guard could answer, when git or the OS already covers the case, is rejected with that reason.

## Open Decisions
None open. The owner settled OD1 (wf phase files allowed), dropped `exclude` and removed the gate, all on 2026-10-02. The phase set is read through `CWF::TaskLayout::resolve` (FR4). How FR9 detects a second listing site is design, and belongs to d-implementation-plan.md.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Kept as one task, at the owner's explicit request. The net-SLOC requirement is judged over the whole task.

## Acceptance Criteria
- [ ] AC1: FR1–FR3.
  - Walker tests cover `include`, its default, descent pruning, a non-pattern value and an unknown option.
  - Every existing walker-caller test passes unchanged.
  - `cwf-manage validate` output on this repo is identical to the baseline.
- [ ] AC2: FR4–FR8.
  - A committed task is deleted, and so is a task with no commits (its untracked wf phase files) with HEAD on the task branch or on main.
  - One refusal case for each git shape, each leaving everything unchanged: modified, `!!`, an untracked non-phase file, an untracked non-phase symlink or dot-name, and a stderr warning (unreadable directory).
  - An undeterminable phase set refuses, with the remove-by-hand message.
  - The tracked-at-HEAD refusal (FR5).
  - An FR6 partial failure caused by a git-invisible empty subdirectory, followed by a rerun that completes once it is removed.
  - The existing merged, stack and check-8 suites pass.
- [ ] AC3: FR9. A second listing site in a `CWF::TaskPath` fixture fails the row, and the tree as shipped passes. Uses the existing PerlConventions fixture pattern.
- [ ] AC4: NFR3. The scratch counter, run from the Baseline Commit to the final commit, reports below zero. This is recorded in g-testing-exec.md.
- [ ] AC5: `prove -r t/` and `cwf-manage validate` pass.

## Plan Review — requirements

Plan revision reviewed: `55c5b4b9f188c840486a40c508dd5f49abeb917f`
Run key: `55c5b4b9f188-1790982302`

### Security Review

**State**: findings

Summary: delete's allowlist of untracked phase files is keyed on a task-dir record the agent can write, and needs the existing validated reader; git status does not flag untracked symlinks, so the stated refusal needs an lstat check or a recorded waiver; assume-unchanged or skip-worktree edits are hidden from status and would be lost on removal, which needs a decision

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/requirements/55c5b4b9f188-1790982302/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements match the Perl regex anchoring, lint no-exemption, error-reporting and list-form git guidance; the include-only walker fits the minimal-interface guidance

### Improvements Review

**State**: findings

Summary: delete's git-redirect refusal is widened to every redirecting variable, which no prior phase asks for; keep the three-variable status quo or take the list from git rev-parse --local-env-vars; reading the phase set should reuse the existing recorded_phase_set

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/requirements/55c5b4b9f188-1790982302/improvements.md`

### Robustness Review

**State**: findings

Summary: git status cannot tell a phase-named untracked symlink from a file, so the symlink refusal contradicts the allow rule; a missing phase set and the widened git-env refusal have no tests or fixed set; the running-SLOC stop rule fires from the first edit

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/requirements/55c5b4b9f188-1790982302/robustness.md`

### Misalignment Review

**State**: findings

Summary: delete's allow-list reads the recorded phase set directly with an unrecorded-means-empty rule, bypassing TaskLayout::resolve (the sole owner, with default fallback and undeterminable handling); the extended git-env refusal names no source for its variable list despite Common.pm's existing enumeration

Report: `implementation-guide/291-chore-simplify-walker-and-delete/plan-reviews/requirements/55c5b4b9f188-1790982302/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and NFR has a passing test (g). FR4's remove-by-hand advice became per-kind remedy text after the f robustness review.

## Lessons Learned
A remedy that names one action for every refusal kind can send the user back into the same refusal; name the action per kind.
