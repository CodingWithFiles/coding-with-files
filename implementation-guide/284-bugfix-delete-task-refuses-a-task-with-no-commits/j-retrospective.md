# delete-task refuses a task with no commits - Retrospective
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-25
- **Review Anchor**: 559bcf8395ff01fda758ceb9483766a9e69a7324

## Executive Summary
- **Duration**: 1.8 active hours against 2.3 estimated (see Time and Effort) — but
  seven changeset review rounds, which the active-hours measure under-reads.
- **Scope**: the goal held — a task with no commits is deletable; a merged task is
  still refused. The means grew well past the plan: from "exempt zero-commit
  branches in Check 8" to a rewritten Check 8 that decides mergedness from the
  trunk's history of the task directory, behind a positive control, with the trunk
  read from config.
- **Outcome**: fixed and verified end to end (create task 285, delete it, exit 0, in a
  clone of this repository). Along the way review found and the task closed six
  distinct ways the new check could fail open — each would have let a merged task be
  deleted.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 284` on 2026-09-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.3 | 0.1 | −0.2 |
| c Design | 0.3 | 0.1 | −0.2 |
| d Implementation plan | 0.2 | 0.1 | −0.1 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 0.5 | 1.1 | +0.6 |
| g Testing | 0.3 | 0.5 | +0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.3 | 1.8 (includes an open phase) | −0.5 |

- **Variance**: planning ran under, implementation and testing over. The over-run
  was review-driven: implementation exec took four full five-lens rounds, and testing
  exec a supplementary pass plus a delta pass, each finding a new fail-open. Active
  hours count attended turns, so the long parallel reviewer runs barely register;
  the real cost was review rounds, not the figure above.

### Scope Changes
- **Additions** (all serve the unchanged goal; each was forced by a reproduced or
  reasoned fail-open, or chosen by the owner):
  - Mergedness from trunk history of the task directory (design) — the backlog's
    `main..branch` discriminator would have admitted fast-forwarded merged tasks.
  - Trunk name from `versioning.main_branch` via a new `CWF::Versioning::main_branch`
    accessor, shared with `tag_at` (owner decision, exec round 1).
  - Environment refusal (`GIT_DIR`, `GIT_WORK_TREE`, `GIT_COMMON_DIR`), explicit
    `--git-dir`/`--work-tree`, `--no-replace-objects` (rounds 2–3).
  - The positive control — git must see the task tree on the trunk — closing the
    mis-mapped-path class (owner decision, round 3).
  - No symlink below the task tree; config read from the task tree in use
    (supplementary review).
  - Check 7's repository-top read and Check 9's range read now checked and
    `refs/heads/`-qualified.
- **Removals**: none. Declined with reasons recorded: a checked `find_git_root`
  variant in `CWF::Common`, `load_config` reuse, dropping the accessor export.
- **Impact**: roughly doubles the helper's Check 8, and the test file is 25 cases
  where the plan had 13. `t/task-workflow-delete-stack.t` gained one fixture line
  (AC3 deviation).

### Quality Metrics
- **Test Coverage**: 25 cases in `t/task-workflow-delete-merged.t`; every Check 8
  branch exercised except `capture_git` −1/−2 and the tip-tree cross-check firing.
  TC-1/TC-2 shown red before the fix; the review-found regressions' red evidence is
  the reviewers' reproductions against uncommitted intermediate code, not these tests.
- **Defect Rate**: six fail-opens found by review before commit (tag named `main`;
  bare task-branch tag in Check 9; `GIT_DIR` from a subdirectory; `GIT_WORK_TREE`/
  `GIT_DIR` redirect, reproduced as an actual deletion; `core.worktree` below the
  repository, reproduced; symlinked task directory, reproduced), plus two
  every-delete-refuses regressions (linked worktree; common dir not named `.git`)
  and one (spec-valid config without `versioning`). None reached `main`.
- **Performance**: 0.010 s for Check 8's queries on this repository (NFR1).

## What Went Well
- **Planning caught the backlog's wrong discriminator.** The entry's own proposed fix
  (`rev-list --count main..branch == 0`) would have let a fast-forwarded merged task
  be deleted; stating that at plan time set the right frame for every later phase.
- **Reviewers reproduced, not just reasoned.** Three security findings came with a
  scratch-repo deletion of a merged task; that turned "is this worth fixing?" into
  a non-question.
- **Changing approach instead of patching a fourth time.** After three rounds each
  found a new path mis-mapping, asking the owner to choose a class-closing positive
  control ended the whack-a-mole: round 4 found no fail-open in Check 8.
- **Red-first held**: TC-1/TC-2 reproduced the reported bug against the unmodified
  helper before any code changed.

## What Could Be Improved
- **The first design trusted a computed path.** D1's absolute pathspec, then round
  1's git-reported prefix, then round 2's explicit worktree — three designs, each
  asking "where does git think this is?" in a different way. The invariant that
  mattered ("the only permissive answer must be positively corroborated") was
  available at design time and would have saved two rounds.
- **A wrong claim to the owner.** When closing implementation exec I said testing
  exec's round would see the final code. It could not: the checkpoint moves the
  review anchor past it. Corrected before closure, and the owner chose a
  supplementary pass — which then found a real fail-open (symlinked task directory).
- **The exec-phase record overstated coverage** ("each covered by a test") for the
  tip-tree cross-check; the testing reviewer caught it.
- **Short path citations repeated for three phases** despite the same finding each
  time.

## Key Learnings
### Technical Insights
- **Fail-open lives where the permissive answer is an absence.** "No commits touch
  this path" is also what git says of a path it never recorded. Any check whose
  "go" is an empty result needs a positive control that the question was asked
  correctly.
- **Bare ref names are ambiguous in git**: `refs/tags/<x>` wins over
  `refs/heads/<x>`. Every ref built from a name should be spelled in full.
- **`GIT_DIR`, `GIT_WORK_TREE`, `core.worktree` and symlinks are each an independent
  way to make git's view of a path differ from ours.** Explicit `--git-dir`/
  `--work-tree` covers the first three except where they are the layout itself
  (submodules); the positive control and a no-symlink rule cover the rest.

### Process Learnings
- **A checkpoint that moves the review anchor ends review of that phase's code.**
  Edits made after the last round and committed with the checkpoint are reviewed
  by nobody; the next phase's changeset starts past them.
- **Three failed patches is the signal to change the question**, as the global rule
  says — here it was worth an owner decision, and the decision paid off at once.

### Risk Mitigation Strategies
- Owner decisions at each fork (trunk key, positive control, round 5 or not,
  supplementary pass) kept scope widening explicit rather than accreted.

## Recommendations
### Process Improvements
- When an exec phase applies fixes after its last review round, either re-run a round
  before the checkpoint or record the post-round edits as unreviewed in the phase
  file; the checkpoint should not silently move the anchor past them. (BACKLOG entry
  below.)
- For any check whose permissive outcome is an empty answer, write the positive
  control into the design, not the fourth review round.

### Tool and Technique Recommendations
- Reviewers with a scratch-repo reproduction are markedly more decisive than
  reasoned findings; the security reviewer's habit of reproducing should be the norm.

### Future Work
- BACKLOG (recorded during this task): "Two config keys name the trunk branch:
  versioning.main_branch and trunk"; "cwf-delete-task force-deletes a surviving
  checkpoints branch when the task branch is gone"; "cwf-delete-task Check 7 mistakes
  a separate git dir for a worktree holding the task branch";
  "task-context-inference --verbose warns on uninitialised task fields when
  inconclusive" (pre-task).
- BACKLOG (added now): post-last-round exec edits pass the checkpoint unreviewed.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-25
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plan-review reports: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/`
- Changeset-review reports (four exec rounds, the testing round, and the supplementary
  robustness report, which the capture hook placed in
  `changeset-reviews/testing-exec/b81471812c6d-1790362301/robustness.md`):
  `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/`
- The supplementary security reports were not captured to a file (the hook refused a
  second report under a lens it had already written); their findings are in
  `g-testing-exec.md`.
- Tests: `t/task-workflow-delete-merged.t`
