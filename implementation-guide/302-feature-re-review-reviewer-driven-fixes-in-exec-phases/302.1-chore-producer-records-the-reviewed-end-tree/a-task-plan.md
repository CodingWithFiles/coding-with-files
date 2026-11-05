# Producer records the reviewed end tree - Plan
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Baseline Commit**: 1bbd038abeac1be84423c006199e48e8ca6bb403
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Producer records the reviewed end tree

**Why (intent):** Task 302's gate (302.4) refuses closure over content no reviewer read. To
measure "since the round", every review round must leave a recorded, durable identity of
exactly what the reviewers were shown. Today `security-review-changeset` measures a window but
records no end. This subtask makes the sole producer record it; 302.2–302.5 consume it.

**Explicit request:** the parent's row for this subtask (parent `d-` § Subtasks): "302.1 —
Producer records the reviewed end tree", owning parent `b-` FR1–FR4 and parent `c-` D-A, D-G.
The owner's request for the parent is restated in the parent `a-` § Goal.

Scope is fixed by the parent; this subtask does not re-design. A defect found in the parent `c-`
goes back to the parent `c-`, not into a local divergence (parent `d-` § Goal).

**Not in this subtask** (restated, because a dropped exclusion reads as permission): the round
record and waiver `end` (302.2), the window start at the last disposition (302.3), the closure
gate and probe (302.4), the sweep and audit (302.5). No narrowing of any window lands here.

## Success Criteria
- [ ] After a review round, the content the reviewers were shown can be recovered path by path
      from its recorded identity, including after the repository's unreachable objects are
      pruned (FR1).
- [ ] Content the changeset rules withheld is not recorded as reviewed (FR2).
- [ ] A change appears in the reviewed content whatever its commit state or kind (committed,
      staged, unstaged, untracked; add, modify, delete, rename, mode change) (FR3).
- [ ] Measuring never alters the user's index or worktree, including when interrupted (FR4).
- [ ] Reviewer-facing diff text cannot be altered by repository diff or filter configuration;
      a configured content filter in use refuses the measurement rather than diverging from what
      a commit would record (D-A, D-G).
- [ ] No existing route breaks: the over-cap halt and its recorded window still work end to end;
      `prove -rQ t/` is green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: n/a (Skipped, parent `b-`) · c Design: n/a · d Implementation plan: 0.5 h
- e Testing plan: 0.25 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 5.5 h
**Complexity**: Medium
**Dependencies**: none upstream (first subtask); 302.2 depends on this.

## Major Milestones
1. **End recorded**: every run emits a durable end identity, reported in-band with the window.
2. **Diff is the tree diff**: the reviewers' changeset is the start-to-end difference, with diff
   and filter drivers unable to alter it.
3. **Live**: this subtask's own `f-` review round emits the record and keeps the content alive
   (parent `d-` Step 1 exit).

## Risk Assessment
### High Priority Risks
- **Risk 1 — The halt route breaks between 302.1 and 302.2.** Appending `end` to `# breach`
  (D-A) is read today by `cwf-record-code-review-disposition`'s `breach_window_of`, whose
  pattern is anchored at `files <n>\z` (line 314), and `--window`'s grammar is whole-string. An
  over-cap halt in 302.1's or 302.2's own exec phases would then lose its cross-check. The parent
  `d-` puts the "prefix cross-check over `# breach`" in 302.2.
  - **Mitigation**: 302.1's `d-` keeps every existing `# breach` reader working in the same
    commit that adds `end` (the reader tolerates the trailing field; the `--window` value the
    agent copies still validates). The transcription of `end` into a waiver stays in 302.2.
    Raised for owner confirmation at plan review (Open Decisions).
- **Risk 2 — Index/worktree corruption.** Building a tree touches git's index machinery.
  - **Mitigation**: only the private index Task 295 already provides; signal tests (TC-1.5).

### Medium Priority Risks
- **Risk 3 — Changed diff shape regresses reviewers.** Moving to tree-to-tree diff could change
  which paths appear (renames, untracked files).
  - **Mitigation**: TC-1.3/TC-1.4 cover every change kind; existing changeset tests stay green.
- **Risk 4 — Keepalive refs accumulate before 302.5's sweep exists.** 302.1–302.4's refs
  outlive their subtasks until the parent's `j-`.
  - **Mitigation**: accepted; parent `d-` Step 5 sweeps `refs/cwf/302/` and `refs/cwf/302.*/*`.

## Dependencies
- Task 295's private index in `security-review-changeset` (present).
- Parent `c-` D-A, D-G and Interface Design (record shapes).

## Constraints
- Perl core only; `git … -z` throughout; scratch via `CWF::Common::scratch_dir`.
- No `git write-tree` outside `security-review-changeset` (276 D1).
- Hash-recorded files refresh in the commit that changes them.

## Open Decisions
- Does the owner accept that 302.1 also makes the existing `# breach` readers tolerate the new
  `end` field (Risk 1), rather than leaving the halt route's cross-check broken until 302.2?
  Every other mechanism is settled by the parent `c-` (D-A, D-G, Interface Design).

## Decomposition Check
- [ ] **Time**: no — about a day.
- [ ] **People**: no.
- [ ] **Complexity**: no — one producer plus its marker and ref builder.
- [ ] **Risk**: no — the risky part (index) is already isolated by Task 295.
- [ ] **Independence**: no — the parts share one build.

No signals: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan (mark Skipped, per parent `d-` § Subtasks)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six criteria met (see `g-`). 2.4 active hours against 5.5 estimated.

## Lessons Learned
See `j-retrospective.md`.
