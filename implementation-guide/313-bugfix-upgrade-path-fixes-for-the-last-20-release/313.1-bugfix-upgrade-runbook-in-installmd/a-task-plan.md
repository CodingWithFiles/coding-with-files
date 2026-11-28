# upgrade runbook in INSTALL.md - Plan
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Baseline Commit**: 230313ad06be7a9ae28c39ef19878aa74d9f7820
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Give `INSTALL.md` one ordered upgrade runbook for an existing install, so an adopter or
their agent upgrades without rediscovering the steps.

**Why (intent):** Parent 313's goal: both known upgrades to v2.0.308 worked the sequence
out afresh, one took the installer route and lost artefacts, and an old script install
fails its first validate on permissions. Docs are the only fix that reaches an install
whose own `cwf-manage` predates any code fix (parent a-, Risk 4).

**Explicit request:** group 1 of parent 313, as accepted by the owner:
- "the docs half of 'Upgrade has no runbook'"
- "installer vs `update` (docs fix: `update` is the only route for an existing install, a
  `file://` clone is a valid source)"
- "old installs run `fix-security` first"

**Useful?** Yes: a docs-only change of one section, against every adopter repeating the
same discovery and owner turns.
- "the docs half of 'Upgrade has no runbook'": the step list both installs needed; also
  the list 313.3 prints from.
- "installer vs `update`": removes the route that silently drops the `post-checkout`
  hook, `CLAUDE.md` preamble and `.gitignore` lines.
- "old installs run `fix-security` first": one line that saves a 78-violation first
  validate.
**Existing code touched:** `INSTALL.md` only (§ Quick Install's management and recovery
paragraphs, Method 1 § Update, Method 2 § Update, the method table). No code.

## Success Criteria
- [ ] `INSTALL.md` gives one ordered list of upgrade steps for an existing install,
  naming which steps the owner must run in their own terminal and why.
- [ ] No passage presents the quick installer as an equivalent way to update an existing
  install; the recovery case says what to run after it so artefacts are applied.
- [ ] The doc says a `file://` clone is a valid source for an update.
- [ ] An adopter on an old script install is told to repair permissions before the first
  validate.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.5 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 1.8 h
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Runbook written** in `INSTALL.md`.
2. **Conflicting passages aligned** (installer-as-update, method table).

## Risk Assessment
### High Priority Risks
- None: docs only, no behaviour change.

### Medium Priority Risks
- **Risk 1**: The runbook states a step that the code does not need or does differently.
  - **Mitigation**: Each step is checked against the code (`cwf-manage update`,
    `validate`'s fix lines) before it is written.
- **Risk 2**: The runbook goes stale as validate's reports change.
  - **Mitigation**: Point at `validate` as the source of the config steps rather than
    copy every key; name the known ones as examples.

## Dependencies
- None. 313.3 depends on this subtask's step list.

## Constraints
- Docs only; installer behaviour unchanged (owner accepted the docs fix, 2026-11-25).

## Open Decisions
- Where does the runbook sit: one new section the method-specific Update sections point
  at, or inside Method 1 § Update?

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one doc section.
- [ ] **Risk**: High-risk components? No.
- [ ] **Independence**: Separable parts? No.

No signals triggered: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 313.1
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Delivered as planned: the runbook and aligned passages are in `INSTALL.md` (f-, g-).

## Lessons Learned
See j-retrospective.md § Key Learnings.
