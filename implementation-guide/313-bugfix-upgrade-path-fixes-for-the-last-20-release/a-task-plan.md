# upgrade path fixes for the last 2.0 release - Plan
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Baseline Commit**: 260ade7bd27d3748fb7da0e4d0982a8d7b633acd
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Fix the upgrade-path defects that adopters hit, before the owner tags the last 2.0
release (`v2.0.312` onwards).

**Why (intent):** The owner has said the next release is the last 2.0 release. Every
adopter on v1.1.x, or holding v2.1 task files, will upgrade into it. The two installs
upgraded to v2.0.308 (2026-11-15) hit each defect below, and each worked the upgrade
sequence out afresh. Leaving them in the last 2.0 release makes them the upgrade
experience for the whole 2.0 line.

**Explicit request:** "one bugfix task with three subtasks in the order 1 → 3 → 2", where
the three groups, as put to the owner and accepted, are:
1. Upgrade docs (`INSTALL.md` § Update): the docs half of "Upgrade has no runbook";
   installer vs `update` (docs fix: `update` is the only route for an existing install,
   a `file://` clone is a valid source); old installs run `fix-security` first.
2. `cwf-manage update`: ignore CwF's own runtime files in the clean-tree check and keep
   or re-sync the task stack; print the remaining upgrade steps on success (the code
   half of the runbook).
3. `migrate-v2.1-to-v2.2`: the TTY refusal message; the stopped-run message; report
   mode rewriting committed records; the reseal dropping per-lens body hashes.

**Useful?** Yes. The cost is one task of mostly small fixes. The alternative is shipping
the last 2.0 release with the same failures both known upgrades hit, and every adopter
paying for them in owner turns and rediscovered steps.
- "1. Upgrade docs": the cheapest group, and the only one that helps an adopter
  upgrading from any older version, since an old install runs its own old `update`.
- "2. `cwf-manage update`": helps only once an install already carries the fix (the
  update runs the installed copy), so it pays off from the next upgrade on. Worth having
  because 2.0.312 is what installs will upgrade *from* into 2.1.
- "3. `migrate-v2.1-to-v2.2`": every v2.1 adopter runs it once. Two items are message
  text; the other two concern an integrity signal the migration loses, which is a
  Correct (security) concern.
**Existing code touched:** `INSTALL.md`; `.cwf/scripts/cwf-manage` (the `update`
subcommand); `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`; their tests under `t/`;
`.cwf/security/script-hashes.json` for each changed recorded file.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An adopter following `INSTALL.md` alone can upgrade an existing install, in one
  stated order, without choosing a route that leaves artefacts out and without a
  validate run failing on permissions it was not told to fix.
- [ ] An upgrade does not refuse to start over files CwF itself creates at runtime, and
  does not leave the task stack emptied.
- [ ] A successful upgrade tells the owner which upgrade steps remain for that install.
- [ ] Every refusal or stop message the v2.2 migration prints names a remedy that works
  and does not lose recorded owner reasons.
- [ ] The v2.2 migration neither changes committed records in its report mode nor
  removes a review round's integrity data without that loss being reported.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 8 h (across the three subtasks)
**Complexity**: Medium
**Dependencies**: None external

## Major Milestones
1. **313.1 Upgrade docs**: `INSTALL.md` carries the ordered upgrade runbook.
2. **313.2 v2.2 migration**: messages fixed; committed records and round integrity data
   handled as decided.
3. **313.3 `cwf-manage update`**: clean-tree check and task stack fixed; remaining steps
   printed on success.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The reseal fix weakens or smooths an integrity signal instead of
  surfacing it.
  - **Mitigation**: The owner decides between carrying the hashes forward and recording
    their loss, in 313.2's requirements; security review on that subtask.
- **Risk 2**: The clean-tree exemption in `update` is wide enough to let a real
  uncommitted change through.
  - **Mitigation**: Exempt only named CwF runtime paths; test that any other untracked
    or modified file still refuses.

### Medium Priority Risks
- **Risk 3**: The runbook in docs and the steps `update` prints drift apart.
  - **Mitigation**: 313.3 derives the printed steps from what `validate` reports, and
    313.1 is done first so 313.3 has the list to match.
- **Risk 4**: Fixes in `update` do not reach adopters upgrading from older versions.
  - **Mitigation**: Accepted; 313.1's docs carry those adopters.

## Dependencies
- 313.3's printed steps depend on 313.1's step list.
- The owner's decisions in 313.2 (see Open Decisions).

## Constraints
- Tagging and releasing stay human-only; this task ends before any tag.
- Existing install behaviour for adopters on old versions cannot be changed; only docs
  reach them.
- Core Perl only; recorded permission ceilings and hash registration for every changed
  recorded file.

## Open Decisions
- Reseal: should the migration carry per-lens body hashes, finding counts and
  `security` lists forward, or record that they were dropped so `validate` reports it?
- Report mode: should it write nothing once a record is committed, or record its state
  change somewhere other than the committed record?
- Waiver confirmation: keep the TTY requirement and only fix the message, or read the
  confirmation from the controlling terminal so piped output does not defeat it?
- `update` clean tree: exempt CwF's runtime files from the check, or write the
  `.gitignore` lines before it?
- Task stack after `update`: keep it through the update, or re-sync it after?
- Remaining steps: how does `update` work out which steps an install still needs?
- Installer vs `update`: the docs fix was put to and accepted by the owner
  (2026-11-25); requirements for 313.1 confirm it rather than reopen the installer
  change.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: docs, `update`, the
  migration.
- [x] **Risk**: Are there high-risk components that need isolation? Yes: the integrity
  handling in the migration.
- [x] **Independence**: Can parts be worked on separately? Yes: three files with no
  shared code; only 313.3's printed steps follow 313.1.

Three signals: decompose into 313.1 (upgrade docs), 313.2 (v2.2 migration), 313.3
(`cwf-manage update`), done in that order, as the owner requested.

## Status
**Status**: Finished
**Next Action**: /cwf-new-subtask 313 for 313.1, 313.2, 313.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria met (evidence: g- Acceptance). Subtasks 313.1, 313.3 and
313.2 shipped the runbook, the `update` fixes and the migration fixes. The parent's
rehearsal added the `INSTALL.md` step-2 remedy for an older updater.

## Lessons Learned
The upgrade path from an old install runs the old updater, so only docs can help
there. The rehearsal found exactly such a gap (j-).
