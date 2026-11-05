# Hours-based estimation and active-hours measure - Plan
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Baseline Commit**: d6d84e5a0d6afbf830382dd56f61786c5f6f0b7f
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

**Provenance.** This task restarts a deleted `chore` of the same number. The owner re-typed
it as a `feature` after requirements, when the work grew to include a new helper whose
design choices need a design phase. The chore's `a-`/`b-` files and its requirements-review
record are carried across; the owner decisions it recorded (D1–D8) are restated in
`b-requirements-plan.md`.

## Goal
Deliver Task 219 recommendation R6, as the owner widened it: replace the `a-task-plan`
day-effort estimate with an **hours** estimate per phase, and have the retrospective compare
it against **measured** active hours, computed from the session transcripts.

**Why (intent):** CwF work is LLM-paced, so a calendar-day estimate is noise; 4 projects in
the Task 219 corpus (source S7) filled it with fiction. An hours estimate checked against a
measured actual makes estimation error visible, and the existing complexity tier and risk
register carry the rest of the planning signal.
**Explicit request:** "go with R6", where R6 (`219-…/f-implementation-exec.md` §3) reads:
"**Estimation = complexity tier + risk register**; deprecate the day-effort field in
`a-task-plan`." Plus: "add to the task plan that there's a minor [sub-step] that the task
should check the task 219 list and update R5 and R4 during the new task", framed by the
owner as a sub-step of this task's **retrospective** (not a CwF subtask). Owner widening at
requirements: "estimated hours vs actual hours (which probably won't include time that the
user isn't around, i.e. when the agent is waiting for some time on the human)"; actual hours
computed by a helper, per phase; "check `~/bin/claude-session-hours`" as the prior art.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A newly created task's plan asks for an hours estimate per phase, not days, and keeps
      the existing complexity tier and risk register.
- [ ] A newly created task's retrospective compares estimated and actual hours per phase.
- [ ] A task's actual active hours per phase can be obtained on demand. Time spent waiting
      on an absent human is excluded, and a change in the transcript format is reported,
      never computed around.
- [ ] Existing task files are unchanged, and every tool that reads plan files still works on
      both old-shape and new-shape plans (`prove -r t/` green, `cwf-manage validate` clean).
- [ ] In the retrospective, the Task 219 R-list in `BACKLOG.md` shows the current delivery
      state of R4, R5 and R6.

## Original Estimate
**Effort**: n/a (the field this task replaces)
**Complexity**: Medium
**Dependencies**: Task 228 (`## Open Decisions` placement precedent in the same template);
`~/bin/claude-session-hours` (prior art, outside the repo)

## Major Milestones
1. **Scope fixed**: requirements settle the template and measure requirements (carried).
2. **Measure designed**: human-wait rule, phase-boundary source, task window and
   transcript joining settled and reviewed.
3. **Templates, guidance and measure built**, with hashes handled per convention.
4. **Verified**: new tasks get the new shape; old plans still parse; the measure passes its
   fixture tests and reports this task's own hours.
5. **Retrospective, including the R-list sub-step** (below).

### Retrospective sub-step: Task 219 R-list refresh
A sub-step of `j-retrospective`, not a CwF subtask. In the BACKLOG entry "Task 219
cross-project friction remediation (14 seeded follow-ups)":
- **R4**: mark delivered — Task 228 (`b77a8c1b`, "R4 unresolved-decisions gate for
  a-task-plan") shipped it, but the entry still lists R4 as open.
- **R5**: check the current tree for each of its parts (upgrade runbook, `.cwf/version`
  read-tree restage, sandbox-off and perm-drift/`fix-security` docs) and record which are
  delivered and by which task, or that it remains open.
- **R6**: mark delivered by this task.
- Update the entry's `### Priority` delivered-by line to match. Commit with the retrospective.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The transcript format belongs to the harness and can change.
  - **Mitigation**: The measure checks the shape of every key it uses and stops early with a
    named error (owner decision D7).
- **Risk 2**: Time is mis-attributed: parallel subagents counted multiple times, other
  tasks' or projects' time counted, or phase boundaries moved by amend/rebase.
  - **Mitigation**: Requirements FR3/FR4 and NFR4 fix the rules; design picks the sources;
    fixtures test each case.

### Medium Priority Risks
- **Risk 3**: The glossary records a standing rejection of transcript parsing.
  - **Mitigation**: Requirement FR6 reconciles it (scoped to attribution/security gates).
- **Risk 4**: A template shape change may break a reader that parses plan files by heading.
  - **Mitigation**: No reader of the estimate fields exists today (verified at
    requirements); keep headings stable.
- **Risk 5**: R13 (extend `plan-mechanical-check`) also touches `a-task-plan`.
  - **Mitigation**: Keep to Task 228's H2-placement precedent so the changes don't collide.

## Dependencies
- Task 228's `## Open Decisions` H2 in `.cwf/templates/pool/a-task-plan.md.template`.
- Task 219 `f-implementation-exec.md` §3 R6 (source S7) as the problem statement.
- `~/bin/claude-session-hours` as the algorithm to adapt (vendored, not a runtime dependency).

## Constraints
- Historical task files (`implementation-guide/*/a-task-plan.md`) are not rewritten.
- Hashed files follow `hash-updates.md`; recorded permissions are a ceiling.
- Templates stay at `Template Version: 2.1`.
- Task-219 R-list edits happen in the retrospective, not earlier.

## Open Decisions
Resolved at requirements (carried): unit (hours), per-phase breakdown, tier and register
as-is, no version bump, rollout lines out of scope, key-shape detection, one task.
Open for design:
- Which rule detects waiting on a human: end of turn, a gap threshold, or both?
- Which source gives phase boundaries that survive amend/rebase?
- What bounds a task's time window, and how are pre-branch work, subagent transcripts and
  worktree sessions joined to the task?
- Where does the measure live, and how is it invoked from the retrospective?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two: template shape and guidance, and the measure.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the measure is read-only.
- [x] **Independence**: Can parts be worked on separately? Yes — the templates ship without the measure.

1 of 5 signals triggered. The owner kept one task (requirements D8).

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria are met. The per-phase hours estimate and the retrospective
comparison are in the templates. `cwf-active-hours` measures actual hours and refuses
on a format change. Existing files are unchanged and the suite is green. The R-list
was refreshed at j-.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
