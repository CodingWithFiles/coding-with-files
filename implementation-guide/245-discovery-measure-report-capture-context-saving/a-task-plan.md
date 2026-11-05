# Measure report-capture context saving - Plan
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Baseline Commit**: 9ae7a3e01d235f146246095a7c34f39c82a97e8a
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Settle whether Task 243's reviewer report-capture path actually saves parent context, and
give the plan reviewer family its first live evidence.

**Why (intent):** The capture path exists to keep reviewer reports out of the parent's
context. Task 243's own measurement came back **net ≈ zero, and confounded** — all five
reviewers returned `findings`, so the parent read every report anyway and the rule that
produces the saving (`no findings` → do not read it at all) never fired. The headline
benefit is therefore unproven at n=1 worst case against Task 239's E3 baseline of 40–60k
characters per MAP. If it turns out reviewers essentially always return `findings`, the
feature's benefit is structurally near zero — and that is the more valuable finding,
because it moves the remaining work from the capture path to the **read rule**.

**Explicit request:** The user selected two backlog entries and asked for them "together as
one discovery task":
- "Measure the report-capture context saving on a run with clean reviewers" (`BACKLOG.md`,
  discovery, Medium)
- "Verify the plan-family report capture live in a fresh session" (`BACKLOG.md`, chore,
  Medium)

Both named deliverables are in scope; neither may be dropped. They combine because the
second is a step inside the first's data collection — both need live plan-review MAPs.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Per-reviewer, per-phase observations exist for a body of review MAPs large enough to
      answer the question (target ~5 MAPs), each recording the classifier token returned and
      whether the parent went on to read the report.
- [ ] For each observation, the size of what the parent's context actually gained is
      recorded (acknowledgement line vs full report), so the aggregate is comparable against
      the 40–60k characters/MAP baseline.
- [ ] At least one observation covers a reviewer returning `no findings` — the case the
      saving depends on — or the task records, with evidence, that the case did not occur
      across the observed runs and what that implies.
- [ ] A stated conclusion on whether the saving is real, with the aggregate figure and the
      residual uncertainty named; where the remaining work lies (capture path vs read rule)
      follows from it.
- [ ] The plan reviewer family is shown to capture reports live: per launched reviewer a
      report artefact exists, the reviewers' returns to the parent are short
      acknowledgements rather than reports, and the capture log carries plan-family lines —
      or a defect is identified with its failure mode.

## Original Estimate
**Effort**: 1-2 days (mostly elapsed time waiting for MAPs to run, not effort)
**Complexity**: Medium
**Dependencies**: Live review MAPs in a session where the `.claude/settings.json` plan
matcher is active; Task 239 E3 baseline (40–60k chars/MAP); Task 243's capture path and
tightened read rule.

## Major Milestones
1. **Observation scheme fixed**: decide what is recorded per reviewer per phase, and from
   which sources (capture artefacts, capture log, parent transcript), so runs are comparable.
2. **Plan-family live check**: first plan-review MAP observed end to end; capture confirmed
   or defect characterised.
3. **Data collected**: observations gathered across the target set of MAPs, including any
   `no findings` returns.
4. **Conclusion recorded**: aggregate compared to baseline; verdict on capture path vs read
   rule, with follow-ups raised to the backlog.

## Risk Assessment
### High Priority Risks
- **`no findings` cannot be arranged**: the decisive case is not summonable on demand; a
  run of all-`findings` MAPs leaves the saving unmeasured again.
  - **Mitigation**: treat "reviewers essentially always return `findings`" as a *reportable
    result*, not a failed measurement. Record the observed rate; state the implication for
    the read rule explicitly rather than deferring for another attempt.
- **Sample too small to conclude**: ~5 MAPs is a handful of observations; a single
  atypical phase can dominate the aggregate.
  - **Mitigation**: report per-observation data alongside the aggregate, and state the
    conclusion's strength honestly rather than rounding it up (the Task 243 failure mode
    this entry exists to correct).

### Medium Priority Risks
- **Read-rule confound**: Task 243 also tightened when a report may be read in detail
  ("dig into detail only on a contradiction"). It is newer than the original measurement and
  may move the number on its own; a measurement that conflates the two explains nothing.
  - **Mitigation**: record *why* the parent read each report (classifier token vs
    contradiction), so capture-path effect and read-rule effect are separable.
- **Silent plan-family failure**: `plan-mechanical-check` writes the `plan-review-run`
  marker and exits 1 on failure; a missing marker makes every plan reviewer log `no run
  marker` — indistinguishable from the feature being absent.
  - **Mitigation**: check the marker's presence explicitly before concluding anything from
    absent artefacts.
- **Observer effect**: measuring from inside the parent's own context risks the measurement
  itself consuming what it is meant to protect.
  - **Mitigation**: prefer on-disk sources (capture artefacts, capture log) over re-reading
    reports into context.

## Dependencies
- Task 243's capture path in both reviewer families, and its `.cwf/changeset-review-capture.log`.
- Task 239's E3 baseline (40–60k characters per MAP) as the comparison figure.
- Session-start caching of `.claude/settings.json`: the plan matcher is only active in a
  session started after Task 243 landed.

## Constraints
- **No building.** The backlog entry is explicit: "Nothing needs building" — the data is a
  side effect of MAPs that run anyway. Any tooling proposed must be justified against that.
- Observations are opportunistic: MAPs run when workflow phases run; the classifier tokens
  they return are not under the task's control.
- The measurement must not itself pull reports into parent context.

## Open Decisions
- Which MAPs count towards the ~5 — this task's own plan phases only, or observations
  carried across subsequent tasks (and if so, how is the record kept between them)?
- What is the unit of "context gained" — bytes of the reviewer's return, tokens, or the
  delta against the report's own size — and from which source is it read?
- Where do the observations live: a file in this task directory, the existing capture log,
  or somewhere that survives past this task?
- Does the plan-family verification need its own separate fresh session, or does this
  session already carry the active registration (checkable from the first plan-review MAP)?
- What counts as sufficient to close the question, given `no findings` may never appear —
  what evidence threshold turns "unproven" into a stated verdict?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — observation is cheap; elapsed time is waiting.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one concern (does the
      capture path save context), with the plan-family check as a step inside its first run.
- [ ] **Risk**: Are there high-risk components that need isolation? No — read-only
      observation, nothing to roll back.
- [ ] **Independence**: Can parts be worked on separately? Nominally yes (the two backlog
      entries), but they share the same live-MAP run; splitting them duplicates the setup.

No signals triggered — proceed without subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
