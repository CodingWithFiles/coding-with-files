# status drops missing phase files, reports 100% - Plan
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Baseline Commit**: 42d32df0504f6c57993f7dbec77073fa4b18fd10
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Task status silently drops missing phase files and reports 100%.

**Why (intent):** the retrospective gate and every status view trust the task
percentage to reach 100% only when every phase the task type requires is terminal.
A phase file that is expected but not on disk currently leaves both the numerator and
the denominator, so the one state that should read short reads complete, and nothing
says so. The owner caught it by eye in Task 279; nothing deterministic did.

**Explicit request:** "task status silently drops missing phase files and reports
100%" — fix that. Two BACKLOG entries describe the same defect and are the source for
this task:
- `BACKLOG.md` "Task status silently drops phases from both numerator and
  denominator" (High; Task 261). Asks: a **missing** phase warns, naming task and
  phase; an **extra** phase warns and is otherwise ignored (not counted, not failed).
- `BACKLOG.md` "workflow-manager status scores a deleted mandatory phase file as
  absent, not 0%" (High; Task 279). Asks: each expected-but-absent file is reported
  as `missing` (0%), never omitted; `cwf-checkpoint-commit` and the closure gate read
  the same set.

Both entries are retired by this task.

**Reproduced** (2026-09-25, scratch `task-285/repro.pl`): a copy of Task 284's
directory with every phase Finished scores 100; the same copy with
`j-retrospective.md` deleted also scores 100.

**Where the entries are stale** (verified at baseline): Task 265 moved presence onto
`CWF::TaskLayout::compare`, which already returns `present`, `missing` (with reason
`absent` | `not-a-regular-file`) and `off_set`. `CWF::SubtaskGate` already treats
`missing` as blocking, so the 261 entry's "one fail-open site" is closed. The defect
is now narrower: `CWF::TaskState::_get_all_statuses` (hence `state_done` /
`state_achievable`) and `status-aggregator-v2.1::list_v21` (hence the `--workflow`
per-phase view) read only `present` and discard `missing`. `off_set` is already
reported by `cwf-manage validate` (`CWF::Validate::Workflow`) but not by status.

## Success Criteria
- [ ] A task with any expected phase file absent (or present but not a regular file)
      never reports 100% complete; that phase counts as 0% in the task percentage.
- [ ] The per-phase status view lists every expected phase, and names each missing
      one as missing (with why), instead of omitting it.
- [ ] A missing phase produces a warning that names the task and the phase; a
      whole-tree sweep does not repeat the same warning for the same task.
- [ ] An extra (phase-shaped, not in the type's set) file is reported and does not
      change the percentage or fail the command.
- [ ] Existing behaviour holds where it is correct: a fresh task with no phase files
      still reads 0; an undeterminable phase set still reads unknown, not 0; the
      subtask gate's verdicts do not change.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 1.5 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6 h
**Complexity**: Medium
**Dependencies**: `CWF::TaskLayout::compare` (Task 265), per-type template symlinks

## Major Milestones
1. **Defect pinned by failing tests**: missing-phase, not-a-regular-file and extra
   cases reproduce against `state_done` and the `--workflow` view.
2. **Counting fixed**: the percentage and the per-phase view account for every
   expected phase.
3. **Reporting added**: missing and extra phases are warned about, once per task.
4. **Consumers checked**: every caller of the changed functions verified unchanged
   or deliberately changed; hashes refreshed; full suite green.

## Risk Assessment
### High Priority Risks
- **Risk 1**: Counting a missing phase as 0% changes the score of every in-flight
  task whose later phase files were never created (e.g. tasks from before a type
  gained a phase). Under the MIN-bottleneck formula this could drop them to 0/25%.
  - **Mitigation**: measure the whole tree before and after; list every task whose
    number moves and confirm each move is a correct one. `task-workflow create`
    copies the full set, so a modern task should not move.
- **Risk 2**: The fresh-task row (no files yet → 0) and the unknown rows (undef) are
  load-bearing distinctions from Task 265; a naïve change can collapse them.
  - **Mitigation**: keep the existing row tests; add the new rows to the same table.

### Medium Priority Risks
- **Risk 3**: Warning volume across a 280-task sweep turns a real signal into noise.
  - **Mitigation**: one warning per task per process; measure the live-tree output.
- **Risk 4**: The `--workflow` output shape is installed surface consumed by the
  retrospective skill and machine readers; adding missing entries changes it.
  - **Mitigation**: find every reader of that output before changing it.
- **Risk 5**: `state_achievable` ranks tasks for inference; a changed completion
  moves the ranking.
  - **Mitigation**: include it in the before/after tree measurement.

## Dependencies
- `CWF::TaskLayout::compare` as the single owner of "present" / "missing".
- Hash manifest refresh for every edited hashed file.

## Constraints
- Core Perl only; `#!/usr/bin/env perl`, `use utf8;`.
- Status helpers are machine-consumed: advisories go to stderr, exit status
  unchanged unless the design decides otherwise.
- One owner of "what counts as a phase": no second enumeration beside
  `compare()` / the template symlinks.

## Open Decisions
- Does a missing phase enter the MIN-bottleneck as 0%, or does its presence cap the
  result in some other way (e.g. "never 100")? Which reads correctly for the tree?
- Does the missing/extra report travel as data in the status output (per-phase
  entry, task field), only on stderr, or both?
- Is `not-a-regular-file` reported the same as `absent`, or distinctly?
- Does status also report extras, or is `cwf-manage validate`'s existing off-set
  report enough? (The 261 entry asks for a warning; widening status to do it is the
  owner's call.)
- Do `cwf-checkpoint-commit` and the retrospective closure gate need changing, or do
  they already read the corrected functions? (The 279 entry names them.)
- Where the once-per-task dedup lives: in the library or in each sweep caller.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ~6 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — counting and
      reporting over one existing comparison.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the
      behaviour change is contained and measurable across the tree.
- [ ] **Independence**: Can parts be worked on separately? No — reporting depends on
      the same comparison the count uses.

0 signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met (g-testing-exec.md). Scope was widened twice by the owner (recorded phase set; shipped migration and validate line); both source BACKLOG entries retired.

## Lessons Learned
The "extra phases warn" ask stayed in validate (b- D1). See j-retrospective.md.
