# Install and update fixes - Plan
**Task**: 354 (bugfix)

## Task Reference
- **Tracker ID**: internal-354
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/354-install-and-update-fixes
- **Baseline Commit**: 0536ed3d3b58ba6fd186d9dca3185441e350a6f5
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A user who installs CwF, or updates to it, by following the guide gets a committed, working install, with nothing left out and no failure the guide does not explain.

**Why (intent):** a release is next. Task 351 tried installs and updates before it and they work, but the guide and `/cwf-init` lose files from the commit, end in a `validate` failure they do not explain, and state a git version on which CwF cannot run. New and updating users meet these first.
**Explicit request:** "do a "install and update fixes" task to fix those issues", the issues being those listed to the owner just before:
1. `/cwf-init`'s commit step stages nothing when the tool-check is declined
2. the upgrade steps end in a failing `validate` and leave new agent links uncommitted
3. `README.md` and `INSTALL.md` ask for Git 1.7+, which is older than CwF can run on
4. a fresh install's first review needs the owner's confirmation, which the guide says only of upgrades
5. old script installs need `fix-security` before `validate`

**Useful?** Yes, against its cost: a longer guide, which every updating user reads, and a release that waits for this task. The alternative is to release with the faults named in the release notes.
- "1": small; the fault met all four fresh installs of Task 351.
- "2": a few sentences and paths; only projects set up on old releases meet the `validate` failure.
- "3": two lines; the work is in finding the true figure.
- "4": a sentence or two; without it a new user's first review is refused with no warning.
- "5": a sentence; it reaches only users who read the guide before they run `validate`.
**Existing code touched:** `INSTALL.md`, `README.md`, `.claude/skills/cwf-init/SKILL.md`, the closing line of `fix-security` in `.cwf/scripts/cwf-manage`, tests, recorded hashes

## Success Criteria
- [x] After a fresh install by either route, with the tool-check declined or accepted, following `/cwf-init` to its end leaves none of CwF's files uncommitted
- [x] After an update that adds an agent, a skill and a rule, following the guide leaves none of CwF's files uncommitted, and a clone of the result passes `fix-security`
- [x] Every failure Task 351 met while following the guide is either gone or named in the guide at the step where it appears, with what to do
- [x] The stated git version is the oldest on which CwF works, judged by the git options its shipped scripts use
- [x] No command says that more was checked than was

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.1 h · c Design: 0.1 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.2 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 0.9 h
**Complexity**: Low
**Dependencies**: none

## Major Milestones
1. **Facts settled**: the git version, and which paths init and an update write
2. **Fixes in place**: guide, skill and message
3. **Trials**: a fresh install and an update followed as written, in scratch repositories

## Risk Assessment
### High Priority Risks
- **A wider `git add` stages the user's own files**: a private hook part, or an agent of their own
  - **Mitigation**: name only CwF's paths, and keep the guide's warning about `50-repo-default`

### Medium Priority Risks
- **The guide grows until nobody reads it**
  - **Mitigation**: replace sentences rather than add, and say each thing at the step where it is needed
- **The git figure is wrong again**: this is a claim nobody can run here on an old git
  - **Mitigation**: derive it from the options in the scripts and git's own release notes, and record which option sets it

## Dependencies
- None outside this repository

## Constraints
- Core Perl only
- The update leaves an existing configuration alone on purpose; this task does not change that
- Merging, tagging and releasing are the owner's

## Open Decisions
- How does a commit step name optional paths, so that one missing path does not lose the rest?
- Does the guide list the links under `.claude/` by pattern, or does a command stage them?
- What does `fix-security` say in place of `validate: OK`?
- Is a git older than the minimum refused at install, or only named in the requirements?

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one guide and one skill
- [ ] **Risk**: no
- [ ] **Independence**: the items could be done apart, but they edit the same steps

One weak signal; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The criteria are met; see `g-`.

## Lessons Learned
A version requirement is a fact to look up, not to guess.
