# Release prep for v2.0 - Plan
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Baseline Commit**: 4c2e976c7ef7e7c0d2c388445b6642fd79bfc9e8
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make `main` ready for the next public release, which the owner has set as a major
version (`v2.0.x`).

**Why (intent):** Task 303 changed the task-file format to v2.2. A format change is a
major bump under the project's versioning rule, and the docs make promises about this
release that the code and text do not yet keep. A public release must match what its
docs say.

**Explicit request:** (the owner's words, from the review of the release gaps)
1. "Removing v2.0 format support … yes, we should do this before the release."
2. "README.md:219 still says new tasks use format v2.1 … yes, we need to update this."
3. "INSTALL.md:238-264 says 'task trees', which Task 306 replaced with 'phase files'
   … yes, we need to update this."
4. "Last time, Task 300 did a docs sweep before release … yes, we need to do a sweep."

**Owner decisions already taken (restated, not to be re-opened):**
- The next tag is `v2.0.x`. Tagging, pushing tags and creating the release stay
  human-only; this task does none of them.
- **Do not remove the Task 306 old-name aliases in this task.** They stay for one
  release as a warning period; the BACKLOG entry "Remove the Task 306 old-name aliases
  at the next minor release" stays open.
- v2.0-format tasks in an adopter's install are **detected and refused, not migrated**:
  after removal, tooling that meets a v2.0 task names it as unsupported and points at
  the last 1.x release. No v2.0 → v2.1 migration is written. (Sibling installs hold
  such tasks: sibling project E 23, cuspy-analysis-engine 6, sibling project B 1; this repo none.)

## Success Criteria
- [ ] No CwF command reads, routes, creates or migrates a v2.0-format task; the v2.0
      code, helpers and tests are gone.
- [ ] Every CwF command that meets a v2.0-format task tells the user it is unsupported
      and where the last release that reads it is, and does not misreport it as some
      other format or as missing.
- [ ] Every installed and top-level doc states the current formats (v2.2 current, v2.1
      deprecated, v2.0 unsupported), and none promises a removal this release has
      already done.
- [ ] The installed and top-level docs use the Task 306 terminology ("phase", "phase
      files") throughout, and none names a command, flag, key or helper that no longer
      exists after Tasks 301–308.
- [ ] `prove -rQ t/` and `cwf-manage validate` pass.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`):
- a Planning: 0.3 h · b Requirements: 0.4 h · c Design: 0.5 h · d Implementation plan: 0.4 h
- e Testing plan: 0.3 h · f Implementation: 2.0 h · g Testing: 0.5 h · h Rollout: 0.2 h
- i Maintenance: 0.2 h · j Retrospective: 0.3 h · **Total**: 5.1 h
**Complexity**: Medium
**Dependencies**: Tasks 300–307 merged to `main` (done).

## Major Milestones
1. **v2.0 support removed**: code, helpers and tests gone; a v2.0 task is refused with a
   clear message.
2. **Format statements corrected**: README, CLAUDE.md, INSTALL and installed docs agree
   on v2.2 / v2.1 / v2.0.
3. **Docs sweep done**: top-level and installed docs checked against Tasks 301–308.

## Risk Assessment
### High Priority Risks
- **Removing v2.0 breaks a v2.1/v2.2 path that shares its code.** v2.0 handling is
  spread over ~50 files (`WorkflowFiles/V20.pm`, `VersionRouter`, `TaskLayout`,
  `PhaseSetHistory`, two `*-v2.0` helpers, ~25 tests), some shared with v2.1.
  - **Mitigation**: inventory each reference before deleting; keep the tests that
    cover the shared paths; the full suite gates every commit.
- **Phase-set history reads old commits.** `PhaseSetHistory` may still need to
  recognise v2.0 file names in git history even when no v2.0 task is live.
  - **Mitigation**: requirements decide whether historical reads keep the v2.0 name
    set; a refuse-on-sight rule must not break history reads.

### Medium Priority Risks
- **Docs sweep turns up more than doc fixes.** Task 300's sweep found stale commands
  and keys.
  - **Mitigation**: fix doc text here; anything needing a code change goes to the
    owner as a fold-in-or-backlog decision, not silently deferred.
- **Migration scripts reference v2.0.** `migrate-v1-to-v2.sh`, `rollback-migration.sh`
  and the v1.0 handling are adjacent.
  - **Mitigation**: settled in requirements (see Open Decisions).

## Dependencies
- None external. The owner reviews the plans before exec.

## Constraints
- Linear history; no tagging, release or merge to `main` by the agent.
- Recorded hashes in `.cwf/security/script-hashes.json` must be updated with every
  hashed file changed or removed.
- Core-Perl only.

## Open Decisions
- Does the v1.0 handling and `migrate-v1-to-v2.sh` / `rollback-migration.sh` go in the
  same removal, or stay? (No v1.0 tasks exist in any known install; widening the scope
  is the owner's call.)
- Must `PhaseSetHistory` (and anything else that reads past commits) still recognise
  the v2.0 file names in history, or does it refuse those too?
- Which commands detect and refuse a v2.0 task, and where does the refusal live (one
  shared check, or each command)?
- Where does the "unsupported" message point: a named last 1.x tag, or a doc section?
- What does the sweep cover: the Task 300 file list (README, COMMANDS, DESIGN,
  CWF-PROJECT-SPEC, CLAUDE.md, INSTALL, conventions) or all of `.cwf/docs/` too?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No — ~5 h.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline — code removal, format
      statements, terminology, sweep — but three of them are doc text.
- [ ] **Risk**: High-risk components that need isolation? No; the removal is gated by
      the full suite.
- [ ] **Independence**: Can parts be worked on separately? Partly, but the sweep must
      see the docs after the removal, so they serialise.

One signal triggered; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
