# validate recurses into subtask directories - Retrospective
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-29
- **Review Anchor**: 9bac04e737d4a5e4bccc4253f4ac0428d4511cba

## Executive Summary
- **Duration**: 1.7 active hours against 5.75 h estimated.
- **Scope**: began as "validate does not recurse into subtasks" (Status check only). The
  owner widened it to a shared walker (`walk_task_tree`), unreadable top-level
  directories, the unclamped Status violation (FR7), and the recency and progress ties
  (FR8).
- **Outcome**: all ACs met. Subtask phase files are Status-checked, and `validate` on
  this repository is byte-identical to before. Three BACKLOG entries are retired.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 288` on 2026-09-29 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.3 | −0.2 |
| b Requirements | 0.5 | 0.6 | +0.1 |
| c Design | 1 | 0.2 | −0.8 |
| d Implementation plan | 0.5 | 0.2 | −0.3 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 1.5 | 0.3 | −1.2 |
| g Testing | 1 | 0.1 | −0.9 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.0 | −0.25 |
| Unattributed | – | 0.0 | – |
| Total | 5.75 | 1.7 | −4.05 |

- **Variance**: the estimate was about 3× too high. Most planning time went into
  owner decisions (walker, scope widening), which show up in b. Test-first exec with a
  settled design is fast, and the parallel review rounds cost almost no active time.

### Scope Changes
- **Additions**: a shared `CWF::TaskPath::walk_task_tree` in place of a
  Workflow-private recursion (owner). Unreadable top-level directories are reported
  (owner). FR7 and FR8 were folded in from BACKLOG (owner). The progress tie was fixed
  here too (owner).
- **Removals**: migrating the other walkers onto `walk_task_tree` stays in BACKLOG as
  one task with 3 subtasks (owner).
- **Impact**: requirements to testing plans were re-run once. The estimate was not
  revised, and it was still generous.

### Quality Metrics
- **Test Coverage**: every AC maps to a named passing test. Fail-first was shown for
  every case that can fail on the old code; TC-S1 was covered at unit level (TC-V8).
- **Defect Rate**: none in testing. Review found 1 security issue (a file name ending in
  `\n` reached the label unclamped) and 1 test bug (a `qw` split that let a chmod
  restore miss its directory). Both fixed.
- **Performance**: the full suite is unchanged at 217 s.

## What Went Well
- Asking "have we fixed bugs in one walker and not another?" turned a local fix into a
  shared walker, and its migration into a planned follow-up.
- The byte-identical `validate --verbose` baseline was a cheap, strong regression guard
  for FR4.
- Folding three cheap BACKLOG items into a task already touching the same code.

## What Could Be Improved
- The f- review ran on the pre-fix changeset. The fixes after it (including a new
  label clamp) were not re-reviewed by the five-lens round; g-'s reviewers only saw the
  test record.
- `e-` kept a stale placeholder name after `c-` changed it. Nothing checks plan
  consistency across phases.
- Checks on file names use `$`, not `\z`, so a trailing newline passes. This was found
  by review, not by the design.

## Key Learnings
### Technical Insights
- In Perl, `$` matches before a trailing newline. Any allowlist guarding output must
  anchor with `\z`.
- `qw()` does not honour backslash-escaped spaces. Test fixture lists holding spaces
  must be quoted strings.
- Ties sorted from a hash are nondeterministic between calls in one process. Five tied
  candidates and 10 calls detect this without `PERL_HASH_SEED`.

### Process Learnings
- Estimates for a well-scoped bugfix with a settled design sit well below a Medium
  guess. Owner decision time is the variable, not code time.
- When fixes after a review change production code, they need another review of that
  code, not only a test-record review.

### Risk Mitigation Strategies
- The walker's contract fitting only its first caller (a High risk in a-) was
  handled by keeping name rules in the caller's `select` and croaking on unknown
  options. The migration task will test it.

## Recommendations
### Process Improvements
- After applying review fixes that touch production code in f-, re-run at least the
  security reviewer on the fix diff before closing f-.

### Tool and Technique Recommendations
- None beyond the above.

### Future Work
- Walker migration (existing BACKLOG entry, 3 subtasks), including sharing the
  unreadable-violation builder between Workflow and Consistency.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-29
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-` to `e-` in this directory. Exec: `f-`, `g-`.
- Review reports: `changeset-reviews/implementation-exec/c6482013b4d8-1790665871/`.
- Checkpoint commits: `checkpoints/288-...` branch (created at squash).
