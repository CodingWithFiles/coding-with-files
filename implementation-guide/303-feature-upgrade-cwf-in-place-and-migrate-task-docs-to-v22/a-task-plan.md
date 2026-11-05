# Upgrade CwF in place and migrate task docs to v2.2 - Plan
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Baseline Commit**: 0c9e808c697031e1dbb8c8c0d3ccc2e7aa7af919
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Upgrade every task's phase files in this repository's
`implementation-guide/` (v1.x, v2.0, v2.1) to format v2.2: first by the migration v2.2
ships, then by hand for the phase files it cannot convert.

**Why (intent):** v2.2 (Task 302.6) ships a migration that every CwF install must run on its
phase files, and it has never been run from inside CwF. Running it here first, on the
largest task history there is, finds the failures before other installs hit them, and
moves this repository off the deprecated v2.1 rules so one set of review rules applies to
every task.

**Explicit request:** "create the 303 task to upgrade cwf from within cwf and also migrate
all the historical task docs, including the ones that won't mechanically migrate. do the
upgrade first, then the mechanical upgrades, then the ones we'll have to hand edit to fix."
Clarified 2026-10-25: "the upgrade" meant "upgrade the old task phase docs from v1.X / v2.1
to our new v2.2". So the upgrade and the mechanical migration are one step, and the order
is (1) the mechanical migration, (2) the hand-edited migrations. The owner expects issues
and holds a backup of the repository.

**Owner decisions:**
- *(2026-10-25, supersedes the 2026-10-13 reading)* No CwF install is upgraded anywhere.
  The 2026-10-13 record took "the upgrade" to mean an older CwF tag installed in a scratch
  repository and upgraded; that misread the request. Subtask 303.3, which executed it, is
  deleted. The one defect it found (an old script install fails validate on permissions)
  is in BACKLOG.md.
- *All phase files* (2026-10-13): v2.0 and v1.x phase files are brought to v2.2 too,
  not only v2.1.
- *Held phase files* (2026-10-13): run the mechanical migration first, then assess the
  phase files it did not or cannot convert; how each is fixed is decided after that
  assessment.
- *Decomposition*: subtasks in the requested order (see Decomposition Check).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every task's phase files in this repository read as v2.2, whatever format they started
      in, including the ones the mechanical migration holds (78 at the 302.6 dry run);
      none is excluded
- [ ] Each task whose phase files are changed by hand records what was changed and why
- [ ] `cwf-manage validate` passes with no deprecation count and no provenance violation;
      `prove -rQ t/` passes
- [ ] Every defect the migration exposes is fixed in this task or recorded in BACKLOG.md

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 2 h · d Implementation plan: 2 h
- e Testing plan: 1 h · f Implementation: 8 h · g Testing: 2 h · h Rollout: 0.5 h
- i Maintenance: 0.5 h · j Retrospective: 1 h · **Total**: 18.5 h
**Complexity**: High (first run of the migration on real history; 200+ tasks' phase files;
hand edits to history)
**Dependencies**: Task 302 (merged at `0c9e808c`): the v2.2 format and the migration

## Major Milestones
1. **Mechanical migration done**: every top-level task tree the migration converts unaided is at
   v2.2; the rest are listed with their blockers
2. **Remaining phase files done**: the listed ones assessed with the owner, fixed and at
   v2.2; nothing excluded
3. **Clean state**: validate reports no pre-v2.2 phase files; findings recorded

## Risk Assessment
### High Priority Risks
- **The migration fails on real history**: it has never run on this repository.
  - **Mitigation**: dry run (report) before any write; the owner's backup; stop and
    report on the first unexpected failure.
- **v2.0 and v1.x phase files have no converter**: the migration leaves them as they are.
  - **Mitigation**: assessed with the held phase files; whether they need a converter
    or hand edits is decided there.
- **Hand edits rewrite review history**: a held task's open item is a Finished
  phase the v2.1 gate refuses; resolving it means writing into a closed phase's record.
  - **Mitigation**: edits are listed per task with a reason, committed apart from
    the mechanical commit, and never fabricate a review that did not happen.

### Medium Priority Risks
- **Scale**: 200+ tasks' phase files and 202 judgement items (302.6 dry run) make one commit
  hard to review.
  - **Mitigation**: stepped commits per the migration's report/judgement/write order.
- **The migration's commit-provenance rules**: validate accepts a migrated record only
  from the mechanical commit, unchanged since; a hand fix after it breaks that.
  - **Mitigation**: settle the order of judgement and write commits in design.

## Dependencies
- The migration tool and its report from 302.6 (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`)
- The owner, for each hand-edit class

## Constraints
- Never merge, tag or release; the owner merges.
- Every commit passes validate and `prove -rQ t/`.
- No content-hash drift absorbed: a sha256 mismatch is surfaced, never recomputed away.

## Open Decisions
- Is the migration run once over all phase files, or in batches (by blocker class, or
  by task number) with a commit per batch?
- Decided after the mechanical migration, with the owner: how each held task's phase files are
  fixed (a migration change that lets a reason resolve a closure refusal on an
  already-Finished phase, or hand edits), and whether v2.0/v1.x phase files get a
  converter or hand edits.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: estimated 18.5 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the mechanical
      migration, the hand migration, and the defects either exposes
- [x] **Risk**: Are there high-risk components that need isolation? Yes: hand edits to
      history
- [ ] **Independence**: Can parts be worked on separately? No: strictly ordered

Two signals triggered. Owner decision: subtasks in the requested order, so a failure in
one stops before the next:
- **303.1** (bugfix, done) one decode-once/encode-once I/O method for all CwF Perl
- **303.2** (chore, done) stop and wait when an owner question times out
- **303.3** mechanical migration of this repository's phase files
- **303.4** assess and fix the phase files 303.3 could not convert, v2.0/v1.x included

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met. 35.9 h against 18.5 h: three defect subtasks the plan
did not foresee.

## Lessons Learned
See j-retrospective.md.
