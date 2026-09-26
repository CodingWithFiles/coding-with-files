# Make the review-lens denominator phase-aware - Plan
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Baseline Commit**: 297bd71a63eb1c394cce85d272238c5b85957aaf
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make the review-lens denominator phase-aware, so that a phase which by design runs a
narrower reviewer MAP can reach `review_complete` and advance the review anchor.

**Why (intent):** `CWF::TaskState::review_complete` measures every phase against a fixed
five-lens denominator (`.cwf/lib/CWF/TaskState.pm:442`) — Security, Best-Practice,
Improvements, Robustness, Misalignment. `cwf-testing-exec` runs a **two-reviewer** MAP by
design (Security, Best-Practice only), so a `g-` file can never record the other three and
`review_complete(g-…)` is structurally false for every task, always. The anchor never
advances past `g-`; `j-` inherits `g-`'s value and the retrospective's window re-ships the
entire testing phase. The fail direction is **wide** — a larger window than needed, never
smaller — so this is a lost saving rather than a correctness hole, and no test goes red for
it. It was invisible until Task 254 added the outcome line naming the sha's source
(`inherited from g-testing-exec.md` rather than `this phase's checkpoint`).

**Explicit request:** From BACKLOG (Priority: Very High, identified in Task 254
testing-exec): *"Review-lens denominator is phase-blind, so review_complete is always false
for testing-exec"*. No further deliverables named by the user beyond fixing this.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A testing-exec phase whose reviewers all reached a terminal state is judged complete,
      and its checkpoint advances the review anchor to that phase's own commit.
- [ ] A phase that runs the full reviewer set is still judged incomplete when any one of
      those reviewers is missing or non-terminal — the existing behaviour is unchanged.
- [ ] A phase whose expected reviewer set is unknown continues to fail **wide** (judged
      incomplete), never narrow.
- [ ] The retrospective's review window starts at the testing phase's own commit rather
      than re-shipping the whole testing phase.
- [ ] The expected reviewer set per phase has one authority; a future change to a phase's
      MAP does not require editing an unrelated second list.

## Original Estimate
**Effort**: <1 day
**Complexity**: Low
**Dependencies**: `CWF::TaskState` and its callers (`cwf-checkpoint-commit`); the
reviewer-MAP declarations in the `cwf-testing-exec` and `cwf-implementation-exec` skills.

## Major Milestones
1. **Establish the per-phase expected reviewer set**: determine, for each phase that has a
   review concept, which lenses that phase is supposed to record.
2. **Make the completeness judgement consult that set** instead of the fixed five.
3. **Prove both directions**: narrower-MAP phase can complete; full-MAP phase still cannot
   complete on a partial record; unknown phase still fails wide.

## Risk Assessment
### High Priority Risks
- **Narrowing the fail direction**: any change here can turn a "judged incomplete" into a
  "judged complete" for a phase that genuinely was not reviewed — which drops unreviewed
  content out of every later review window. This is the one forbidden direction.
  - **Mitigation**: default-deny on an unrecognised phase; add a test asserting a phase with
    no known expected set stays incomplete; keep the `deferred` code-review short-circuit
    decisive.
- **Denominator drift**: the expected set is stated in the skills (prose) and consumed by
  code. Two copies diverge silently, which is how this defect arose in the first place.
  - **Mitigation**: single authority for the per-phase set, cited (not copied) by whichever
    side does not own it.

### Medium Priority Risks
- **Phase identification from a file path**: the judgement currently takes a file path, and
  deriving "which phase is this" from it is a new inference that can be wrong (subtask dirs,
  v2.0 filenames such as `a-plan.md`, non-standard names).
  - **Mitigation**: treat an underivable phase as unknown → fail wide; cover legacy
    filenames in tests.
- **Anchor movement changes existing review windows**: once `g-` completes, `j-`'s window
  shrinks. A reviewer that relied on seeing the whole testing phase sees less.
  - **Mitigation**: confirm against the review-anchor contract that a per-phase window is
    the intended behaviour; this is what the anchor exists to do.

## Dependencies
- `.cwf/lib/CWF/TaskState.pm` (`review_complete`, `@REVIEW_LENSES`) and its test file.
- `cwf-checkpoint-commit`, the sole consumer of the completeness judgement.
- The reviewer-MAP declarations in `cwf-implementation-exec` and `cwf-testing-exec`.

## Constraints
- Core Perl modules only; `use utf8;`; no non-core dependencies.
- `.cwf` script permission ceilings are recorded — restore recorded modes after editing.
- Behaviour must remain fail-wide by default; no change may make a window narrower than the
  content actually reviewed.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where does the per-phase expected reviewer set live — in the library beside the
  completeness judgement, in a data file both the skills and the code read, or derived at
  read time from the record shape?
- How is the phase identified for a given wf file — from the filename's letter prefix, from
  a field inside the file, or passed in by the caller that already knows?
- Should the expected set be keyed by phase letter, or by review *shape* (plan vs exec),
  given the plan shape already runs all five?
- What is the behaviour for a phase with no review concept at all (`a`, `e`, `h`, `i`, `j`)
  — is today's "never complete" preserved as intent, or does it also become phase-aware?
- Does anything other than `cwf-checkpoint-commit` consume this judgement, and would a
  narrower window there change a reviewer's inputs?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — single function plus its tests, well under a day.
- [x] **People**: No — one contributor, one library.
- [x] **Complexity**: No — one concern: what the completeness denominator should be.
- [x] **Risk**: One high-priority risk (fail-direction), but it is mitigated by tests in the
      same changeset, not by isolation.
- [x] **Independence**: No — the denominator source and its consumer must change together.

**Verdict**: 0 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. `review_complete` now takes a phase letter and measures
against a three-way union (map ∪ recorded roster ∪ sections present), so a two-reviewer
`g-` phase completes and advances the anchor, a full-MAP phase still fails on a partial
record, and an unknown or empty set still fails wide. Estimate `<1 day` vs 2 days actual:
the nine-line change matched, the review path around it did not.

## Lessons Learned
The estimate priced the diff, not the workflow the diff goes through — a hash-registered
library change carries a five-reviewer MAP whose findings are usually applied (24 here).

The open-decisions list asked the right question ("where does the per-phase expected set
live") but stopped one step short of D8: a static map answers what a phase *should* run,
never what it *did*. That gap was the original defect and it recurred in the plan.

Retiring the medium risk by not taking it (the caller passes the phase letter; nothing is
inferred from a path) was cheaper than the mitigation the plan proposed for it.
