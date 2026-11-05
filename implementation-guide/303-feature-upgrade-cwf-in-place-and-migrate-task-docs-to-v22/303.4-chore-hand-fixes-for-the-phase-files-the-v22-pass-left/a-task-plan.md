# Hand fixes for the phase files the v2.2 pass left - Plan
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Baseline Commit**: a198fe63c830319b38ecbd58864dd9faa7eeeede
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Bring to v2.2 every task directory 303.3's mechanical pass left below it: the 122 rows
of `../open-task-dirs.md`. That is the 78 v2.1 top-level task trees with open closure
items (95 task directories, 204 items), held-back tree `1-chore-rollup`, and the 27 v2.0
task directories. This is parent 303's milestone 2 (D3; FR6–FR9, FR12).

**Why (intent):** parent 303's goal: every task in this repository under one set of
review rules, so the v2.1 path can go, with nothing excluded. The cases left here are the
ones no tool converts unaided, which is where installs will need guidance.

**Explicit request:** "do the upgrade first, then the mechanical upgrades, then the ones
we'll have to hand edit to fix" (303's a-). For this subtask: "create subtask 303.4",
after confirming it covers the hand edits and the non-deterministic cases.

**Measured 2026-10-26** (`open-task-dirs.md` and the `.migrations/v2.2/` records):
- the only open-item class is `closure` (the v2.1 closure gate refuses). By `found:`:
  `round-end-unusable` 138, `evidence-free` 43, `disposition-unverified` 15,
  `undecidable-heading` 6, `post-round-change` 2. By phase: b- 2, d- 66, f- 73, g- 63;
- no v1.x phase files: every `[a-j]-*.md` under `implementation-guide/` has a
  `Template Version` line, and no tracked file has a v1.0 phase name.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every task directory in this repository, subtasks included, reads as v2.2; none is
      excluded, unless the owner records an exception and 303's success criteria change
      to match
- [ ] No phase reads more reviewed, resolved or finished than its history shows (FR8);
      every changed line is a format line (FR9)
- [ ] Each task directory changed by hand records what changed and why (FR7)
- [ ] Validate passes with no deprecation count and no provenance violation after every
      commit; `prove -rQ t/` passes
- [ ] Every defect met is fixed here or recorded in `BACKLOG.md` (FR10)

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: n/a · d Implementation plan: 2 h
- e Testing plan: 0.5 h · f Implementation: 6 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 11.5 h
**Complexity**: High (history edits under FR8; one class, `round-end-unusable`, may
have no route that neither re-reviews nor changes code)
**Dependencies**: 303.3 (merged into 303's branch at `a198fe63`): the migrated trees, the
records and `open-task-dirs.md`

## Major Milestones
1. **Means agreed**: the owner's decision for each class, and any abandoned task, written
   into `open-task-dirs.md` before the first hand change
2. **v2.0 task directories at v2.1**: tree 1's subtasks first, then tree 1 and the rest
   through the shipped migration
3. **Closure classes cleared**: each class's v2.1 trees through the judgement/mechanical
   sequence, one class at a time
4. **Clean state**: the census reports only v2.2; validate and the suite pass

## Risk Assessment
### High Priority Risks
- **`round-end-unusable` has no record-only route**: 138 items. The gate's own routes are
  re-running the review step (on historical phases) and nothing else; the owner's waiver
  does not clear it.
  - **Mitigation**: put the class to the owner in b-/d- with the options and their cost
    (re-review, a bounded code change under FR8 with tests, or a recorded exception);
    nothing is written for it until then.
- **Hand edits fabricate review history**: the easy fix for any refusal is to make the
  record say something that did not happen.
  - **Mitigation**: FR8 and FR12 as stated in 303's b-; every hand commit's diff is
    checked for format lines only, and no verdict line is added, copied or altered.
- **A hand change lands after the mechanical commit**: validate then rejects the record.
  - **Mitigation**: hand edits in the judgement commit, before `--write` (303's d- Step 2.4).

### Medium Priority Risks
- **v2.0 renames go wrong part way**: a stray or colliding file name.
  - **Mitigation**: the scratch rename script refuses before any rename, and is proven on
    failing fixtures first; the disposable-clone pattern from 303.3.
- **Scale**: 204 items across 95 task directories.
  - **Mitigation**: one class per commit sequence; the census re-run before each.

## Dependencies
- The shipped `migrate-v2.1-to-v2.2` and its records from 303.3
- 303.3's scratch scripts (census, gate, FR2 list) in its scratch leaf, or rebuilt from
  its d-
- The owner, for each class's means and every abandoned task

## Constraints
- Never merge, tag or release; the owner merges.
- Every `--write` runs under its own permission prompt; no allow rule for it is added.
- No content-hash drift absorbed: a sha256 mismatch is surfaced, never recomputed away.
- Nothing is written to a phase file that records a review, resolution, decision or
  status that did not happen (FR8).

## Open Decisions
- What is the means for each closure class (`round-end-unusable`, `evidence-free`,
  `disposition-unverified`, `undecidable-heading`, `post-round-change`): the route the
  refusal names, an owner disposition, a bounded CwF code change with tests, or a
  recorded exception?
- Do the v2.0 task directories go through the recommended rename script (303's c- D3) or
  another means?
- Is any task abandoned, so that its open phase is marked `Cancelled` (FR8)?
- Does any class need a CwF code change, so that 303's "no code change" (d-, from c- D4)
  is revisited?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: estimated 11.5 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: v2.0 renames, five
      closure classes, possibly a code change
- [ ] **Risk**: Are there high-risk components that need isolation? Not yet known: only
      if a class needs a code change
- [ ] **Independence**: Can parts be worked on separately? Partly: classes are ordered
      by the shared sequence

One signal triggered. No subtasks now; if a class needs a CwF code change, it becomes its
own subtask (303.4.1), decided in b-/d- with the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five criteria met:
- every task directory reads v2.2 (300 top-level, 27 subtasks; 2517 phase files), with no exception;
- the 204 closure items are settled by the owner's committed reason, the owner's 2026-10-30 ruling (`hand-changes.md`), not read as reviewed;
- the renamed directories are recorded in `hand-changes.md`;
- validate is OK with deprecation count 0, and the suite passes;
- the defects met are in `BACKLOG.md` (j-).

The planned subtask 303.4.1 was deleted on the owner's ruling.

## Lessons Learned
The "round-end-unusable has no route" risk was real. It was resolved by the owner's ruling
that a recorded human reason settles a closure item, not by a code-only route. See j-.
