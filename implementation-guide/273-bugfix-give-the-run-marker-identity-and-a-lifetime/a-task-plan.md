# Give the run marker identity and a lifetime - Plan
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Baseline Commit**: 153e418ebd8eb13d77639b47cb2f3528ca73469d
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Give the changeset-review run marker a run identity and a lifetime bound, so a
review report can be attributed to the run that requested it and a stale marker
can no longer retarget a later reviewer's output.

**Why (intent):** The marker (`<scratch-parent>/changeset-review-run`) records
`task=` and `phase=` and nothing else. It outlives its phase, so any later
`SubagentStop` from a matching agent type writes its report into whatever
task/phase the stale marker still names. Two independent failure paths follow:

- **Robustness** — an ad-hoc re-review, or a reviewer launched before that task's
  `security-review-changeset` has run, captures against a stale marker and
  overwrites a completed run's artefact.
- **Security** — a reviewer from run N that stops during a re-run of the *same*
  phase writes its older report under run N+1's filename, **past** the
  start-of-run sweep (`security-review-changeset:425-431`). That is exactly the
  stale-success read the sweep exists to prevent. Last-run-wins is documented as
  a limitation for concurrent MAPs; this is its sequential variant.

Both were observed live: Task 239's own exec phase ran two review rounds against
one marker. Two reviewers reached the defect independently from different
directions, which is what lifts it above a theoretical concern.

**Explicit request:** The backlog entry `Changeset-review run marker has no run
identity or lifetime bound`, whose Scope section names three deliverables:

1. "Add a per-run nonce to the marker, and have the report filename or a sidecar
   carry it, so a report can be attributed to the run that requested it. A
   staleness cutoff in `read_run_marker` is the cheaper half-measure — it bounds
   the window without making attribution possible."
2. "Resolve the **phase-enum divergence** while in here: the writer accepts all
   ten `%WF_STEP` values (`security-review-changeset:151-153`), the reader accepts
   only `(?:implementation|testing)-exec`. A marker written by a planning-phase
   invocation is silently unusable, and the divergence is visible only by reading
   both files."
3. "Resolve the **duplicated name and grammar**: `changeset-review-run` and the
   `task=`/`phase=` key format are spelled independently in the writer and in
   `read_run_marker`. […] A `run_marker_path()` + format pair belongs next to
   `review_report_path()`."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope tension surfaced to the owner (not resolved here):** the entry is written
against the *changeset* family, but the marker mechanism is shared. There is a
second family — `plan-review-run`, written by `plan-mechanical-check:203-210` —
that is read by the *same* `read_run_marker`, carries the *same* `task=`/`phase=`
grammar, and has the *same* absence of identity and lifetime. Deliverable 3
(centralise name and grammar) cannot be done for one family without touching the
shared reader, so the plan family is inside this task's blast radius whether or
not it is inside its goal. Whether the fix covers one family or both is Open
Decision 1; it is named, not chosen.

## Success Criteria
- [ ] A captured review report can be attributed to the run that requested it: a
      report produced under an earlier run is distinguishable from one produced
      under the current run, without reading either report's contents.
- [ ] A reviewer stopping after its run has ended cannot overwrite, or be counted
      as, a completed run's artefact — demonstrated by a test that reproduces the
      sequential same-phase re-run observed in Task 239.
- [ ] The set of phases a marker writer may record and the set a marker reader
      will accept cannot disagree — a divergence between them is either
      impossible by construction or fails a test.
- [ ] The marker's location and its on-disk grammar have exactly one definition
      in the tree; no second site can be widened while the others lag.
- [ ] Every existing capture behaviour that is not a defect is preserved: an
      unusable marker stays a fail-open no-op with a diagnostic, the monotonic
      overwrite gate still refuses on "cannot tell", and no marker field is
      trusted without validation.
- [ ] `prove -r t/` green and `cwf-manage validate` clean.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: None external. Touches `CWF::Common`,
`subagentstop-changeset-review-capture`, `security-review-changeset`, and
(pending Open Decision 1) `plan-mechanical-check`.

## Major Milestones
1. **Marker contract centralised**: one definition of the marker path, its
   grammar, and the phase set it admits, with both writer and reader reading that
   definition rather than restating it.
2. **Run identity carried end to end**: a run identity is minted at the run
   boundary, recorded in the marker, and carried onto the captured artefact so
   attribution is possible at reconcile time.
3. **Stale-run rejection demonstrated**: the Task 239 sequential scenario is
   reproduced as a test, red before the fix, and the reconciliation counts only
   the current run's reports.

## Risk Assessment
### High Priority Risks
- **Fail-open regression**: the capture hook is on a fail-open path by design — a
  die there traps the subagent it was letting through. Adding identity checks
  adds new refusal paths, each of which must leave a diagnostic and return undef
  rather than throw.
  - **Mitigation**: keep every new gate inside the existing
    `append_diagnostic` + `return undef` shape; assert the hook never dies for
    any malformed-marker input in the test matrix.
- **Widening the artefact name breaks the sweep**: the start-of-run sweep and the
  reconcile both form report filenames. If identity lands in the filename, a
  sweep that still forms the old name silently stops sweeping, which reinstates
  the stale-read this task exists to close.
  - **Mitigation**: sweep, capture and reconcile must all form the path through
    the single `review_report_path` definition; a test asserts a swept run leaves
    no readable prior-run artefact.
- **A test that destroys live review evidence**: `security-review-changeset`
  writes into the live scratch tree; a test invoking it destroyed five reviewer
  reports during Task 272, and that failure mode is itself an open backlog item.
  - **Mitigation**: no test invokes the live helper against the live scratch
    parent; exercise the marker contract through the library and fixtures.

### Medium Priority Risks
- **Session-cached components**: hooks and agent definitions load at session
  start, so the producing session cannot confirm the live capture path end to
  end.
  - **Mitigation**: record what needs a fresh-session check as an explicit gate
    on the merge, not as a phase pass.
- **Half-measure drift**: a staleness cutoff is cheaper than attribution and
  looks like it closes the entry. It bounds the window without making attribution
  possible, and the entry says so.
  - **Mitigation**: if the cutoff is chosen (Open Decision 2), record explicitly
    which half of the goal it leaves open rather than closing the entry on it.

## Dependencies
- No external or team dependencies; single-repo change.
- Interacts with, but does not depend on, the open backlog item
  `security-review-changeset destroys the current phase reviewer .out files when
  re-run` — the same re-run scenario, at the sweep rather than the marker.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf/` Perl file.
- The marker sits under world-writable `/tmp`: every field stays untrusted input,
  reads stay `O_NOFOLLOW`, writes stay atomic same-dir-temp + rename at 0600.
- Recorded permissions are a ceiling; any edited hashed script is chmodded back
  to its recorded mode and `script-hashes.json` updated through the sanctioned
  path.
- The capture hook must remain fail-open: no new code path may die.

## Open Decisions
- Does the fix cover the `changeset` family only, or both families
  (`changeset` + `plan`)? Deliverable 3 forces the shared reader either way.
- Is the deliverable per-run attribution (a nonce), a staleness cutoff, or both?
  The entry names the cutoff as a half-measure, not an alternative.
- Where does the run identity travel — in the report filename, in a sidecar, or
  in a header line inside the report — and which of those the reconcile reads?
- How is the phase-enum divergence resolved: does the reader widen to the writer's
  ten `%WF_STEP` values, does the writer narrow to the reader's per-family enum,
  or does one shared per-family enum replace both?
- What is a "run" for identity purposes — one `security-review-changeset`
  invocation, or one phase of one task? This decides whether a legitimate re-run
  of the same phase is a new run (and its predecessor's reports discardable) or
  the same one.
- Does an existing report bearing a *different* run identity get swept, refused,
  or left in place for evidence?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 1-2 days.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — three
      deliverables, but one subject (the marker contract) and one shared reader.
      Centralising the grammar and resolving the enum divergence are prerequisites
      of the identity change, not parallel concerns.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the
      fail-open hook is the sensitive surface, and isolating it into a subtask
      would separate it from the contract it must honour.
- [ ] **Independence**: Can parts be worked on separately? No — all three
      deliverables converge on one `CWF::Common` definition; splitting them would
      have two subtasks editing the same lines.

**0 of 5 signals — no decomposition.**

**Reviewability, per the open backlog item `Decomposition check has no
reviewability signal`** (a sixth, not-yet-adopted signal asking whether the work
will exceed the changeset review cap): the changeset is expected to be well under
the 1000-line cap — one library addition, two call-site migrations, and tests.
Recorded here because the signal set does not yet ask, not because it passed.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Five of the six success criteria are met and demonstrated by tests: attribution
without reading report contents (run id + launch ledger + report dating), the
straggler refusal reproducing the Task 239 sequential re-run, writer/reader phase
sets that cannot disagree (`%RUN_MARKER`, pairwise disjoint by invariant), a single
definition of the marker's location and grammar, and every preserved fail-open
behaviour. `prove -r t/` green (108 files / 2061 tests) and `cwf-manage validate`
clean.

The sixth is met in the tree and unproven in the field: attribution rests on
`agent_id` being the same value in a reviewer's `SubagentStart` and `SubagentStop`
payloads, which is undocumented and was never checked against a live hook. The
hook is now registered (`0f41aad5`); the check falls out of the next review round
run in a fresh session.

## Lessons Learned
The goal was stated as identity *and* lifetime, and keeping both in one task was
right — the TTL alone bounds the window without making attribution possible, and
the identity alone has nothing to expire. Splitting them would have shipped a half
measure twice.

No time estimate was recorded here, so the retrospective has no duration variance
to analyse. The one estimate the task did make (a size projection at `d`) held to
within 5% and is the more useful number.
