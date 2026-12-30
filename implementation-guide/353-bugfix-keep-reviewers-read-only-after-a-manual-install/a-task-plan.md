# Keep reviewers read-only after a manual install - Plan
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Baseline Commit**: c4f9c4a4966267e419fd868f61ee47eb19a97f2c
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
CwF's reviewer agents are held to read-only Bash commands however CwF got onto the computer: by script, by hand, or in a clone.

**Why (intent):** a reviewer reads text that may be hostile. The limit on its Bash calls is there for the day that text persuades it. After a manual install, or in a fresh clone on another computer, the limit is off, `validate` says OK, and nothing tells the user. Task 351 found it, and it is the last known security issue that blocks a release.
**Explicit request:** "yes, do that as a bugfix task", for the backlog entry "A manual install leaves CwF's reviewer agents without their read-only Bash limit"
**Useful?** Yes, against its cost: one more state for the check to handle, or one more thing a user is told at session start. The alternative, a line in `INSTALL.md` alone, reaches only those who read it, and nobody re-reads an install guide after a clone.
- "A manual install leaves CwF's reviewer agents without their read-only Bash limit": costs the above; the entry also asks for fresh clones to be reached, which are the commoner case.
**Existing code touched:** the `agent-scope` tool-check (`.cwf/lib/CWF/ToolCheck/`, `.cwf/scripts/hooks/pretooluse-bash-tool-check`) or the session-start hook, depending on the first open decision; their tests; `INSTALL.md`; `.cwf/docs/tool-check-rules.md`; recorded hashes

## Success Criteria
- [x] After each manual install method, once the project is initialised, a CwF reviewer's Bash call outside the permitted list is refused, or the user has been told that it would not be
- [x] The same holds in a fresh clone of a project that uses CwF, for a user whose home directory has no CwF settings
- [x] A user's own list, and a limit the user has switched off or set to observe, are left as they are
- [x] The main agent and agents that are not CwF's are judged as before
- [x] The documents say when the limit is on, and match what happens

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.2 h
**Complexity**: Medium
**Dependencies**: none

## Major Milestones
1. **Route settled**: the owner has chosen how a computer with no settings file is handled
2. **Fix in place**: with tests that fail on the old code
3. **Trials rerun**: Task 351's manual installs and clone show the limit on, or the user told

## Risk Assessment
### High Priority Risks
- **A reviewer is refused something it needs**: computers that had no limit get one, and a review stops short
  - **Mitigation**: the permitted list stays the one that script installs already use; `observe` and `off` keep working

### Medium Priority Risks
- **A choice to have no limit is overridden**: somebody removed the file on purpose
  - **Mitigation**: the documented way to switch the limit off is kept, and the documents say what removing the file does
- **A repeated note is learned as noise**
  - **Mitigation**: if a note is the route, it appears only while the limit is off and names one command

## Dependencies
- None outside this repository

## Constraints
- Core Perl only
- The checked-in layer may narrow the permitted list, never widen it (Task 253)
- Task 253's owner decision 1: the permitted list lives in a settings file and is "NOT embedded in code"; "none is reopened without the owner"

## Open Decisions
- With no settings file, what happens: does the limit apply with CwF's shipped list, is the file made at session start, or is the user told to make it? The first reopens Task 253's decision 1, so the owner chooses.
- What counts as "no settings": no file at all, or also a file that names no rules?
- Does `validate`, which says OK today, have anything to say about it?

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no, one check and its documents
- [ ] **Risk**: no
- [ ] **Independence**: no

No signal triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The criteria are met; see `g-`.

## Lessons Learned
State the fault as what a user gets, not as the file that is missing: the fix then need not be to write the file.
