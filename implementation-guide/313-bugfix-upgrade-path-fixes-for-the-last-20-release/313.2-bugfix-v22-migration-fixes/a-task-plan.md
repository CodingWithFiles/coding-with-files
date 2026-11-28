# v2.2 migration fixes - Plan
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Baseline Commit**: 687cfb1755ff15a217c4169069e91fbd32d548b6
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
v2.2 migration fixes: fix the four defects the two v2.0.308 upgrades hit in
`migrate-v2.1-to-v2.2`, before the owner tags the last 2.0 release.

**Why (intent):** every v2.1 adopter runs this migration once, on the release 313 fixes
(parent goal). In both known upgrades the owner spent extra runs on refusals that did not
say how to pass them, and one upgrade lost an integrity signal without being told.
**Explicit request:** group 3 of the parent's request, as accepted by the owner:
"`migrate-v2.1-to-v2.2`: the TTY refusal message; the stopped-run message; report mode
rewriting committed records; the reseal dropping per-lens body hashes."
**Useful?** Yes. The cost is one subtask on one script and the round-record conversion it
calls. The alternative is the last 2.0 release repeating both upgrades' extra owner runs
and the silent loss for every v2.1 adopter.
- "the TTY refusal message": three owner runs for one confirmation in one upgrade; a
  message fix is cheap.
- "the stopped-run message": following it as written drops committed owner reasons and
  waivers, which only the owner can re-enter.
- "report mode rewriting committed records": the owner's check dirties the tree it
  checks, and the next `--write` then refuses.
- "the reseal dropping per-lens body hashes": after it, an edit to a preserved report is
  caught only by git history. A Correct (security) concern; the owner decides the fix.
**Existing code touched:** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`; the round-record
conversion in `.cwf/lib/CWF/TaskState.pm`; possibly `cwf-manage validate` if the loss is
recorded for it to report; `t/migrate-v21-to-v22.t`; `.cwf/security/script-hashes.json`
for each changed recorded file.

Source: the four `BACKLOG.md` entries "The v2.2 migration's waiver confirmation needs
stdout to be a TTY…", "…stopped-run message says to delete a record that may hold
committed reasons", "…report mode rewrites committed records after the judgement commit"
and "…reseals round records and drops their per-lens body hashes".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An owner refused a waiver confirmation is told every condition that refused it and
  how to run so that it passes; an agent still cannot confirm one.
- [ ] Following the stopped-run message loses no committed reason or waiver, and the
  re-run it leads to is not refused for files the stopped run left.
- [ ] A report-mode run after the judgement commit leaves every committed record as HEAD
  holds it.
- [ ] After `--write`, an edit to a preserved review report is still detected, or the
  loss of that detection is reported by `validate` for each round it affects.
- [ ] Full suite and `cwf-manage validate` green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.1 h
**Complexity**: Medium
**Dependencies**: None external; the owner's decisions below.

## Major Milestones
1. **Messages**: the waiver refusal and the stopped-run message name a remedy that works.
2. **Report mode**: leaves committed records untouched.
3. **Reseal**: the round integrity data carried forward or its loss reported, as decided.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The reseal fix smooths the lost signal instead of surfacing it.
  - **Mitigation**: The owner decides in b-; security review on every phase; a test that
    edits a preserved report after migration and checks it is caught or reported.
- **Risk 2**: A waiver-confirmation change lets an agent confirm a waiver.
  - **Mitigation**: The stdin-is-a-TTY requirement stays (backlog entry); any change to
    where the confirmation is read from goes to the owner.

### Medium Priority Risks
- **Risk 3**: Report mode stops writing state that a later `--write` relies on.
  - **Mitigation**: Test report-then-write after a judgement commit end to end.
- **Risk 4**: Installs already migrated keep the dropped hashes.
  - **Mitigation**: Accepted unless the owner asks otherwise; name it in b-.

## Dependencies
- Parent 313: 313.1 and 313.3 done; this subtask is last.
- The owner's decisions below.

## Constraints
- Core Perl only; recorded permission ceilings and hash refresh for every changed recorded
  file, in the same commit.
- Surface integrity signals; never smooth them.
- The waiver confirmation stays an owner-only act.

## Open Decisions
- Reseal: carry the per-lens body hashes, finding counts and `security` lists forward, or
  record that they were dropped so `validate` reports it? (parent Open Decisions)
- Report mode: write nothing once a record is committed, or record its state change
  somewhere other than the committed record? (parent Open Decisions)
- Waiver confirmation: keep the TTY requirement and only fix the message, or read the
  confirmation from the controlling terminal so piped output does not defeat it? (parent
  Open Decisions)
- Stopped-run message: only reword it, or also have the planner name a reason HEAD holds
  that the working record lacks (backlog entry's suggestion)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Four fixes, one script and
  one shared record model; one concern.
- [x] **Risk**: Are there high-risk components that need isolation? The reseal; isolated
  by owner decision and review, not a further subtask.
- [ ] **Independence**: Can parts be worked on separately? Partly, but they share the
  record-state code.

One signal: no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 313.2
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
