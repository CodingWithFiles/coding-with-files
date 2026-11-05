# Mechanical v2.2 pass over the phase files - Plan
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Baseline Commit**: 0cb7e8ddb6733402114d3cdddcb4d07d756089af
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Run the shipped `migrate-v2.1-to-v2.2` once over this repository's `implementation-guide/`,
converting every top-level task tree it converts unaided, and list every task directory it
leaves behind with its blockers.

**Why (intent):** the first of parent 303's two steps (see 303 a- "Explicit request": the
mechanical migration first, then the hand-edited ones). Running the shipped migration on the
largest task history there is finds its failures before other installs hit them, and the
list it leaves is 303.4's input.

**Explicit request:** none stated for 303.3 beyond the parent's: "upgrade the old task phase
docs from v1.X / v2.1 to our new v2.2", mechanical migration first. The method is fixed by
303 c- D2 and d- Step 1.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every top-level task tree the migration converts unaided reads v2.2, committed apart
      from any judgement change
- [ ] Every task directory not at v2.2 is listed with its blockers and committed before any
      hand change (parent AC3)
- [ ] Every committed change to a phase file is a format line (parent FR9); no review
      verdict is invented or altered
- [ ] `cwf-manage validate` passes after every commit; `prove -rQ t/` passes
- [ ] Every unexpected failure is recorded with its fix or BACKLOG entry (parent AC1)

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.5 h · c Design: n/a · d Implementation plan: 0.75 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6.5 h
**Complexity**: Medium (one run, but on 200+ tasks' phase files never migrated before)
**Dependencies**: parent 303 c- D2 and d- Step 1; the migration shipped by Task 302

## Major Milestones
1. **Pre-checks clean**: scratch scripts proven by failing runs; census, held-back set and
   no open phase with a launched review round
2. **Mechanical commit**: judgement commit, then `--write` passed by the gate and committed
3. **FR5 list committed**: every task directory not at v2.2, with its blockers

## Risk Assessment
### High Priority Risks
- **The migration fails part way on real history**
  - **Mitigation**: report mode before any write; the gate stages nothing unless every
    check passes; a stopped run is undone and redone (parent d- Step 1.11); the owner holds
    a backup.
- **An open phase hides a launched review round** that the migration would close without a
  verdict
  - **Mitigation**: the open-phase check stops the task before any write (parent c- D4).

### Medium Priority Risks
- **Something other than the migration changes a file between `--write` and staging**
  - **Mitigation**: gate and staging run in one process; the remaining risk is in BACKLOG
    ("migrate-v2.1-to-v2.2 does not check an uncommitted migrated tree's bytes").

## Dependencies
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` and the CwF helpers parent d- names
- The owner, to approve the `--write` command

## Constraints
- No change to CwF code (parent c- D4); scratch scripts are not committed.
- `--write` runs only on the owner's prompt for its literal command; no allow rule is added
  (parent NFR4).
- Never merge, tag or release. A sha256 mismatch is surfaced, never recomputed away.

## Open Decisions
None open — the method, gate and remedies are fixed in parent 303 c- D2 and d- Step 1; how
each left-behind class is fixed is 303.4's decision with the owner.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one migration run
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated: this
      subtask is the isolation
- [ ] **Independence**: Can parts be worked on separately? No: strictly ordered

No signal triggered.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
196 of 274 v2.1 trees migrated; 78 closure-blocked trees, `1-chore-rollup` and the
v2.0 trees listed in `open-task-dirs.md` for 303.4. 4.3 active hours against 6.5
estimated. See `j-retrospective.md`.

## Lessons Learned
See `j-retrospective.md`.
