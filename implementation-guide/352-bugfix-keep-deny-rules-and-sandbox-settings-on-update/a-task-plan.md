# Keep deny rules and sandbox settings on update - Plan
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Baseline Commit**: 60fcd0c1b2e39466fc388b628cda1d63b05cacaa
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Installing or updating CwF leaves the user's own `Read(...)` deny rules and `sandbox` settings in `.claude/settings.json` as they were.

**Why (intent):** a user who denied `Read(./.env)`, or turned the sandbox on, loses that protection at the next install, init or update, and nothing says so. Task 351 found it in every install and update it tried, and CwF's release check refuses to publish while it is open.
**Explicit request:** "do a task to fix this `Installing or updating CwF deletes the user's own Read deny rules and sandbox settings`"
**Useful?** Yes, against its cost: the merge must tell its own entries from the user's, where today it clears by shape. The alternative, telling users to keep such rules in `settings.local.json`, leaves the silent loss for everyone who has not read that.
- "fix this `Installing or updating CwF deletes the user's own Read deny rules and sandbox settings`": costs a rule for who wrote an entry, and a rare case where nobody can say. The backlog entry answers that case: keep the entry and print it.
**Existing code touched:** `.cwf/scripts/command-helpers/cwf-claude-settings-merge`, its test, `.cwf/docs/sandboxing.md`, `INSTALL.md`, and the recorded hash of the script

## Success Criteria
- [x] With CwF's sandbox feature off, the default, a user's `Read(...)` deny rules and `sandbox` settings are the same after an install, an init and an update as before
- [x] With the feature on, a user's own `Read(...)` deny rules and other `sandbox` settings are kept beside CwF's
- [x] Changing CwF's list of denied paths, or turning the feature off, still removes what CwF wrote, for installs made by earlier versions too
- [ ] An entry that could be either's is kept, and the user is told which one and what to do
- [x] The documents say what CwF owns in the file, and they match what it does

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.4 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.3 h
**Complexity**: Medium
**Dependencies**: none

## Major Milestones
1. **Rule settled**: how an entry is judged CwF's, the user's or unknown
2. **Fix in place**: the merge follows the rule, with tests
3. **Trials rerun**: Task 351's reproduction no longer loses anything

## Risk Assessment
### High Priority Risks
- **CwF's own entries stay behind**: a path taken off the list, or the feature turned off, and the old rules remain
  - **Mitigation**: tests for both, starting from the file an earlier release writes

### Medium Priority Risks
- **A user's weaker setting outlives CwF's**: keeping the user's `sandbox` settings could keep one that undoes what the feature promises, such as `failIfUnavailable: false`
  - **Mitigation**: settle in requirements which side wins for the keys that CwF writes
- **The privacy check reads the same file**: it trusts the acceptance ledger only when the sandbox is enabled there, so a user's own enabled sandbox now counts after a merge
  - **Mitigation**: look at that check in design

## Dependencies
- None outside this repository

## Constraints
- Core Perl only; no new file in the user's repository unless design shows that one is needed
- The settings file of an existing install carries no record of who wrote what

## Open Decisions
- How does CwF know that an entry is its own: from what is in the file, from a record, or both?
- When the feature is on and the user has their own `sandbox` block, how do the two combine, and who wins on a key that both set?
- What does the user see when an entry cannot be accounted for, and does it repeat on every run?

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one function and its callers
- [ ] **Risk**: no
- [ ] **Independence**: no

No signal triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The criteria are met, but for the fourth, which the owner changed in b-: an entry that both the user and CwF wrote is removed with CwF's, and a line says so.

## Lessons Learned
A criterion about who owns an entry is a decision for the owner, not an assumption for the plan.
