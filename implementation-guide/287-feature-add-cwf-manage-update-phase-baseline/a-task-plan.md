# Add cwf-manage update-phase-baseline - Plan
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Baseline Commit**: 5976b96b66f7c061258339bb0217e179bb905be7
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Add `.cwf/scripts/cwf-manage update-phase-baseline`, which records known "past sins"
(reported, non-violation `cwf-manage validate` warnings the owner already knows about)
so that a plain `validate` run squelches them.

**Why (intent):** a default `validate` repeats the same known, accepted warnings on every
run (today five off-set phase-file lines and the `no-templates` history line). A line
that is always there gets read past, so a new warning is easy to miss. With the known
ones acknowledged, a line in the default output means something new.

**Explicit request** (BACKLOG entry, identified in Task 286; the owner's handover,
verbatim):
- "The baseline names tasks by their FULL task-path (e.g.
  `1-bugfix-cig-command-permissions`), never by task number: several early tasks share
  a number (the three task 1s)."
- "A warning covered by the baseline is NOT printed by a plain `cwf-manage validate`."
- "`cwf-manage validate --verbose` ALWAYS prints every warning, baselined or not."
- The owner's clarification in this session: the baseline acknowledges/waives the
  warnings so that they are **squelched** on a plain `validate`; `--verbose` still
  shows them.

Warnings in scope today (this repository): the off-set phase-file lines (tasks 1, 1, 5,
7, 24) and the phase-set history `no-templates` line (tasks 1, 1, 1, 2, 3).

**Prohibitions carried from the entry, restated:** a baseline never affects violations
or the exit status.

## Success Criteria
- [ ] On this repository, once the owner has baselined the known warnings, a plain
      `validate` prints none of them, and still prints `validate: OK`.
- [ ] `validate --verbose` prints every warning, baselined or not, and marks which ones
      are baselined.
- [ ] A warning not covered by the baseline (a new task, or a new kind) still prints on a
      plain run.
- [ ] Baselining never changes the violation list or the exit status. This is shown by a
      case where a baselined task also carries a violation.
- [ ] The baseline identifies each task by its full task-path. Two tasks that share a
      number are acknowledged independently.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 0.8 h · g Testing: 0.2 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.2 h · **Total**: 2.8 h
**Complexity**: Medium
**Dependencies**: Task 286's validate reporting (`CWF::PhaseSetHistory`,
`_phase_set_lines`) and the off-set report (`CWF::Validate::Workflow::off_set_files`).

The estimate already allows for the roughly 4× overestimate seen in Tasks 285 and 286.

## Major Milestones
1. **Requirements and design settled**: which lines can be baselined, where the baseline
   lives, and who may write it.
2. **Squelching in validate**: a plain run hides covered lines, and `--verbose` shows
   them marked.
3. **The command that writes the baseline**, plus tests.
4. **Acceptance on this repository**: the owner baselines the known warnings, and a
   plain `validate` is quiet apart from `validate: OK`.

## Risk Assessment
### High Priority Risks
- **Squelching a security or integrity signal**: a baseline that could hide a SECURITY
  line, a stale approval or an approvals-file problem would turn the baseline into a way
  to silence tampering signals.
  - **Mitigation**: baselining is limited to an explicit allowlist of report kinds, and
    security and integrity report lines are never baselinable. Requirements settle the
    list.
- **The baseline becomes an agent-writable waiver**: if an agent can write it, the agent
  can hide what it would rather the owner didn't see.
  - **Mitigation**: decide in requirements whether the command is human-only, like
    `approve-phase-set` (TTY guard, committed copy at HEAD only). If it is, the owner's
    deny rules (D-G) need a matching entry, and that change is the owner's to make.

### Medium Priority Risks
- **A baseline entry quietly covers a new problem** in the same task, for example a
  second off-set file appearing in a baselined task.
  - **Mitigation**: decide whether an entry covers the whole task and kind, or the exact
    detail (the file names).
- **Stale entries pile up** after a task is repaired or deleted.
  - **Mitigation**: decide whether stale entries are reported, as stale approvals are.
- **The `no-templates` line lists numbers, not paths**, so the output doesn't match the
  task-path key.
  - **Mitigation**: `--verbose` names task-paths for baselined lines. The design settles
    the exact format.

## Dependencies
- Task 286's approvals store and command, as the pattern to reuse
  (`implementation-guide/phase-set-approvals.json`, `cwf-manage approve-phase-set`).
- The owner, for acceptance: if the command is human-only, the owner runs it and commits
  the baseline.

## Constraints
- Perl, core modules only, macOS system Perl.
- Violations and the exit status are unaffected. This is restated from the entry and not
  negotiable.
- Security signals are surfaced, never smoothed.
- Agents never write owner-approval stores and never edit `.claude/settings.json`.

## Open Decisions
- Which report kinds can be baselined? Candidates: off-set phase files, the
  `no-templates` and `root-commit` history lines, owner-approved differences (the 260
  line), and unrecorded or malformed headers. Transient ones such as `not-committed`
  probably can't be. Security, approvals-store and SECTION_REFS lines can't be. This one
  needs the owner's call.
- Does an entry name the warning kind as well as the task, and for off-set files, the
  exact file names?
- How is the baseline stored and read? For example, like `phase-set-approvals.json`,
  where only the committed copy at HEAD counts. And is it a separate file, or folded into
  the approvals file?
- Is the command human-only, like `approve-phase-set`? This needs the owner's call.
- Is an entry that no longer matches any warning reported as stale, and where: on a
  plain run or only with `--verbose`?
- What does a plain run print about what it hid? Nothing, or a single count line?
- What does the command take: one task-path per call (like `approve-phase-set`), or
  "baseline everything currently reported"?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No; about 3 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: a store, a filter in
      validate, and a writer command, all one concern.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The security
      risk is handled by an allowlist, not isolation.
- [ ] **Independence**: Can parts be worked on separately? No: the filter and the writer
      share the store format.

No signals triggered, so there are no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria are met. The first two were met on this repository: the owner committed the baseline inside the task (`4ef119c2`), and g- Pass 4 verified it. Milestone 4's wording ("quiet apart from `validate: OK`") is looser than b- AC1. A plain run also prints the baselined count line and the Task 260 approval line, both by design. Measured 2.1 active hours against 2.8 h estimated.

## Lessons Learned
Even after the 4× correction the estimate was high (2.8 h estimated, 2.1 h measured), though it was closer once the reopened g- passes were counted.
