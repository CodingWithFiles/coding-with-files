# Exec size checked against stated trade-offs - Plan
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Baseline Commit**: e688543bfc847388c21b5e7135836bc15fd78841
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
312 a- § Goal item 6: "exec compares the size of the result against the plan's own
trade-off statement; j- records where the model was overridden and why."

Inherits 312 c- DD1–DD5 and b- FR1.2/FR1.7.

**Why (intent):** 312 a- § Why: plans grow every round and a simpler shape is never
examined. 312.1 made d- state what the change spends and buys and an expected size, but
nothing reads that statement back. Without a comparison, a change that grows well past
its plan goes unremarked, and a decision that overrode the model leaves no record for
the next task to learn from.

**Explicit request** (312 a- § Goal item 6, verbatim):
1. "exec compares the size of the result against the plan's own trade-off statement"
2. "j- records where the model was overridden and why"

**Useful?** Yes at a small cost: it closes the loop 312.1 opened, and without it d-'s
`**Expected size**` is a number nobody checks. The alternative is leaving the comparison
to the retrospective author's memory, which 312.1's j- shows is done by hand.
- "exec compares the size of the result against the plan's own trade-off statement":
  costs one measurement and one recorded comparison per f-; the size is already counted
  by the changeset helper, so the measure itself need not be new code.
- "j- records where the model was overridden and why": costs one j- section; the
  alternative, inferring overrides from review records, loses the reason.

**Existing code touched:** `security-review-changeset` (its edit-line count is the
measure), the f- and j- pool templates, `implementation-execution.md` and
`retrospective.md`, the `cwf-implementation-exec` and `cwf-retrospective` skills, and
the `**Expected size**` slot 312.1 added to d- (read, not changed).

Out of scope: the d- slot's format (312.1, done); reviewer grading and finding
resolution (312.2, 312.3, done).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] When a new task finishes f-, its f- record shows the measured production
  edit-lines beside d-'s expected size, without the author running `git diff` by hand.
- [ ] A measured size well past the expected one is visible in that record as a
  variance, and the author states why, or what the excess bought.
- [ ] d-'s `unknown: <reason>`, or a d- with no `**Expected size**` (older tasks), gives
  a recorded "no comparison" with its reason, never an error or a silent gap.
- [ ] A new task's j- has a place to list each decision where the model was overridden,
  with the reason, and says "none" when there were none.
- [ ] `prove -rQ t/` passes and `cwf-manage validate` shows only known items.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 0.6 h · g Testing: 0.3 h · h Rollout: 0.05 h
- i Maintenance: 0.05 h · j Retrospective: 0.1 h · **Total**: 2.3 h
**Complexity**: Low
**Dependencies**: 312.1 (d-'s `**Expected size**` slot, merged into the parent)

## Major Milestones
1. **Measured**: f- records the measured size beside the expected one.
2. **Compared**: a variance past the expected size asks for a reason.
3. **Overrides recorded**: j- lists where the model was overridden and why.

## Risk Assessment
### High Priority Risks
- **A size gate that blocks good work**: treating the expected size as a cap would
  punish an honest estimate and invite padded ones.
  - **Mitigation**: compare and record, never refuse; the author's reason settles it.
- **Two size counts that disagree**: a second counter beside the changeset helper's
  would drift from it.
  - **Mitigation**: one counting basis, the one d- already cites.

### Medium Priority Risks
- **Measure window**: f- spans several review rounds; counting from the wrong anchor
  measures only the last fix round.
  - **Mitigation**: fix the window in b-/c- against the definition d- already states
    ("the whole f- phase, counted from its review anchor").
- **Boilerplate overrides**: j- fills "none" by reflex.
  - **Mitigation**: say what counts as an override, so "none" is a checked answer.

## Dependencies
- `.cwf/docs/workflow/phases/implementation-planning.md`, "Trade-offs and size" (312.1).
- `security-review-changeset`'s counting basis.

## Constraints
- Templates and phase docs shape new tasks only; no migration of existing phase files.
- Perl core only for any code or test.
- Hash-recorded files refreshed in-diff (`hash-updates.md`).

## Open Decisions
- Is the comparison computed by a helper (deterministic) or written by the author from
  a printed count? (b-/c-)
- Which window is "the whole f- phase": from f-'s first review anchor to its last, and
  how are subtask f- phases counted for a parent? (c-)
- What variance asks for a reason: any excess, a ratio, or a fixed margin? (b-)
- What counts as "overriding the model" for j-: a declined finding, a d- trade-off that
  spent a higher objective for a lower one, an owner decision, or all of these? (b-)
- Where the comparison lives: f-, g-, or j-'s Variance Analysis? (c-)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? No — ~2.3 active hours.
- [x] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? No — two (size comparison, override record).
- [x] **Risk**: High-risk components needing isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes, but each is small; no split.

No signals triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Both requests delivered: g- records size against plan, j- records overrides. 1.3 active hours against 2.3 estimated.

## Lessons Learned
The subtask baseline widened b- round 1 to all of 312.1–312.3 (backlog item recorded).
