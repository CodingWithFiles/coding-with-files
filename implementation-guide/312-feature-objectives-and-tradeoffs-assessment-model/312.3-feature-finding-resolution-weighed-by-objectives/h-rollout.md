# Finding resolution weighed by objectives - Rollout
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 3d652c8d72d693315f79c92132d690622c679361

## Goal
Ship `declined`, the per-finding gate and the step back to CwF installs.

## Deployment Strategy
- **Strategy**: subtask branch, fast-forwarded into the parent 312 branch at j-. It
  reaches installs through the owner's normal release (`cwf-manage update`). Tagging,
  release and the merge to main are the owner's.
- **Compatibility**: no format version change. Legacy `dropped` records still read as
  `declined`, and a round with no decline is judged exactly as before. A finished
  phase's verdict cannot change.
- **What users see**:
  - `--resolution=dropped` is refused, naming `declined`.
  - From a phase's second counted round, `applied`, `declined` and `backlog` need a
    `- step-back:` line.
  - A flag on a lens that reported no findings is refused.
  - The status JSON key `dropped` is now `declined`. No consumer outside this
    repository's tests exists.
- **Live in this repository already**: the skills and helpers are the working tree's,
  so 312.3's own f- used them, and the remaining 312 subtasks will too.

## Pre-Deployment Checklist
- [x] Reviews: d- 3 rounds; f- 3 rounds, agent-closed with 1 minor finding declined;
      g- 2 rounds, clean
- [x] `prove -rQ t/` green (179 files, 3780 tests)
- [x] `cwf-manage validate`: only the 3 sibling-branch CONSISTENCY items
- [x] Hashes refreshed in the same commits as the edits
- [x] Docs: `plan-review.md#weighing-a-finding`, the glossary, the five skills

## Rollback Plan
- **Triggers**: an owner stop on a round that should have closed, or a refusal with
  no route out. A stray legacy flag on a no-findings lens now goes to the owner at
  both gates; the owner waiver clears it.
- **Procedure**: revert the 312.3 squash commit on the parent branch and refresh the
  six hashes back. Records already holding `declined` stay readable only with this
  change, so before reverting, the owner waives any open round that holds one.

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
No separate deployment: the change takes effect on the branch. Rollout proper is the
owner's release of the 312 parent.

## Lessons Learned
*To be captured during retrospective*
