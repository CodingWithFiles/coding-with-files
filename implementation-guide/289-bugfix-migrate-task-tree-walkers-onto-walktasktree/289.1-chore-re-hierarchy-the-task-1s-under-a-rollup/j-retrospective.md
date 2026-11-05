# re-hierarchy the task 1s under a rollup - Retrospective
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-30
- **Review Anchor**: 85fe3d0b6547f4959d13a1553526f900bc70c77b

## Executive Summary
- **Duration**: 0.8 active hours against 1.3 estimated.
- **Scope**: As planned. The three duplicate task 1s now sit under
  `1-chore-rollup/` as 1.1–1.3, with their history intact. The phase baseline is
  re-keyed.
- **Outcome**: Success. The tree has no duplicate numbers, so 289.2's broken-tree
  die will not fire on this repo.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289.1` on 2026-09-30 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | −0.2 |
| b Requirements | 0.2 | 0.3 | +0.1 |
| c Design | n/a | – | – |
| d Implementation plan | 0.2 | 0.2 | 0.0 |
| e Testing plan | 0.1 | 0.0 | −0.1 |
| f Implementation | 0.3 | 0.1 | −0.2 |
| g Testing | 0.2 | 0.1 | −0.1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.1 | 0.0 | open |
| Unattributed | – | 0.0 | |
| Total | 1.3 | 0.8 | −0.5 |

- **Variance**: Execution was pure renames and header edits, so f and g came in
  under. The time went to requirements: pinning down exactly which baseline entries
  change.

### Scope Changes
- **Additions**: two BACKLOG entries found during exec. `cwf-checkpoint-commit`
  hardcodes a stale attribution and does not wrap the why-text.
  `security-review-changeset` leaves intent-to-add entries staged when its restore
  hits `index.lock`.
- **Removals**: none.
- **Impact**: none on delivery.

### Quality Metrics
- **Test Coverage**: AC1–AC6 each have a passing case (g-).
- **Defect Rate**: none in the deliverable.
- **Performance**: n/a.

## What Went Well
- The rename commit is 10 `R100` entries with no content change, so
  `git log --follow` traces every file back to its first add.
- Before the move, planning had already confirmed that `phase-baseline.json` is the
  only live record keyed on the old paths. The refresh diff matched FR5 exactly.
- The scratch `tree-check.pl` scan gave an independent check of the same rules
  289.2 will enforce.

## What Could Be Improved
- My three hand-written commits (`8cea0fef`, `9996b6a5`, `56639e18`) used
  `Co-Authored-By:` instead of the project's kernel-style `Co-developed-by:`. The
  harness default won over the convention. Left in history; the squash message uses
  the right form.
- `update-phase-baseline` needs a TTY. The `!` prefix cannot supply one, which cost
  a round-trip before the owner ran it in their own terminal.
- A background git process held `index.lock` during `security-review-changeset`.
  Five intent-to-add stubs were left staged, and four had to be unstaged by hand
  before the checkpoint.

## Key Learnings
### Technical Insights
- Keep renames alone in their own commit: it keeps `R100` intact and makes
  `--follow` reliable.
- Subtask off-set phase files are not scanned (BACKLOG). Moving tasks under a
  rollup therefore removes two off-set warnings, rather than keeping them.

### Process Learnings
- Owner-only, TTY-guarded steps should be named up front in the plan together with
  how to run them. Here "in your own terminal, not `!`".

### Risk Mitigation Strategies
- Checking the stale-record risk by a repo-wide search at planning time worked.

## Recommendations
### Process Improvements
- Make the checkpoint helper take the attribution as a required flag (BACKLOG, owner
  decision recorded).

### Tool and Technique Recommendations
- `security-review-changeset` should retry the restore on lock contention and fail
  loudly (BACKLOG).

### Future Work
- 289.2–289.4, then 289's f-, g- and j-.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-30
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `chore/289.1-re-hierarchy-the-task-1s-under-a-rollup-checkpoints`
- Review report: `changeset-reviews/implementation-exec/c16431be5e7b-1790798712/misalignment.md`
