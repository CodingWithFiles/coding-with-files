# Review coverage audit, terms and sweep - Plan
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Baseline Commit**: 6331bc28158311f51c6f0d0847ce846578a35474
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Review coverage audit, terms and sweep

**Why (intent):** the owner's request behind Task 302, last part. 302.1–302.4 record what each
round reviewed, narrow the next window to it, and refuse closure over unreviewed fixes. What is
still missing is the after-the-fact view and the clean-up. A reader of a task's history cannot
yet see, per phase, what was reviewed, what was waived and which records could not be verified.
Owner choices taken in a non-prompting permission mode can be checked only by that audit
(parent `b-` NFR4). The keepalive refs that hold reviewed content (41 today, under
`refs/cwf/302.1`–`302.4`) are never removed. The glossary still calls the review-window
vocabulary "designed, not yet built".

**Explicit request:**
- The parent's row (parent `d-` § Subtasks): "302.5 — Review coverage audit, terms and sweep",
  owning parent `b-` FR11–FR13 and `c-` D-H. Test cases: parent `e-` § 302.5, TC-5.1–5.4.
- Parent `d-` § Files to Modify, every 302.5 entry:
  - `cwf-checkpoint-commit`: the `j-` checkpoint deletes this task's and its subtasks' refs
    after its commit. A failure is a warning naming the refs left, never an exit.
  - `status-aggregator-v2.1`: per-phase round roll-up (run key, kind `reviewed`/`partial`, lines
    in its window), an `unverified` bucket with reasons, `swept`. For `d-`/`g-`, every round's
    resolution flags and every owner record (`Waived`, `Re-review`).
  - `retrospective-extras.md`: the audit runs before the sweep.
  - `.cwf/docs/glossary.md` (FR12): present-tense terms (review window, mark, review end,
    disposition coverage); a narrowed deferral note that keeps the `manual` kind and the
    attestation route marked as not built; revised "only the waiver advances the anchor"
    sentences; every inbound link to the current notice heading repointed or removed; `cwfref`
    with an Index entry. The round-record and run-key entries state the NFR4 limit: the digest
    is unkeyed, so a verifying round is not evidence that the reviewers ran.
  - `BACKLOG.md` (FR13): retire the three subsumed entries under 302, after restating the first
    entry's extra constraints (already in parent `b-` FR1/NFR4).
  - Tests: `t/status-aggregator-walker.t` + golden, `t/checkpoint-commit-staging.t`.
- Parent `d-` Step 5 exit: `cwf-manage validate` clean; no broken glossary anchors; **this
  subtask's own `d-` and `g-` close through FR14/FR15** (flags recorded, `control` followed).
- Carried from earlier subtasks: the stale glossary "mark" and "anchor" statements (302.3 `j-`);
  the per-run disk cost of untracked files held by keepalive refs is the sweep's (302.1 `j-`).

**Not in this subtask** (restated, because a dropped exclusion reads as permission):
- **The `manual` kind and the attestation route are not built** (276 D8, deferred). FR12 must
  not describe them as built.
- No subtask-end adoption by the parent (276 D5): deferred.
- **No route writes a waiver automatically** (FR7a); the owner's answers (`--waive`,
  `--re-review`) stay unseeded (NFR4).
- **The sweep never runs before the retrospective's audit**, and never touches refs outside the
  task's own and its subtasks' prefixes (`refs/cwf/3020/*` is not 302's).
- The parent's `j-` sweep of `refs/cwf/302*` and the parent's `f-`/`g-` integration are the
  parent's, not this subtask's.

## Success Criteria
- [ ] For any task, the per-phase status view and the retrospective report show, per phase,
      each review round (what it covered and whether it was reviewed or partial), each waiver,
      and each record that could not be verified, with its reason. A constructed task with one
      reviewed, one partial, one waived, one tampered and one swept round reports all five
      (FR11; TC-5.1).
- [ ] For `d-` and `g-`, the same views list every finding's recorded resolution and every
      owner choice, so a choice taken without a prompt can be checked afterwards (D-H; TC-5.1).
- [ ] After a task's retrospective, no keepalive ref of that task or its subtasks remains, and
      no other task's ref is touched. Its records still parse, and the audit reports their
      content as swept, not as an error. A failed deletion warns and names what is left;
      it does not fail the retrospective (FR1, D-H; TC-5.2).
- [ ] The glossary describes the review-window vocabulary as built, claims no unbuilt route,
      has no broken anchor, and states the round record's authentication limit (FR12; TC-5.3).
- [ ] The three backlog entries this feature subsumes are retired under 302, or kept with what
      remains stated (FR13; TC-5.4).
- [ ] Live: this subtask's own `d-` and `g-` close through the plan gate and finding resolution
      (parent `d-` Step 5 exit; first live use of FR14).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.1 h (Skipped) · c Design: n/a · d Implementation plan:
  0.75 h
- e Testing plan: 0.25 h · f Implementation: 2.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 4.85 h
**Complexity**: Medium (one reporting extension, one destructive sweep, doc and backlog edits)
**Dependencies**: 302.4, merged into the parent. The parent's `f-`/`g-`/`j-` follow this.

## Major Milestones
1. **Audit**: the status walk reports rounds, waivers, unverified records, flags and owner
   records per phase; the retrospective report carries it.
2. **Sweep**: the `j-` checkpoint deletes the task's refs after its commit, warning on failure.
3. **Terms**: glossary FR12, anchors intact.
4. **Backlog**: FR13 retirements.
5. **Live**: own `d-` closes through FR14/FR15; own `g-` through FR15.

## Risk Assessment
### High Priority Risks
- **Risk 1 — The sweep deletes the wrong refs.** A prefix match on `302` also matches `3020`; a
  bare `*` never crosses `/`, so a wrong pattern either over-deletes or silently leaves refs.
  - **Mitigation**: ref names built only by the validated `cwf_ref` builder; TC-5.2 covers
    `3020` untouched and the `/*` negative.
- **Risk 2 — The sweep runs before the audit, or before the commit.** The retrospective would
  then report content as swept that it should have reported as reviewed.
  - **Mitigation**: the sweep runs after the `j-` commit only; the audit step is ordered before
    it in `retrospective-extras.md`; TC-5.2 asserts the order.

### Medium Priority Risks
- **Risk 3 — The audit adds noise or a new failure to every status call.** A round file that
  cannot be read must not make the status walk fail.
  - **Mitigation**: unreadable records go to the `unverified` bucket with their reason
    (fail wide, NFR5); golden-file test.
- **Risk 4 — "swept" is indistinguishable from tampering.** Both leave a record whose tree does
  not resolve.
  - **Mitigation**: Open Decision 2.
- **Risk 5 — Glossary anchor breakage.** Renaming the notice heading breaks inbound links.
  - **Mitigation**: TC-5.3 resolves every inbound link; `cwf-manage validate`.

## Dependencies
- 302.1: `cwf_ref`, keepalive refs. 302.2: `round` file reader, `phase_round_records`,
  `round_record_of_wf`. 302.4: `resolutions` file, owner records, `closure_refusal`.
- Parent `b-` FR1, FR11–FR13, NFR4, NFR5; parent `c-` D-H; parent `e-` § 302.5.

## Constraints
- Perl core only; `git … -z`; ref names passed to git in list form.
- Fail wide: any unusable record is reported, never fatal to the status walk (NFR5).
- Hash-recorded files refresh in the commit that changes them.
- `b-` is Skipped (parent `d-` § Subtasks): the requirements are the parent's. A defect in the
  parent `c-` goes back to the parent `c-`.

## Open Decisions
For `d-` to resolve (no `c-` in a chore; a design change goes to the parent `c-`):
1. Does each subtask's `j-` sweep its own refs, or only a top-level task's `j-`? Parent `d-`
   says "this task's and its subtasks'", which implies every `j-`.
2. How does the audit tell `swept` from a tree that is absent for another reason
   (`tree-absent`): the ref's absence after a `j-` checkpoint, or something recorded?
3. Is the round roll-up shown on every status walk, or only in the retrospective report and
   on request?
4. Which "only the waiver advances the anchor" sentences exist outside the glossary, and does
   the narrowed deferral note stay a heading or become a line in each entry?
5. FR13: is each of the three entries fully delivered (retire), or does residue remain (keep,
   reworded)?

## Decomposition Check
- [ ] **Time**: no — under a day.
- [ ] **People**: no.
- [ ] **Complexity**: no — audit, sweep and docs are each small.
- [ ] **Risk**: the sweep is destructive, but isolated to one helper and one test.
- [ ] **Independence**: partly, but each part is too small to carry a subtask's overhead.

No signal: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Milestones 1–5 delivered; 302.6 split out at `d-`. 3.8 active hours against 4.85 estimated.

## Lessons Learned
Estimate review rounds, not just the work: `d-` took 2.8 h of 3.8.
