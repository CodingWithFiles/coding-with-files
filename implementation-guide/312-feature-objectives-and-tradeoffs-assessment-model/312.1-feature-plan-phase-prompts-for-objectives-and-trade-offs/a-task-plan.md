# Plan-phase prompts for objectives and trade-offs - Plan
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Baseline Commit**: e688543bfc847388c21b5e7135836bc15fd78841
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
312 a- § Goal item 3, less its design.md clause (312 c- DD5 retired that list):
"a- asks 'is it useful?' of the task and of each deliverable; b-, c- and d- state their
trade-offs against the model" — plus item 7's plan-phase half: "a- and c- ask it of the
code a task touches".

Inherits 312 c- DD1–DD5 and b- FR1.2/FR1.7.

**Why (intent):** 312 a- § Why: nothing asks whether an addition, or existing code,
should exist at all, so plans grow every round and a simpler shape is never examined
(Task 303.3 d-, 7 rounds). The model now exists (312 f-), reviewers grade by it (312.2)
and authors weigh findings by it (312.3). But the plan phases still never ask the
author to judge their own plan by it before review. Today only the c- template has a
per-decision `**Trade-offs**:` placeholder, and a-, b- and d- say nothing.

**Explicit request** (312 a- § Goal, verbatim):
1. "a- asks 'is it useful?' of the task and of each deliverable"
2. "b-, c- and d- state their trade-offs against the model"
3. "a- and c- ask it of the code a task touches" (item 7, plan-phase half), with
   "a removal states its trade-off; 'it has always been done this way' is not a reason
   to keep it".

Out of scope: design.md's priority list (retired by 312 c- DD5); reviewers'
"remove this" findings (312.2, done); exec-size comparison and j- overrides (312.4,
which reads the d- trade-off statement this task adds).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A new task's a- asks, for the task and for each named deliverable, whether it is
  useful, and an author filling it in records an answer for each.
- [ ] A new task's b-, c- and d- each ask for a statement of which standing requirements
  the plan trades against which, and roughly by how much. The d- statement is in a form
  312.4 can compare exec size against.
- [ ] A new task's a- and c- ask whether the existing code the task touches should stay,
  and require a stated trade-off for keeping or removing it; "it has always been done
  this way" is named as not a reason.
- [ ] No prompt restates the model's weighting: each cites
  `.cwf/docs/conventions/standing-requirements.md`.
- [ ] `prove -rQ t/` passes and `cwf-manage validate` shows only known items.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 0.4 h · g Testing: 0.3 h · h Rollout: 0.05 h
- i Maintenance: 0.05 h · j Retrospective: 0.1 h · **Total**: 2.1 h
**Complexity**: Low
**Dependencies**: 312 f- (the convention); 312.2 and 312.3 (merged into the parent)

## Major Milestones
1. **Prompts placed**: a-, b-, c-, d- templates and their phase docs ask the questions.
2. **Pinned**: tests pin the prompts and their citation of the convention.
3. **Usable by 312.4**: the d- trade-off statement's shape is fixed and documented.

## Risk Assessment
### High Priority Risks
- **Boilerplate answers**: authors fill each prompt with "useful: yes", which adds text
  and no judgement.
  - **Mitigation**: ask for the cost or alternative weighed, not a yes/no; keep each
    prompt to one line; plan reviewers see the answer.
- **Prompt sprawl**: four templates, four phase docs and skills each gain text, which is
  the growth 312 sets out to stop.
  - **Mitigation**: one prompt per phase, citing the convention; prefer an existing
    section over a new one.

### Medium Priority Risks
- **Template change vs existing tasks**: templates only affect new tasks; tests that pin
  template text may need updating.
  - **Mitigation**: run `prove` early; follow `hash-updates.md` for hashed files.

## Dependencies
- `.cwf/docs/conventions/standing-requirements.md` (312 f-).
- 312.4 consumes the d- trade-off statement.

## Constraints
- Templates in `.cwf/templates/pool/` only shape new tasks; no migration of existing
  phase files.
- Perl core only for any test.

## Open Decisions
- Where does each prompt live: in the template section, in the phase doc, or in the
  skill's Step 6 bullet? (b-/c-)
- Is a-'s usefulness answer one section, or a line per deliverable inside `## Goal`? (c-)
- What shape does d-'s trade-off statement take so that 312.4 can compare against it
  (e.g. an expected size or a named objective traded)? (c-, with 312.4's needs)
- Does c- ask about touched code per design decision, or once per plan? (c-)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? No — ~2 active hours.
- [x] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? No — one concern (plan-phase prompts) across four files.
- [x] **Risk**: High-risk components needing isolation? No — prose and templates.
- [x] **Independence**: Can parts be worked on separately? Partly, but they share one wording; no split.

No signals triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
