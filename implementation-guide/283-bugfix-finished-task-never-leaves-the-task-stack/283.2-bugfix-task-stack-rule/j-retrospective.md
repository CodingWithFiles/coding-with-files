# task stack rule - Retrospective
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-25
- **Review Anchor**: dc8efdffe18886533e1032658218596ea5a3660f

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned: one module (`CWF::TaskStack`) holding the stack's format, rule,
  lock and mutations, used by create, end, delete, the helper, inference and a
  post-checkout part; the SessionStart hooks note (FR11); stranded hooks moved on
  re-install (FR12); CwF hook copies checked by `validate` (FR13).
- **Outcome**: the live stack, corrupt since planning, was repaired by the part's first
  run; inference is conclusive on this branch. All tests green; one merge gate open.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 283.2` on 2026-09-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.1 | 0.0 |
| b Requirements | 0.25 | 0.2 | −0.05 |
| c Design | 0.25 | 0.3 | +0.05 |
| d Implementation plan | 0.25 | 0.2 | −0.05 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 2.5 | 1.0 | −1.5 |
| g Testing | 0.75 | 0.1 | −0.65 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.6 | 1.9 (j open) | −2.7 |

- **Variance**: f and g came in well under. Most of g's cases were written and run in f,
  alongside the code, so g was the live checks and the record. Active hours do not count
  the long unattended test and review runs.

### Scope Changes
- **Additions**:
  - FR13 (CwF hook copies present and matching their hashes; one function for
    `validate` and the session note), folded in at planning by the owner.
  - FR12 (stranded hooks moved on re-install), an owner decision at plan review.
  - Six review fixes in f (Step 10): the worktree task base, a project's own
    `.githooks/<hook>` on re-install, the D12 detached null, exact branch lookup,
    `CWF_STACK_OP` scope, and delete's rerun path.
- **Removals**: the other review findings from run 687e5cf6d861-1790344905 were left as
  reported; recorded in BACKLOG ("Task 283.2 review findings left open").
- **Impact**: the f changeset (2110 production lines) went over the review cap; the halt
  was discharged by running the five reviewers manually on the full changeset.

### Quality Metrics
- **Test Coverage**: every planned case has a test; no coverage tool (core Perl only).
- **Fail-first — green, but no failing run yet.** The owner accepted this pending the
  end-to-end test before release. The cases concerned:
  - the six review-fix cases (A8, B4, C7, E4, E5, N10, and the D12 check), written after
    their fixes;
  - J1–J4, J6 and O1–O5, whose red run failed only because the functions did not exist,
    not on a wrong answer;
  - TC-A other than A6, TC-G and TC-K, written against new code with no red run.
- **Defect Rate**: the review round found six defects that the tests had missed, among them
  a silent return of the original bug in linked worktrees.
- **Performance**: not measured (NFR1), as planned.

## What Went Well
- The self-hosting plan held: the live stack stayed untouched from planning to g, so the
  part's first run was the repair, observed with its warning.
- One definition per fact (`task_is_terminal`, `expected_hook_parts`, `hooks_state`,
  `cwf_hook_copies`) kept the install, `validate` and the session note in agreement.
- Red runs saved per file during f made g's record mechanical.

## What Could Be Improved
- The five-lens review found real bugs (worktree, detached inference, number lookup) that
  no test covered: the tests followed the design's cases, and the design had not
  considered a linked worktree's task tree.
- The review fixes were not re-reviewed, and their tests have no red run.
- A stale `.git/index.lock` (empty, no git process) blocked staging at f.

## Key Learnings
### Technical Insights
- A per-worktree file needs every lookup it depends on to be per-worktree too:
  `find_base_dir` answers the main tree, so a check comparing a worktree path against it
  silently matches nothing.
- `git worktree add` (2.43) exits with the post-checkout hook's status, and still creates
  the worktree.
- A branch name must be resolved to its task by exact match (`resolve_any`), never by
  number, because two directories can share a number.

### Process Learnings
- Writing a subtask's tests inside f, with a red run saved per file, left g little to do.
  Estimates should move hours from g to f for this shape of task.
- A changeset over the review cap can still be reviewed in one manual round, and here
  that round was worth it.

### Risk Mitigation Strategies
- Snapshotting the corrupt stack at planning (`task-283/task-stack.at-planning`) and
  comparing it before the one-off proved that nothing repaired it early.

## Recommendations
### Process Improvements
- For stateful features, add a linked-worktree case to the testing plan by default.
- Re-run at least the robustness lens on fixes made after a review round.

### Tool and Technique Recommendations
- Keep saving red runs per test file in scratch as cases are written.

### Future Work
- Run the release end-to-end test, and add a failing run for the cases listed under
  Quality Metrics.
- The FR11 merge gate for 283: in a fresh session, in a clone with no `core.hooksPath`,
  the note appears once, and the hook sees the Bash tool's `GIT_CONFIG_*` values.
- The review findings left open (BACKLOG).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-25
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `bugfix/283.2-task-stack-rule-checkpoints`
- Reviews: `changeset-reviews/implementation-exec/687e5cf6d861-1790344905/`,
  `changeset-reviews/testing-exec/6990835688bf-1790346362/`
- Red runs: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-283.2/red/`
  (scratch, not kept)
