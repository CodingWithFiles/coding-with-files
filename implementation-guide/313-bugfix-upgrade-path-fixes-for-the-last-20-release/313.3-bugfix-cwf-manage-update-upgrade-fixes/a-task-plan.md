# cwf-manage update upgrade fixes - Plan
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Baseline Commit**: 8ddf80badf1ec1854b39a918cab06187c108e43d
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Fix `cwf-manage update` and the installer's laydown so the next upgrade does not refuse
over CwF's own files, does not lose the task stack, tells the owner what is left to do,
lays files down without group or other access, and gives a restore that works when it
refuses a release.

**Why (intent):** Parent task 313: the last 2.0 release is what every install upgrades
*from* into 2.1, so fixes to `update` pay off from the next upgrade on. Both known
upgrades to v2.0.308 hit the refusal and the emptied stack, and worked the remaining
steps out afresh. Task 313.1's f- review found that the sha256 refusal's restore leaves
files the release added staged and on disk.

**Explicit request:** group 2 of the parent (as accepted by the owner): "`cwf-manage
update`: ignore CwF's own runtime files in the clean-tree check and keep or re-sync the
task stack; print the remaining upgrade steps on success (the code half of the
runbook)". Folded in by owner decisions in 313.1: "Lay down the CwF trees under umask
0277" (b-, 2026-11-25) and "cwf-manage refusal message restore leaves added files
staged" (f- review). For the umask item the owner chose, on 2026-11-26, "0077 dirs, 0277
files": directories are created under 0077, files written under 0277, because a plain
0277 umask makes directories 0500 and the laydown cannot write into them (probed:
`checkout-index` exit 128).
**Useful?** Yes. The alternative is the same two refusals and rediscovered steps on
every upgrade out of the last 2.0 release.
- "ignore CwF's own runtime files in the clean-tree check": without it the update
  refuses on a file the update itself would ignore, and the owner commits a
  `.gitignore` line by hand first.
- "keep or re-sync the task stack": without it every upgrade leaves the stack empty
  until someone runs `task-stack sync`.
- "print the remaining upgrade steps on success": without it the order lives only in
  `INSTALL.md`, which an agent may not read.
- "Lay down the CwF trees under umask 0277": without it files land with the process
  umask and are repaired afterwards; a laydown that stops before the repair leaves
  them group- or world-readable.
- "refusal message restore leaves added files staged": without it the printed restore
  leaves the release's added skills and agents in place, to load at the next restart.
**Existing code touched:** `.cwf/scripts/cwf-manage` (`cmd_update`, `dirty_records`,
`$refuse_tampered`); `scripts/install.bash` (`install_read_tree`, `install_copy`);
their tests under `t/`; `.cwf/security/script-hashes.json` for `cwf-manage`; `INSTALL.md`
where it describes what `update` prints or refuses.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An update starts when the only uncommitted files under the CwF directories are
  ones CwF creates at runtime, and still refuses on any other uncommitted change there.
- [ ] After a successful update the task stack holds what it held before.
- [ ] A successful update ends by naming the upgrade steps left for that install, in
  `INSTALL.md`'s order.
- [ ] After a laydown by either method, and before any repair pass, no laid-down file
  or directory has a group or other bit, and no file exceeds its recorded ceiling.
- [ ] Following the sha256 refusal's restore leaves nothing the release added, staged or
  on disk, in the restored directories.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.2 h
**Complexity**: Medium
**Dependencies**: Task 313.1 (`INSTALL.md` runbook: the step list and the undo procedure)

## Major Milestones
1. **Clean-tree check and task stack**: runtime files no longer refuse the update; the
   stack survives it.
2. **Laydown modes**: both install methods lay down owner-only files at or below their
   ceilings.
3. **Messages**: the remaining-steps lines on success and the corrected restore on a
   sha256 refusal.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The clean-tree exemption is wide enough to let a real uncommitted change
  under `.cwf/` through, which the laydown then destroys.
  - **Mitigation**: Exempt only named runtime paths; test that any other untracked or
    modified file there still refuses.
- **Risk 2**: The refusal's restore is itself wrong in a way that leaves the tampered
  tree loadable (the defect being fixed).
  - **Mitigation**: Use the restore `INSTALL.md` already gives and 313.1 ran (TC-11),
    and run it from the printed text in a test.

### Medium Priority Risks
- **Risk 3**: Laying files down under 0277 breaks a step after the laydown that writes
  into the trees (the copy method's `chmod u+rx`, `cwf-apply-artefacts`, the version
  file write).
  - **Mitigation**: Scope the umask to the file-writing step only; a test runs a full
    update by each method.
- **Risk 4**: The printed steps and `INSTALL.md` drift apart.
  - **Mitigation**: Name the `INSTALL.md` section in the output; a test checks the
    printed steps against the runbook's step list.
- **Risk 5**: Like every `update` fix, these reach an install only once it carries them:
  the update that installs them still runs the old code.
  - **Mitigation**: Accepted by the parent plan; 313.1's runbook carries those upgrades.

## Dependencies
- Task 313.1's runbook (`INSTALL.md` § "Upgrading an existing install" and § "Undoing an
  uncommitted upgrade"), already on the parent branch.

## Constraints
- Core Perl and POSIX shell only; `install.bash` stays bash.
- The `fix-security` clamp and `update`'s exact-mode pass stay: an older installer or
  updater still runs on the install being upgraded.
- The adopter's own files keep their modes: the umask covers only the CwF laydown.
- Hash refresh in the same commit for every changed recorded file.

## Open Decisions
- Clean tree: which runtime paths are exempt, and where does the list come from (a
  fixed list in `cwf-manage`, or the release's `.gitignore` artefact lines)?
- Task stack: keep the file's contents through the laydown, or re-sync it from the
  branch after?
- Other runtime files the laydown removes (the review capture log, the sandbox
  violation log): kept, or left to go as now?
- Remaining steps: a fixed list of the steps after `update`, or worked out per install
  (for example whether v2.1 phase files remain, or what `validate` reports)?
- Refusal restore: print the commands, or point at the `INSTALL.md` section?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the clean-tree check
  and stack, the laydown modes, the messages.
- [ ] **Risk**: Are there high-risk components that need isolation? No: each fix is
  small and tested on its own.
- [ ] **Independence**: Can parts be worked on separately? Partly, but they share
  `cmd_update` and its tests.

One signal: no further decomposition. This is already a subtask of a decomposed task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Delivered as planned, plus the trusted kept-path check added in c-; see j-retrospective.md for the variance.

## Lessons Learned
Scope held; the one addition came from design, not from implementation.
