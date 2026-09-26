# Seed all tasks with correct/clear/simple/efficient - Plan
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Baseline Commit**: c34cc2078b08a9740fcc138ac0d108897e0351f4
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make correctness, clarity, simplicity and efficiency — in that order — the first four
requirements carried by **every** CwF task, so that a reviewer has standing grounds to
fail a change for being more complex than the problem requires.

**Why (intent):** Work in this repo keeps shipping solutions more complex than the
problem needs. Complexity is never *named* as a requirement, so no phase can fail a
change for it: the simplicity lenses are advisory and fire at review time, after the
design has already been chosen. Naming the four as requirements moves the constraint
upstream, to where it can still shape a design cheaply.

**Explicit request:** "we need 4 new requirements that are the first four requirements
for **all** tasks", verbatim and in this order:

1. Correct — It has to actually work and produce the right result. Nothing else matters
   if it's wrong.
2. Clear — Once it's correct, it needs to be understandable — by others, and by you in
   six months. Unclear code hides bugs and slows everyone down.
3. Simple — Prefer the least complex solution that satisfies correctness and clarity.
   Simplicity reduces surface area for bugs and makes future changes cheaper.
4. Efficient — Only after the above should you optimize for performance. Premature
   optimization often sacrifices clarity or correctness for speed you may not even need.

<!-- The wording above is the user's, reproduced verbatim including US spelling in
     "optimize"/"optimization". Do not silently re-spell or re-word it; any change to
     the text is an owner decision. -->

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A newly created task of **every** supported type (feature, bugfix, hotfix, chore,
      discovery) carries the four, in the stated order, ahead of any task-specific
      requirement — verified by creating one of each and reading the result
- [ ] The four appear with the user's wording intact — no paraphrase, no reordering, no
      renumbering that puts a task-specific requirement above them
- [ ] A reviewer reading a plan or a changeset can cite a specific numbered requirement
      when rejecting a needlessly complex change, and the effect of that citation
      (blocking or advisory) is stated in one place rather than left to the reviewer
- [ ] Review-lens scoring is unchanged in meaning: adding four boilerplate requirements
      to every task does not silently inflate or deflate any existing coverage ratio
- [ ] No second, divergent copy of the ordering exists — existing statements of design
      priority are reconciled with the four, not left to contradict them

## Original Estimate
**Effort**: <1 day
**Complexity**: Low (edit volume) / Medium (placement decision)
**Dependencies**: None external. Touches the template pool, the plan/exec review lenses,
and the requirements skill.

## Major Milestones
1. **Placement settled**: a single decided home for the four that reaches all five task
   types, including the three with no `b-requirements-plan.md`
2. **Templates emit them**: new tasks of every type carry the four by construction, not
   by an author remembering to type them
3. **Review lenses reconciled**: the four are citable at review time, their blocking
   status is stated, and denominator handling is settled

## Risk Assessment
### High Priority Risks
- **Boilerplate blindness**: four identical requirements at the head of every task
  become invisible — read past, never applied. Restating them does not by itself change
  a design.
  - **Mitigation**: pair the wording with a review-time hook that names them, so they
    are cited rather than merely present. Decide the hook in design, not here.

### Medium Priority Risks
- **Two sources of truth**: `c-design-plan.md.template` already carries
  `Testability → Readability → Consistency → Simplicity → Reversibility`. Adding a second
  ordering without reconciling them leaves the workflow contradicting itself.
  - **Mitigation**: treat reconciliation as in-scope; surface to the owner if the two
    cannot be merged without changing the user's wording.
- **Denominator distortion**: Task 255 made the review-lens denominator phase-aware.
  Four new always-present requirements may shift ratios without any real change in
  coverage.
  - **Mitigation**: settle inclusion/exclusion explicitly before touching the lenses.
- **Retrofit ambiguity**: in-flight and historical tasks predate the four.
  - **Mitigation**: scope to newly created tasks; no retrofit of existing task files.

## Dependencies
- `.cwf/templates/pool/` — the a/b/c templates and the per-type symlink sets
- `.claude/skills/cwf-requirements-plan/` and the plan/changeset review lens agents
- Task 255's phase-aware review-lens denominator

## Constraints
- The four are the user's words; the ordering and the wording are given, not derived
- Only `feature` and `discovery` have a `b-requirements-plan.md`; `bugfix`, `chore` and
  `hotfix` do not. All five have `a-task-plan.md`
- Templates in `.cwf/templates/pool/` are hash- and permission-tracked; changes require
  the recorded-manifest update path
- No retrofit of existing task directories

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where do the four live so that they reach all five task types — the `a-task-plan.md`
  template (the only file every type has), the `b-requirements-plan.md` template plus a
  second home for the three types without a b phase, or a referenced shared document
  that each template points at?
- Are the four repeated verbatim per task, or referenced by pointer? Verbatim is visible
  but four copies per task and drifts; a pointer is single-source but easy to read past.
- Do the plan and changeset review lenses treat a violation of these as **blocking** or
  **advisory**? Today simplicity findings are advisory.
- Do the four count toward the review-lens denominator, or are they excluded as
  boilerplate?
- How is `c-design-plan.md.template`'s existing
  `Testability → Readability → Consistency → Simplicity → Reversibility` reconciled with
  the new ordering — replaced, subordinated, or left alongside?
- Does anything enforce ordering and non-removal at authoring time, or is the
  template's initial content the whole mechanism?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — under a day
- [x] **People**: No — single author
- [x] **Complexity**: No — one concern (where the four requirements live and what citing
      them does); template edits and lens edits are two faces of it, not two concerns
- [x] **Risk**: No high-risk component needing isolation
- [x] **Independence**: Parts are sequential, not separable — lens handling depends on
      the placement decision

**Verdict**: 0 of 5 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 260
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All five success criteria met. The four are defined once, in
`.cwf/docs/conventions/standing-requirements.md`, and spliced into every new task's
`b-requirements-plan.md` by `template-copier-v2.1`; `plan-mechanical-check` compares
them back at requirements review, so they are citable rather than merely present. The
`c-` design-priority ordering was subordinated, not duplicated. Review-lens denominators
are unchanged in meaning.

Two things the plan did not foresee, both consequences of the placement decision:
- The four live in the requirements file, so `bugfix`, `chore` and `hotfix` **gained a
  `b-` phase they did not have** — three symlinks, three `%WORKFLOW_FILES` entries and a
  `SubtaskGate` carve-out for legacy subtask directories.
- That widening exposed a **double encoding** of the per-type step set (symlinks vs
  `%WORKFLOW_FILES`) that nothing had ever reconciled. A drift gate now fails when they
  disagree.

Effort: 2 days against an estimate of `<1 day`. 95 files changed (+8963/−196), suite
1513 → 1556, `cwf-manage validate` OK.

## Lessons Learned

- **The estimate priced the edit; the cost was in the decision.** This plan's own risk
  register called placement the Medium-complexity half and then estimated as though the
  Low half (edit volume) dominated. When a plan names a decision as the hard part, the
  estimate belongs to the decision.
- **An Open Decision carried into the design phase gets re-taken there.** Placement was
  listed here as open; the design chose `a-`, then reversed to `b-` in rev 2,
  invalidating the implementation and testing plans. Resolving it before the design
  would have saved a full cycle.
- **The top risk's mitigation was the right one.** "Boilerplate blindness" was answered
  by pairing the wording with a review-time check that cites it — deciding that hook in
  design rather than here was correct, but it is what made placement load-bearing.
