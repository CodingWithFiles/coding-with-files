# What belongs in the review cap denominator - Plan
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Baseline Commit**: 8feebd5ab81c0f6986a55a7526bad2c2c67164ac
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
What belongs in the review cap denominator

**Why (intent):** The review cap exists to stop unreviewed code shipping, but it is
implemented as *every production line between a fixed anchor and the worktree* rather than
*code no reviewer has seen*. The gap between those two has now produced four observed
failures, three over-counting and one under-covering, and each has been answered with a
disposition or a narrow patch at its own site. The recurrence is evidence that the model is
wrong, not that the patches were. Over-counting manufactures waivers over already-reviewed
code, which devalues the waiver exactly where the record is meant to carry weight, and pushes
towards fewer, larger, less-reviewed passes. Under-covering hands a reviewer a changeset
missing the file under review. Both are the cost of having no recorded fact to measure
against.

**Explicit request:** "the outcome from this discovery task should be to discover a solution
that cleanly and as simply as it can with a design for a mechanism to accurately track the
review windows so that we're not over or understating what should be reviewed". Also, from
the same session: fold the Task 231 entry
("security-review-changeset --wf-step=testing-exec misses tracked-file changes on
re-execution") into this task's scope as the under-coverage shape — done in `BACKLOG.md`
before this task was created, and carried here as shape 4.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope note (owner-visible).** The BACKLOG entry's own wording asks for "an assessment of
what the denominator should be … with the narrow fixes reconsidered against it". The owner's
request above is narrower and more demanding: the deliverable is a **design for a tracking
mechanism**, not an assessment that hands off to three narrow fixes. This task adopts the
owner's wording. The practical consequence is that shape 4 is load-bearing rather than an
addendum — a design that only ever *narrows* the window would satisfy the BACKLOG entry's
stated safety invariant yet still fail the owner's "not over or understating" bar.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The invariant the cap enforces is stated as a property over a phase's whole diff, in
      terms that can be checked against a task's recorded history — not as a rule about where
      an anchor points.
- [ ] A design exists under which each of the four observed shapes yields a review window that
      covers exactly the code no reviewer has seen: shapes 1–3 no longer count already-reviewed
      code, and shape 4 no longer omits changed code.
- [ ] The design identifies where the fact "this code has been reviewed" is recorded, such that
      a later window can subtract it and the subtraction can be demonstrated from the record
      alone — never inferred, so narrowing cannot be claimed without evidence.
- [ ] The design states whether a subtask's review evidence counts as its parent's, and that
      answer holds for the Task 275 case (~85% of a 5326-line parent window already
      dispositioned under its subtasks) without needing a waiver.
- [ ] The safety property — the union of a task's review windows covers the task's whole diff —
      is expressed so it can be tested, and every shape in the design is checked against it.
- [ ] The three narrow backlog entries subsumed here (the re-run narrowing bugfix, the
      manual-review capture gap, Task 231) each have a recorded disposition against the design:
      subsumed, still needed, or void.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: High
**Dependencies**: Read-only on the existing review-capture and disposition machinery; no
external dependencies.

## Major Milestones
1. **Ground truth**: reconstruct the four observed shapes from the task records that produced
   them, so the design is checked against real windows rather than hypotheticals.
2. **Model**: state the invariant and decide where the "already reviewed" fact lives and at
   what granularity it is subtracted.
3. **Design**: the tracking mechanism, taken to the simplest form that holds the invariant,
   with the parent/subtask and committed-vs-uncommitted questions answered.
4. **Reconciliation**: each of the four shapes and the three subsumed backlog entries walked
   through the design and dispositioned.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The design narrows windows correctly but opens a route to skipping code —
  the failure mode is silent, and it removes the very guarantee the cap exists to give.
  - **Mitigation**: treat the union-covers-the-whole-diff property as the acceptance gate for
    every shape, not as a closing check; include at least one adversarial case (a claimed
    narrowing with no supporting record) in the walkthrough.
- **Risk 2**: A discovery task ends as prose that nothing can act on, and the fourth narrow
  patch gets written anyway.
  - **Mitigation**: the deliverable is a design with a named record and a testable invariant;
    the reconciliation milestone forces a disposition on each subsumed entry.

### Medium Priority Risks
- **Risk 3**: The mechanism accretes — a new ledger, a new file, new lifecycle rules — and the
  cure costs more than the disease.
  - **Mitigation**: the owner's "cleanly and as simply as it can" is a stated acceptance
    condition; evaluate reuse of existing records (dispositions, preserved run keys, checkpoint
    anchors) before proposing any new artefact.
- **Risk 4**: This task's own review windows exercise the broken mechanism while it is being
  redesigned, so a breach here is likely.
  - **Mitigation**: expected, and useful as evidence — record any breach as a fifth data point
    rather than routing around it.

## Dependencies
- The task records carrying the four shapes: Task 275 and 275.3 (`f-`/`j-` files), Task 231.
- The existing review machinery as the subject of study: `security-review-changeset`,
  `cwf-record-code-review-disposition`, `cwf-checkpoint-commit`.
- Nothing depends on this task completing, but the three subsumed backlog entries are blocked
  behind it by intent — they must not be patched at their own sites first.

## Constraints
- Output is a design, not an implementation; any code change to the review machinery is a
  follow-on task.
- Forward-only, single-developer, linear git — no backward transitions, no multi-writer
  handling.
- The "already reviewed" fact must be a recorded artefact, never inferred from repository
  state alone.
- Whatever is recorded has to survive the existing integrity model rather than sit outside it.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where does the "this code has been reviewed" fact live — an existing disposition record, a
  preserved reviewer run key, the checkpoint anchor, or a new artefact?
- At what granularity is reviewed code subtracted from a window — commit, file, or hunk?
- Is a subtask's review evidence admissible as its parent's, and if so does that depend on how
  the subtask's branch reached the parent?
- Is the anchor→working-tree diff the authoritative changeset for every phase regardless of
  what is committed versus uncommitted, or does commit state still select the changeset?
- Does the design replace anchor resolution outright, or keep the anchor as a floor and
  subtract reviewed regions from it?
- What happens to a task already in flight when the mechanism changes — is any migration or
  back-compatibility needed, or is forward-only sufficient?
- Is the recorded evidence covered by the existing integrity mechanism, and if not, what makes
  it trustworthy?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
      — No. Estimated 1-2 days; the output is a design, not an implementation.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
      — No. Single-developer project.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
      — Yes: the denominator definition, where the reviewed-fact is recorded, the
      parent/subtask relation, and committed-versus-uncommitted authority.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
      — No. The risk is in the design being wrong, which isolation does not reduce; nothing
      ships from this task.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition
      — No, and this is the decisive one. The four concerns are one question asked four ways:
      deciding where the reviewed-fact lives determines the other three. Splitting them
      reproduces the exact failure this task exists to correct — four sites, four local
      answers, no model.

**Verdict**: 1 of 5 signals triggered; below the 2+ threshold. Do not decompose. The
follow-on implementation of whatever design emerges may well warrant subtasks — that
decision belongs to the task that does the work, not to this one.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met. The invariant is stated as a property over a phase's whole
diff (`c-` § "The Invariant"); all four shapes have walkthroughs derived from the record;
the reviewed fact is located in a recorded end (a tree sha, D2) so a subtraction can be
demonstrated rather than inferred; D5 answers the subtask question; the union property is
expressed with three adversarial cases; and all three subsumed entries carry a recorded
disposition. Duration ~1 day against a 1–2 day estimate.

**Risk 4 occurred three times**, as this plan anticipated, and each occurrence was recorded
as evidence rather than routed around — see `j-retrospective.md` § "Risk Mitigation
Strategies". That mitigation is the one that paid best.

**Caveat carried forward**: D5's adoption condition was later found unsatisfiable for the
commonest subtask shape. See `g-` § "The structural finding this surfaced".

## Lessons Learned
- Estimating a discovery task by design effort under-counts the falsification that makes the
  design trustworthy. The design phase was fast; the correction phase was unbudgeted and was
  where the best findings came from.
- Naming Risk 4 — *"this task's own review windows exercise the broken mechanism while it is
  being redesigned"* — turned three breaches from embarrassments into the design's strongest
  empirical support. Predicting a self-referential failure is worth doing explicitly.
- The `## Open Decisions` block did its job: every one of the seven questions was resolved in
  `c-` as a numbered decision, and none was resolved silently.
- This file uses the retired `§ "Heading"` citation form in places. It is left as written;
  the regression is recorded in `j-`.
