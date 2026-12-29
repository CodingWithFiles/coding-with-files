# Check fresh installs and updates before release - Plan
**Task**: 351 (discovery)

## Task Reference
- **Tracker ID**: internal-351
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/351-check-fresh-installs-and-updates-before-release
- **Baseline Commit**: 321aaf4e48b244e1c7b7aa6e0bed3ff54ec38a0e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Find out whether CwF, as the code stands now, installs into a new repository and updates an existing one cleanly, so that the owner can decide whether to release it.

**Why (intent):** a precursor to a release. The last release is `v2.0.328`; an installed `cwf-manage` runs its own update, so a fault in a release's update path is hard to correct afterwards.
**Explicit request:** "do fresh installs and cwf updates from previous versions work cleanly from our current code base?"
**Useful?** It costs a few hours of trial installs. The alternative is to release on the test suite alone, which runs the install and update code but may not follow the documented steps from each older release.
- "do fresh installs ... work cleanly from our current code base": every new user takes this path first; the cost is a handful of trial repositories
- "cwf updates from previous versions work cleanly from our current code base": every existing user takes this path; the cost grows with the number of starting versions, so requirements choose them
**Existing code touched:** none. This task reports; it repairs nothing. It exercises `scripts/install.bash`, `.cwf/scripts/cwf-manage`, `/cwf-init`'s helpers and `INSTALL.md`

## Success Criteria
- [x] For each supported way to install, the record shows whether a new repository ends up with a working CwF, and what the user saw
- [x] For each chosen earlier version, the record shows whether the documented update ends with a working CwF at the current code, and what the user saw
- [x] After an update, work the user already had (tasks, settings, hooks, their own files) is shown to be intact, or each loss is named
- [x] Every fault found can be reproduced from the record, says whom it affects, and is marked as blocking a release or not
- [x] The owner has a plain answer to the question, with what was not tried

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 1.0 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.3 h
**Complexity**: Medium
**Dependencies**: the released tags, which are in this repository

## Major Milestones
1. **Coverage agreed**: which installs, which starting versions, and what "cleanly" means
2. **Trials run**: each combination tried in a throwaway repository, with its output kept
3. **Answer given**: faults ranked, blockers named, release question answered

## Risk Assessment
### High Priority Risks
- **A trial passes here but not for a user**: this repository's settings, hooks path or home directory could leak into a trial
  - **Mitigation**: run each trial in its own repository with its own home directory and git config, and say what still differs from a user's computer
- **A trial changes something real**: an installer that resolves the wrong root could write to this repository or to the user's home directory
  - **Mitigation**: compare this repository's state before and after; never run a trial on a real project

### Medium Priority Risks
- **"Exit 0" is taken for "clean"**: an update can succeed and still leave warnings, lost files or a broken first task
  - **Mitigation**: judge each trial by using CwF afterwards, not by the exit status alone
- **Too many versions to try**: 40 or so tags exist
  - **Mitigation**: choose versions by where the update code or the installed layout changed

## Dependencies
- The released tags and their installers
- The owner, for the choice of versions and for the release decision

## Constraints
- No tags, pushes or releases: those are the owner's
- The sandbox makes parts of `.claude/` read-only, and `INSTALL.md` tells users not to install from inside Claude Code; the trials must allow for that
- Current code is not pushed, so the GitHub install line can be tried only against a local source
- Faults become backlog entries or tasks of their own, not fixes here

## Open Decisions
- Which earlier versions does an update have to work from?
- What must hold for a result to count as "cleanly": no errors, no warnings, no manual steps beyond the documented ones?
- Does the migration of old phase files (v2.1 to v2.2) belong to "update", or is it a separate step that is out of scope?
- Do both install methods (read-tree and copy) and the manual steps in `INSTALL.md` all need a trial?
- What does the current code present as its version when it has no tag yet?
- Where do the trials run, given the sandbox?

## Decomposition Check
- [ ] **Time**: no, hours
- [ ] **People**: no
- [ ] **Complexity**: no; two concerns, install and update, that share one method
- [ ] **Risk**: no; the trials are isolated by design
- [x] **Independence**: installs and updates could be tried separately, but one task gives one answer

One signal, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five criteria are met. The answer: they work, but not cleanly.

## Lessons Learned
Asking the owner which versions matter kept the trials few.
