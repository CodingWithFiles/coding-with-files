# Review changeset can miss a hidden submodule - Plan
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Baseline Commit**: b3ba2965f50a5e5b64f30aa51bcfb16c511cad95
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
A submodule moved to another commit always reaches the reviewers and the closure gate, whatever
the repository or its git configuration says about ignoring submodules.

**Why (intent):** a sealed review means nothing if a change can close unseen. `.gitmodules` is a
tracked file, so a change to the repository itself can switch the hiding on. A probe on git
2.43.0 with `ignore = all` set there showed a moved submodule missing from `git diff` (working
tree, index, and between two commits), `git diff-tree`, `git log --name-only` and `git status`;
`--ignore-submodules=none` brought it back in the two calls tried with it, `git diff` and `git log`.
**Explicit request:** "create a task to fix `Review changeset can miss a submodule hidden by ignore=all`"
**Useful?** It costs a small change to existing git calls. The alternative is a known way past
review in any repository that has submodules; CwF's own has none, so the gain is for its users.
- "fix `Review changeset can miss a submodule hidden by ignore=all`": as above. The entry also
  asks to reproduce it through the helpers first, and to look at the other `git diff`, `git log`
  and `git status` calls that a gate depends on; both are part of this task.

**Existing code touched:** `security-review-changeset`, `.cwf/lib/CWF/Seal.pm`, any other helper
found to feed a gate, and their tests under `t/`.

## Success Criteria
Each holds wherever the ignore setting is made: `.gitmodules`, `submodule.<name>.ignore` or
`diff.ignoreSubmodules`.
- [ ] The defect is shown first, through the real helpers, by tests that fail on today's code
- [ ] A submodule moved in a commit is in the changeset the reviewers read, its file list and its size count
- [ ] A submodule moved but not committed is reported as uncommitted work, and a phase does not
      close over a submodule change that no review or waiver covers
- [ ] Every git call that a gate depends on is accounted for: fixed, or recorded as unaffected with the reason
- [ ] A repository with no submodules gets the same results as before

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks; based on Task 332's measured 1.3 h, the same fix in the privacy scanner):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.4 h

**Complexity**: Low
**Dependencies**: none outside the repository

## Major Milestones
1. **Reproduced**: failing tests through the changeset helper and the closure gate
2. **Calls listed**: every gate-feeding git call is known, with whether the setting affects it
3. **Fixed**: the tests pass and the full suite is unchanged otherwise

## Risk Assessment
### High Priority Risks
- **A call is missed**: one unfixed call leaves the hole open while the task reads as done.
  - **Mitigation**: list the calls from the code, not from the entry, and test each gate end to end.

### Medium Priority Risks
- **New refusals for submodule users**: a submodule with local edits or untracked files inside
  it, but not moved, could start to count as uncommitted work that the owner chose to ignore.
  - **Mitigation**: settle that case as an open decision below, and test it.
- **Seals already made**: a stricter reading could make a closed phase read as open.
  - **Mitigation**: check that `cwf-manage validate` still passes on this repository, and state
    what happens to an existing seal whose range hid a submodule.

## Dependencies
- None external. Task 332's fix in `cwf-privgrep` is the existing pattern.

## Constraints
- Core Perl modules only, and the oldest git CwF supports
- The files involved are hash-tracked, so each edit refreshes its hash in the same commit
- Out of scope, and left as their own backlog entries: "A configured clean filter can erase a
  changed file from the security changeset, its path list and its cap count" and
  "security-review-changeset diff invocations still lack the per-invocation attribute hardening"

## Open Decisions
- Should the override be given once for all git calls, or at each call that needs it?
- Should edits inside a submodule that has not moved count as uncommitted work?
- What should happen to a seal already made over a range that hid a submodule?
- What stops a later git call from being added without the override?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, a few hours
- [ ] **People**: no
- [ ] **Complexity**: no, one concern
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria are met; see f- and g-.

## Lessons Learned
The entry's own advice, reproduce it first, was right: the tests that did so became the task's tests.
