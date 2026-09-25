# delete-task refuses a task with no commits - Design
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.1
- **Review Anchor**: 70d30e6dcccc2dfd9c25fb1546ce8265f5bbbb05
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
`/cwf-delete-task` can delete a task that has no commits yet, without weakening the
refusal to delete a task whose work is on main (restated from `a-task-plan.md` §
Goal). Requirements: `b-requirements-plan.md` FR1–FR5.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — "Merged" means main's history touches the task directory
- **Decision**: Check 8 in `.cwf/scripts/command-helpers/task-workflow.d/delete`
  replaces its ancestry test (`git merge-base --is-ancestor <task_branch> main`) with
  one question: *does any commit reachable from main touch this task's directory?*
  Asked as `git --literal-pathspecs rev-list --reverse refs/heads/main -- <task dir>`
  (see § Pathspec and ref for the path form and why the ref is fully qualified).
  `rev-list`, not `log`: plumbing ignores porcelain config such as `log.follow`, and
  prints nothing but object names.
  - exit 0, empty output → no commit on main has ever recorded this task's work → not
    merged; the delete continues to Check 9.
  - exit 0, any output → merged; refuse. The first line is cited if it is a full
    40- or 64-hex object name; otherwise the refusal takes the cannot-tell wording, so
    no arbitrary text is placed in the commit slot.
  - any other exit → cannot tell; refuse (FR5).
- **Rationale**:
  - It asks what FR2 defines — "commits of its own reachable from main" — directly.
    The ancestry test asks whether the branch *tip* is on main, which is also true of
    a branch with no commits (the bug), and which cannot see a task's commits once the
    branch has moved.
  - It rests on git history alone, never on `a-task-plan.md` (FR3): editing the
    recorded baseline changes nothing about the answer.
  - A task with no commits has an untracked directory, so no commit on main touches
    it (FR1), whether main is at the branch point or has moved past it.
  - A merged task's squash commit adds the directory, so it is found however far main
    has moved on (FR2). The oldest commit
    touching the directory is the one that created it, which is this task's own
    (FR4); later commits touching it (for example a hash refresh by another task) are
    never cited.
  - One git call with a three-way outcome, and exit status checked, replaces a call
    whose error exit was read as "not merged" (FR5;
    `.cwf/scripts/command-helpers/task-workflow.d/delete:199-200` today).
- **Trade-offs**:
  - Walks main's history with a path limit instead of one ancestry probe. On this
    repository (330 commits on main) it measured ~0.01 s, and a delete is an
    interactive one-off (NFR1).
  - A task whose work reached main in a commit that did *not* touch its directory
    would read as not merged. Every CwF commit that carries a task's work — checkpoint
    or squash — carries its wf files, so this is not reachable through the workflow.
- **Rejected alternatives**:
  - `rev-list --count main..<branch> == 0` (the backlog's proposal): zero for a
    fast-forwarded merged task too — admits exactly the deletion Check 8 prevents
    (`a-task-plan.md` Risk 1).
  - Count commits since the recorded baseline: makes an editable file decisive
    (FR3), and a branch moved past its baseline counts other tasks' commits as this
    task's (robustness review, requirements round).
  - Keep the ancestry test and exempt zero-commit branches: two questions where one
    suffices, and the exemption itself needs one of the two rejected measures above.
  - Directory present in main's *tree* (`git ls-tree main`): misses a merged task
    whose directory a later commit removed; `log` sees history, not only the tip.

### D2 — Check 8 runs whether or not the task branch exists
- **Decision**: the merged question no longer involves the branch, so it runs
  unconditionally. Only Check 9 (unmerged work) stays gated on the branch.
- **Rationale**: a merged task whose branch has been deleted is still on
  archaeological main and must still be refused; today it is not, because both checks
  are skipped when the branch is absent (security review note, requirements round).
  This is the design's consequence, not a widening: D1 needs no branch, and gating it
  on one would be a condition with no reason.
- **Trade-offs**: `finish_removed_task` (the rerun after step E) is unaffected — it
  exits before Check 8. The existing E3/E5 cases run that path and do not reach it.

### D3 — Check 9's range read checks its exit status
- **Decision**: Check 9's `git log -z … <baseline>..<task_branch>` goes through
  `capture_git` and refuses on a non-zero exit, instead of reading an empty pipe as
  "no non-checkpoint commits".
- **Rationale**: FR5 — "a git query that fails is 'cannot tell'". After D1 this read
  no longer decides mergedness, but a failure still reads as "no work to lose", which
  deletes work without `--force`. Same file, same check family, one call.
- **Trade-offs**: none beyond the one-line change.

### Unchanged
- Check 9's baseline handling (missing, malformed, unreachable → refuse) already meets
  FR5's baseline ACs and stays as it is; tests are added for it.
- `--force` still overrides Check 9 only, never Check 8 (FR2).
- The refusal keeps its shape but says "commit", not "squash commit": "task already
  merged to main (commit <sha>); archaeological main is immutable — see
  .cwf/docs/glossary.md#archaeological-main". The sha is now the task's own (FR4);
  "commit" makes no claim about which kind (misalignment review, design round). The
  companion "merged but its commit could not be resolved" message goes: there is no
  second resolve step to fail.

### Out of scope
- **Task branch absent, checkpoints branch present.** Check 9 stays gated on the task
  branch, so in this state cleanup C force-deletes the checkpoints branch without the
  unmerged-work check (robustness review, design round). It predates this task, is
  not reachable through the delete itself (step C removes the checkpoints branch
  before step D removes the task branch, so an interrupted delete leaves the reverse),
  and needs a manual `git branch -D` of the task branch to arise. Recorded in
  `BACKLOG.md` rather than folded in.

## System Design
### Component Overview
- **Check 8 (already-merged)**: answers "is this task's work on main?" from main's
  history (D1, D2).
- **Check 9 (unmerged work)**: unchanged in purpose; its range read now fails closed
  (D3).
- No new component, module or helper. `capture_git` (`CWF::Common`) is already
  imported and used by Check 8.

### Data Flow
1. Checks 1–7 as today → resolved task record, including `full_path`.
2. Check 8: `full_path` → repo-relative task dir → `git rev-list refs/heads/main --
   <dir>` → refuse (merged / cannot tell) or continue.
3. Check 9 (branch present only): baseline from `a-task-plan.md` → range read →
   refuse (cannot tell / unmerged work without `--force`) or continue.
4. Checks 10 and cleanup A–F as today.

## Interface Design
### Command-line interface
Unchanged: `task-workflow delete <task-id> [--force]`; exit 0 deleted, 1 refusal,
2 partial.

### Messages
- Merged: "commit", not "squash commit" (above); own sha.
- New, cannot tell: `cannot determine whether task <num> is merged to main (git
  rev-list exited <code>) — refusing to delete`.
- New, Check 9 range read failed: `cannot list the task branch's commits since its
  baseline (git log exited <code>) — refusing to delete`.
- Both new calls leave git's stderr inherited, so git's own reason (bad revision,
  corrupt object, …) reaches the user above the refusal; the refusal adds the exit
  code (best-practice review, design round).

### Pathspec and ref
- **Path**: the task directory relative to the repository top, computed from the
  realpaths of `git rev-parse --show-toplevel` and `full_path`, with git run from the
  top (`capture_git`'s `chdir`). A task directory whose realpath is not under the
  top's realpath refuses (cannot tell). An absolute, non-realpath path could name a
  location git has recorded under a different path (a symlinked `implementation-guide`,
  a cwd reached through a link), and the empty answer that produces reads as "not
  merged" (security review, design round).
- `--literal-pathspecs`, so no character in a slug is read as pathspec magic or a glob.
- **Ref**: `refs/heads/main`, not bare `main`. git resolves a bare name as a tag
  before a branch, and a tag `main` on an older commit makes the query exit 0 with no
  output — a merged task read as deletable (robustness and security reviews, design
  round; reproduced by the robustness reviewer). The trunk is still `main`; only its
  spelling in the query is qualified. Messages keep saying `main`.
- Verified: the path-limited query finds Task 283's squash commit and returns nothing
  for this task's untracked directory; a missing ref exits 128.

### Security (FR4 threat categories)
- (a), (b): every git call goes through `capture_git` — list form, no shell; the path
  and ref are derived from the resolved task record, never from free input; Check 9
  keeps its `-z` parse.
- (c), (d): not applicable — no LLM-facing text, no new environment variable.
- (e): the pathspec form and the ref qualification above are the two places a
  plausible-looking value could make the one permissive answer (empty output) wrong;
  both are closed and tested.

## Constraints
- `.cwf/scripts/command-helpers/task-workflow.d/delete` is hash-recorded: its sha256
  is refreshed per `.cwf/docs/conventions/hash-updates.md`, mode restored to the
  recorded 0500.
- `main` stays the trunk name, as today (queried as `refs/heads/main`).
- Core Perl only.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two checks in one file.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

No signals triggered.

## Validation
- [ ] Design review completed
- [ ] Integration points verified — `capture_git` contract and literal absolute
  pathspec behaviour checked against this repository (above)

## Plan Review — design

Plan revision reviewed: `f573d20a7bad6185dd4f42b56c58e4d833c2aa6b`
Run key: `f573d20a7bad-1790356413`

### Security Review

**State**: findings

Summary: the only result that lets a delete through, an empty git-log answer, fails open if the absolute non-realpath pathspec does not match what git records or if a tag named main shadows the branch; use a repo-relative path and refs/heads/main, and add the security-category note

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/design/f573d20a7bad-1790356413/security.md`

### Best-Practice Review

**State**: findings

Summary: the new "cannot determine" refusals leave out git's exit code and detail, so a missing main ref, a corrupt repository and a fork failure all give the same message

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/design/f573d20a7bad-1790356413/best-practice.md`

### Improvements Review

**State**: no findings

Summary: minimal design — one path-limited history query replaces the ancestry probe and its second resolve step, no new components, and the only widening (checking the unmerged-work read's exit status) is a one-line reuse of an already-imported helper

### Robustness Review

**State**: findings

Summary: a git tag named main shadows the branch so the new history query exits 0 with empty output and reads a merged task as deletable (use refs/heads/main); the cited sha is not validated; with the task branch gone the checkpoints branch is still force-deleted without the unmerged-work check

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/design/f573d20a7bad-1790356413/robustness.md`

### Misalignment Review

**State**: findings

Summary: the delete helper is again cited by short non-repo-relative paths, and the kept "squash commit" refusal text would misname a checkpoint commit in the pre-squash case the design says it handles; otherwise the design reuses capture_git and the existing checks

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/design/f573d20a7bad-1790356413/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1 (history of the task directory) and D2 (unconditional) held. D3 held and was
extended. § Pathspec and ref did not: its repo-relative-from-realpaths derivation
was replaced by explicit `--git-dir`/`--work-tree`, an environment refusal, a
positive control and a no-symlink rule. The `main`-hardcoded constraint was replaced
by `versioning.main_branch` (owner decision). See `f-implementation-exec.md`.

## Lessons Learned
A design whose only permissive answer is an absence should specify how that absence
is corroborated; this one specified how the question was phrased, and review
showed four ways the phrasing could be right and the answer still wrong.
