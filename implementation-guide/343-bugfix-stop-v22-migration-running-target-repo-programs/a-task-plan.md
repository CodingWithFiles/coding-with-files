# Stop v2.2 migration running target repo programs - Plan
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Baseline Commit**: 89744b4305e21b7212d49eb0177adbeacc662666
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Running the v2.1 to v2.2 migration against a repository runs no program named in that
repository's config or attributes.

**Why (intent):** a human runs the migration unsandboxed, and `--base-dir` can name a
repository that someone else, or an agent, can write to. Its `git status` can then start a
program that the repository names, with the human's full access. This is the one open
medium-impact security issue, so it also blocks the next release.
**Explicit request:** "start task 343 for the v2.2 migration git status fix". That backlog
entry, "The v2.2 migration's git status runs programs from the target repo's config", asks
for:
- "running the migration against a repository runs no program named in that repository's
  config or attributes";
- "If no override closes a path (the filter path may not have one), the entry's fix states
  that `--base-dir` must be trusted and the docs say so";
- "Check, against the same outcome, every git call a human runs unsandboxed against a
  directory they may not control".

**Useful?** Yes. The alternative is to document that `--base-dir` must be trusted and
lower the rating, which leaves a warning as the only control for a command whose purpose
is to be pointed at another repository.
- "running the migration against a repository runs no program…": the core fix. Its cost
  is a change to how the migration learns what is uncommitted.
- "If no override closes a path…": a fallback, costing a few lines of docs. Needed only
  for a path the fix cannot close.
- "Check… every git call a human runs unsandboxed…": costs one survey. Without it the
  same defect may stay in a sibling command.

**Existing code touched:** `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (`changed_paths`),
`CWF::Common::status_records` or its callers, and possibly
`.cwf/scripts/migrations/record-phase-sets` with `CWF::PhaseSetHistory`, which makes the
same status call; their tests, and `script-hashes.json`.

## Success Criteria
- [x] A migration run, report or `--write`, against a repository set up to start a program
  through each route the entry names (file-system monitor, content filter, submodule
  config) starts none of them, and the test shows each route does fire without the fix
- [x] The migration still refuses a tree with uncommitted changes and still accepts a
  clean one, in every case the existing tests cover
- [x] Every git call that a human runs unsandboxed against a directory they may not
  control is listed with a verdict: safe, fixed here, or trust required and documented
- [x] No known medium or high security issue is left open by this task

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.15 h · c Design: 0.25 h · d Implementation plan: 0.15 h
- e Testing plan: 0.05 h · f Implementation: 0.3 h · g Testing: 0.15 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.15 h · **Total**: 1.3 h

Scaled from the measured hours of Tasks 340 to 342.
**Complexity**: Medium
**Dependencies**: none outside the repository

## Major Milestones
1. **Routes reproduced**: each way the target repository can start a program is shown to
   fire against the current code
2. **Survey complete**: every other git call of this kind has a verdict
3. **Routes closed**: the same reproductions start nothing, and the full suite passes

## Risk Assessment
### High Priority Risks
- **An unlisted route stays open**: git can start programs from config in more ways than
  the three the entry names, and new git versions add more
  - **Mitigation**: derive the list from git's documentation and observed behaviour, and
    prefer a fix that removes the exposure to one that blocks named keys
- **The dirty check weakens**: `--write` relies on it to avoid overwriting uncommitted
  work, so a safer call that misses a change trades one harm for another
  - **Mitigation**: existing dirty-tree tests stay unchanged, with cases added for any
    state the new check reads differently

### Medium Priority Risks
- **Shared helper changes reach other callers**: `status_records` also serves
  `task-workflow delete` and `checkpoints-branch-manager`
  - **Mitigation**: decide the scope in design, and run those callers' tests
- **The survey grows the task**: it may find defects well outside the migrations
  - **Mitigation**: anything beyond this mechanism goes to the owner as a scope decision

## Dependencies
- None external

## Constraints
- Core Perl only, and git as found on the supported platforms, macOS included
- The fix may not depend on the operator checking the target's config first
- Changed hashed files have their recorded hashes refreshed in the same commit

## Open Decisions
- How does the migration learn what is uncommitted without starting a target's program:
  override the settings on the existing status call, or stop using a call that can?
- Can the filter route be closed by an override, given that the driver's name is the
  target's choice? If not, which mechanism avoids it?
- Does the fix belong in the shared status helper, for every caller, or only in the
  callers that can be pointed at another repository?
- What does the migration report for a file whose filter it no longer runs, where only
  the filter could show that the file is unchanged?
- Which commands count as "run by a human, unsandboxed, against a directory they may not
  control"? The survey needs the rule before the list.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one defect class and a survey for it
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No: the survey's verdicts depend on the fix's mechanism

No signal is triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four criteria are met; the evidence is in g-testing-exec.md. 3.3 active hours against 1.3 estimated.

## Lessons Learned
The estimate was scaled from tasks whose design was known at the start. Here design was most of the work.
