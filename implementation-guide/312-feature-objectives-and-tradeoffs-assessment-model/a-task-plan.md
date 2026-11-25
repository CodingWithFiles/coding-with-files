# Objectives and tradeoffs assessment model - Plan
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Baseline Commit**: d7191263a6cb402d7eba20fd4fb2e32b0ab7c05d
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make "objectives and their tradeoffs" a first-class assessment model for every CwF
decision: every decision CwF makes or prompts is judged against one shared model, for the
project as a whole, for each task, and for each part of a task.

**Why (intent):** CwF has no shared way to weigh a decision. Review findings are applied
without being weighed, plans grow with every round, lenses contradict each other with
nothing to reconcile them, and nothing asks whether an addition, or existing code, should
exist at all. Task 303.3 d- is the evidence: a one-off chore ran 7 review rounds (14, 13,
6, 7, 7, 6, 6 findings), every finding `applied`, fixes causing the next round's
findings, and a simpler shape never examined.

**Explicit request** (backlog entry `-Lx6bjfn-ttHY_LVc2Z-Cw`, plus the owner's addition
of 2026-11-24):
1. **The model**: four ordered objectives, each 1 ± 0.5 orders of magnitude (≈3–30×)
   less important than the one before; factors approximate, a project or task may set its
   own; a decision states which objectives it trades against which, and roughly by how
   much.
   1. **Useful?** Is it worth having at all?
   2. **Correct?** Security is one kind of correctness, not a separate rank.
   3. **Simple?** Simple to understand, and simple to use.
   4. **Efficient?** Least code, least maintenance, least run time.
2. **Standing requirements**: replace R1 Correct / R2 Clear / R3 Simple / R4 Efficient
   with the four objectives and their weights; clarity folds into "simple to understand",
   security into "correct".
3. **Plan phases**: a- asks "is it useful?" of the task and of each deliverable; b-, c-
   and d- state their trade-offs against the model; design.md's priority list
   (Testability → Readability → Consistency → Simplicity → Reversibility) is placed under
   it.
4. **Reviewers**: each lens grades a finding by the objective it serves and its rough
   weight; the improvements lens stops being the only voice for simplicity and
   efficiency; a conflict between lenses is settled by the model, not by applying both
   in turn.
5. **Finding resolution**: before `applied`, the author weighs each finding (useful?
   what does it trade? is there a simpler way to meet the concern, preferring one that
   removes the failure mode and fits other components or lasts? what could it break,
   checked against the code it relies on?); a `declined` resolution with its reason, so
   declining is as cheap as applying; chained findings across rounds prompt a step back
   to the plan's shape rather than another round.
6. **Exec and retrospective**: exec compares the size of the result against the plan's
   own trade-off statement; j- records where the model was overridden and why.
7. **Existing code is not exempt** (owner, 2026-11-24): "don't just assume that the way
   we've always done things is correct" — code that cannot stand up to the four
   objectives is a candidate for removal. Judge it when a change touching it is proposed
   ("the kairos moment"): a- and c- ask it of the code a task touches; reviewers may
   raise "remove this" against touched code; a removal states its trade-off; "it has
   always been done this way" is not a reason to keep it.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A new task's requirements carry the four objectives, in order, with their weights,
      in place of R1–R4; no other CwF doc ranks objectives in a way that contradicts them.
- [ ] Every plan phase (a- to d-) asks its author to state what the work trades against
      which objective, and a- and c- ask it of touched existing code as well as additions.
- [ ] Every review finding, plan and changeset, names the objective it serves and a
      rough weight, and a finding may propose removing touched existing code.
- [ ] An author can decline a finding with a recorded reason at the same cost as
      applying it, and two lenses' contradictory findings are settled by the model.
- [ ] Re-running the Task 303.3 d- review evidence under the new model shows fewer
      findings applied, at least one declined with a reason, and the lens contradiction
      (name check removed, then restored) settled once.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 1 h · b Requirements: 3 h · c Design: 4 h · d Implementation plan: 3 h
- e Testing plan: 2 h · f Implementation: 10 h · g Testing: 4 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 1 h · **Total**: 28 h
**Complexity**: High
**Dependencies**: standing-requirements splice and `plan-mechanical-check`; the ten
reviewer agent definitions; `cwf-record-finding-resolution` and the closure gate; the
Task 303.3 d- review records as evidence.

## Major Milestones
1. **Model defined**: the four objectives, weights and trade-off statement written once,
   as the single definitional home, with standing requirements replaced.
2. **Plans state trade-offs**: a- to d- prompt for trade-offs, including touched existing
   code; design.md's priorities sit under the model.
3. **Reviews grade by the model**: every lens tags findings by objective and weight;
   lens conflicts settled; "remove this" findings allowed.
4. **Resolution weighs findings**: the weighing step, a cheap declined-with-reason
   resolution, and the step-back on chained findings.
5. **Exec and j- close the loop**: size against trade-off statement; overrides recorded.

## Risk Assessment
### High Priority Risks
- **Changed reviewer behaviour is unverified**: wording changes to ten agents may not
  change what they report (Task 242 measured a 0/5 baseline on its premise wording).
  - **Mitigation**: replay against recorded fixtures (303.3 d-) with a pre-declared
    rubric, as Task 242 did; treat a null result as a finding, not a reason to iterate
    wording to fit.
- **Declining becomes the easy way out of security findings**: a cheap decline lowers
  the cost of skipping a correctness or security fix.
  - **Mitigation**: security stays owner-settled; a decline must name the objective it
    trades, and security-flagged findings keep their existing owner gate.
- **Integrity-tracked surfaces**: standing requirements, agent definitions and helpers
  are hash-tracked and compared by `plan-mechanical-check`; old tasks carry R1–R4.
  - **Mitigation**: change the definitional home once, recompute hashes through the
    normal path, and decide in b- how existing tasks' R1–R4 blocks are judged.

### Medium Priority Risks
- **Process cost rises instead of falling**: an extra weighing step per finding could
  add turns, the opposite of the intent.
  - **Mitigation**: the 5th success criterion measures applied/declined counts against
    303.3; keep the weighing to a few fields.
- **Overlap with neighbouring backlog entries** ("Give the exec-phase improvements
  reviewer the trade-off and ongoing-cost prior", "Weigh inverting the improvements
  reviewer's input", "Decide the Task 304 review-round recommendations").
  - **Mitigation**: b- states which of their parts this task absorbs and which stay
    separate.

## Dependencies
- Owner decisions at b- on weights' override surface and existing-task handling.
- Task 304's report (round limit and stopping rule) as related evidence.

## Constraints
- Perl core modules only; every changed instruction doc that binds agent behaviour is
  hash-registered.
- Agent definitions are session-cached: reviewer changes are live-tested in a fresh
  session.
- No backward-compatibility layers for in-flight tasks unless b- decides otherwise.

## Open Decisions
- Where does the model's single definitional home live (standing requirements itself, a
  new convention, or both with one citing the other)?
- How does a project or task set its own weighting factors, if at all, given standing
  requirements currently admit no override?
- How are existing tasks' spliced R1–R4 blocks judged by `plan-mechanical-check` after
  the change?
- Is `declined` a new resolution value, or is the existing `dropped` resolution
  (`cwf-record-finding-resolution`) widened to carry a required reason?
- How does a lens record objective and weight: free prose, a fixed field, or both?
- How are lens conflicts detected and settled: by the author at resolution, by the
  reduce step, or by a separate pass?
- What signals "findings chain across rounds", and what does the step back require?
- How does exec measure "size of the result" against the plan's trade-off statement?
- Which parts of the three overlapping backlog entries does this task absorb?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? ~28 active hours across docs, ten agents,
      helpers and a replay — likely more than a week of sessions.
- [ ] **People**: Does this need >2 people working on different parts? No — single
      developer.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — model and standing
      requirements; plan-phase prompts; reviewer grading; finding resolution and gate;
      exec/j- loop.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — reviewer
      behaviour change needs its own measured replay; resolution changes touch the
      closure gate.
- [x] **Independence**: Can parts be worked on separately? Yes, once the model's home
      is fixed: plan prompts, reviewer grading and resolution can each land alone.

**4 of 5 signals triggered — decomposition strongly recommended.** Proposed shape: this
task keeps the model definition and standing requirements (milestone 1) and the
cross-cutting b-/c-; subtasks 312.1 plan-phase prompts, 312.2 reviewer grading and lens
conflicts, 312.3 finding resolution, 312.4 exec/j- loop.

**Decision (owner, 2026-11-24): decompose as proposed.** 312's b–e plan milestone 1
(model definition and standing requirements) plus the cross-cutting decisions the
subtasks inherit; the subtasks are created afterwards, each with its own b–e. The
success criteria above stay the whole goal's; each subtask carries its share.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 312
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven requested items delivered, items 3–7 through 312.1–312.4. 7.0 active hours on 312 itself against 28 estimated for the whole.

## Lessons Learned
Decide decomposition here: two signals fired and the task was still planned as one.
