# Keep launch ledger readable on reviewer resume - Plan
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Baseline Commit**: 750c58d45293e941cd3da4eda2c951f88f1a0017
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Resuming a stopped reviewer leaves the launch ledger readable, and a ledger that cannot be read is reported as that, not as absent.

**Why (intent):** The launch ledger is what tells a reviewer's late report from this round's. Resuming one reviewer adds a second line for its id, and the reader then rejects the whole file. Until the next review round opens, no reviewer in either family can be attributed, and the check that refuses an earlier run's report is off. Opening that next round then deletes the file, with the launch records of reviewers still running. Meanwhile the round reports `ledger-absent`, whose documented remedy is to register a hook that is registered and working.
**Explicit request:** Fix the backlog entry "Resuming a stopped reviewer makes the whole launch ledger unreadable" as Task 348: (1) resuming a stopped reviewer no longer makes the ledger unreadable; (2) the error no longer blames the wrong cause.
**Useful?** Yes: without it the only protection is remembering never to resume a reviewer, and a stalled reviewer is exactly when one is resumed. The cost is a small change to one reader, one state function and their documents.
- "resuming a stopped reviewer no longer makes the ledger unreadable": the alternative is launching a new reviewer each time, which costs a full review and relies on memory.
- "the error no longer blames the wrong cause": the alternative is a reader sent to repair a hook that works, while the damaged file goes unexamined.
**Existing code touched:** the ledger reader in `.cwf/lib/CWF/Common.pm`, `ledger_state` in `.cwf/lib/CWF/SecurityReview.pm`, the comments and documents that define the run-attribution values, and their tests.

The backlog entry says the damage lasts until the repeated line ages out, possibly days. The capture log and `_compact_ledger` show otherwise: the next round boundary deletes the unreadable file. This plan uses the corrected account.

## Success Criteria
- [x] After a reviewer is stopped and resumed, every reviewer in the ledger, the resumed one included, is still attributed to the run it was launched in.
- [x] Opening the next round after a resume keeps the launch records that are still within retention.
- [x] Adding a line to the ledger still cannot move an already recorded reviewer to another run.
- [x] A round whose ledger exists but cannot be read says so, with a remedy that fits; `ledger-absent` appears only when there is no ledger.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 0.4 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 1.8 h
**Complexity**: Low
**Dependencies**: None outside the repository

## Major Milestones
1. **Behaviour agreed**: what a repeated id means, in the same run and in another one
2. **Fix in place**: reader, state report and documents agree, with tests that fail on the old code
3. **Closed**: full suite passing and the backlog entry retired

## Risk Assessment
### High Priority Risks
- **Weakening the identity check**: rejecting a repeated id was deliberate, as an appended line is the cheapest way to move a reviewer to another run.
  - **Mitigation**: Keep the third success criterion as a test, and have the security reviewer judge the design.

### Medium Priority Risks
- **A resume in a later round**: the hook records the run current at the resume, so the second line may name a different run. A fix for equal lines only would leave that case broken.
  - **Mitigation**: Settle it in requirements and cover it with a test.
- **A new state value missed by a reader**: the run-attribution values are listed in several documents and skills.
  - **Mitigation**: Search for every use before and after the change.

## Dependencies
- None. The harness behaviour (a second `SubagentStart` with the same `agent_id` on resume) was observed in Task 343.

## Constraints
- The start hook must still never block or fail a reviewer, and appends stay one short line.
- A damaged ledger must still never refuse a real report.
- Hash-tracked files get their recorded hash refreshed in the same commit.

## Open Decisions
- What does a repeated id naming a different run mean: damage to the file, or a resume whose first launch still counts?
- Is a repeated line worth reporting anywhere, or is it ordinary?
- How is an unreadable ledger reported: a new value, or an existing one with its reason?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signal applies: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four success criteria are met. The ledger stays readable after a resume, a resumed reviewer stays with the run it was launched in, and a ledger that cannot be read is reported by its cause.

## Lessons Learned
The backlog entry proposed accepting a repeated id only when the run is the same. Planning showed that a reviewer resumed in a later round would still have broken the ledger.
