# Fix regressions from recent CwF updates - Plan
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Baseline Commit**: ed6d60732bad1ba079db5ddf20e0e1871f8e7c27
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Fix regressions from recent CwF updates

**Why (intent):** Tasks 322, 324 and 326 left four places where CwF's code, output or
docs disagree with the closure process they introduced. Each one either stops an agent
mid-workflow or tells it, or an adopter, something false. A release that carries the seal
chain rework should not ship them.

**Explicit request:** "create a **feature** task to implement all 4 fixes and we'll roll in
the `High: "cwf-project.json is read from the working tree, not the committed copy the
security bound assumes"` retirement after a-". The four fixes are the backlog items:
1. "Agent close refuses on the fixes it is meant to carry" (Medium, Task 326 f-).
2. "Exec size check reads the retired Baseline start" (Low, Task 326 j-).
3. "Dead cutover keys and cache after Task 324" (Low chore, Task 325 d-).
4. "workflow-manager control prints ask-user after g- is Finished with nothing open"
   (Low, Task 322 j-).

**Useful?** Yes, at the cost of about one short task. The alternative is a release whose
docs promise an agent close that the gate refuses, whose testing phase cannot measure its
size against plan, and whose `cwf-manage validate` tells adopters to set keys that switch
nothing.
- "Agent close refuses on the fixes it is meant to carry": without it, every phase that
  reaches the round limit stalls on a refusal the docs say will not happen (Task 326 f-
  hit it).
- "Exec size check reads the retired Baseline start": without it, g-'s "Size against plan"
  reports "measurement failed" on every task since 326.
- "Dead cutover keys and cache after Task 324": without it, adopters are told to configure
  two keys that change nothing, and dead code stays in `TaskState.pm`.
- "workflow-manager control prints ask-user after g- is Finished with nothing open":
  without it, the agent is told to ask the owner a question that has no content.
- The retirement: a backlog edit only; it records the owner's decision (below) and costs
  nothing to carry.

**Existing code touched:**
- Agent close: `.cwf/docs/skills/checkpoint-commit.md` (§ "At the round limit"),
  `.cwf/docs/glossary.md` ("agent close", "round limit"), the step 8a/8c "At the round
  limit" text in the plan and exec phase skills under `.claude/skills/`, and the
  `agent close:` line `workflow-manager.d/control` prints.
- Exec size: `.cwf/scripts/command-helpers/cwf-exec-size`; for its second gap,
  `cwf-checkpoint-commit` or the closure route it takes.
- Cutover remnants: `.cwf/lib/CWF/TaskState.pm` (`%CUTOVER_DEFAULT`, `_configured_cutover`,
  `cutover_unconfigured`, `%_cutover_cache`), the `cwf-manage validate` CONFIG note, and the
  cutover text in `.cwf/docs/skills/security-review.md`.
- Control: `.cwf/scripts/command-helpers/workflow-manager.d/control`.
- `.cwf/security/script-hashes.json` for every hash-tracked file edited; `BACKLOG.md`,
  `CHANGELOG.md`; tests under `t/`.

**Decided before this task (restated, owner, 2026-12-19):**
- Agent close: the gate stays as it is. A closing commit never carries unreviewed work;
  at the round limit the applied fixes go into the next reviewed phase's work, and its
  rounds review them. At g-, which no reviewed phase follows, the route for fixes is the
  owner's waiver. The docs change to say so; the closure gate gets no agent-close
  exception. (Recommended in conversation and accepted with "ok"; the owner may reopen
  it at b-.)
- "cwf-project.json is read from the working tree, not the committed copy the security
  bound assumes" is retired to CHANGELOG under this task as an **accepted risk pending
  evidence to the contrary**, not fixed. The retire runs after this phase's commit.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] At the round limit, every instruction an agent reads (glossary, checkpoint-commit
  doc, phase skills, `control`'s own line) describes the route the closure gate actually
  allows; following them closes a phase without a refusal.
- [ ] g-'s size-against-plan check reports a measured figure on a task started after
  Task 326, not "measurement failed".
- [ ] A testing phase whose changes are all already in sealed work commits still gets a
  closing record that `cwf-active-hours` measures.
- [ ] `cwf-manage validate` and the shipped docs name no config key that changes no
  behaviour, and no unreachable cutover code remains.
- [ ] After a testing phase is Finished with every round terminal and every flag
  resolved, `control` either continues or names the owner condition it asks about; it
  never asks with no condition.
- [ ] The five backlog items (the four fixes and the accepted risk) are retired to
  CHANGELOG under Task 327, and `prove -rQ t/` and `cwf-manage validate` pass.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.4 h · c Design: 0.4 h · d Implementation plan: 0.4 h
- e Testing plan: 0.2 h · f Implementation: 1.0 h · g Testing: 0.4 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 3.3 h
**Complexity**: Low
**Dependencies**: The seal chain as shipped in Task 326 (`CWF::Seal::start_of`, closure).

## Major Milestones
1. **Agent close route agreed in every text**: docs, skills and `control` say the same
   thing as the gate.
2. **Measurement restored**: exec size and g-'s closing record measure again.
3. **Dead config and the empty ask removed**: validate, TaskState and `control` cleaned.
4. **Backlog closed**: five items retired, suite and validate green.

## Risk Assessment
### High Priority Risks
- **The skill files are outside the sandbox's write set** (`.claude/skills` is
  write-denied to Bash). An edit there may need the Edit tool or an owner step.
  - **Mitigation**: edit with the Edit tool; if refused, give the owner one `!` line.

### Medium Priority Risks
- **The `control` ask-user case may not reproduce**: it was seen once, in Task 322,
  before the seal chain rework, and the branch that emits it may have changed since.
  - **Mitigation**: reproduce it first in a test fixture; if it no longer occurs, record
    the evidence and retire the item as fixed by later work.
- **The empty g- closing commit touches closure**, the gate Task 326 just reworked; a
  change there could re-open a hole.
  - **Mitigation**: prefer the route that leaves the gate unchanged (see Open Decisions);
    the testing phase's security reviewer covers whatever changes.
- **Removing the cutover keys breaks an adopter config that still sets them.**
  - **Mitigation**: confirm nothing reads them; an unknown key should be ignored, not
    rejected; check validate's handling of unknown keys.

## Dependencies
- None external; all code is in this repository.

## Constraints
- NFR-style cap from the owner's guidance: no "massive blow out in code"; prefer docs and
  deletions to new mechanism.
- The closure gate gets no agent-close exception (owner decision above).
- Hash-tracked files edited refresh their sha256 in the same commit.

## Open Decisions
- For a testing phase whose work is all in sealed commits: is its closing record an
  empty closing commit, or closure by the last seal (and how does `cwf-active-hours`
  read it)?
- `control`'s ask-user after a Finished g-: should that case print `continue`, or name a
  condition, once the emitting branch is found?
- The cutover keys: delete outright (and the validate note), or keep the note with a
  gate it really describes? (The backlog entry offers both; deletion fits the
  no-blow-out constraint.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about 3 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, four small ones.
- [ ] **Risk**: Are there high-risk components that need isolation? No; the closure gate is
  left unchanged.
- [x] **Independence**: Can parts be worked on separately? Yes.

Two signals fire, but each fix is a few lines or a docs edit, and splitting would
quadruple the per-phase review overhead for no isolation benefit. One task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four fixes shipped and the five backlog items retired, plus two cutover items the cutover removal made moot; 2.4 active
hours against 3.3 estimated.

## Lessons Learned
None.
