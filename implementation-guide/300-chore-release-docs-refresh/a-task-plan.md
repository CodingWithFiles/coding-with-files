# Release docs refresh - Plan
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Baseline Commit**: 9c760d73d770c587eb2dacf813383c391150345d
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Bring the project's user-facing and planning docs in line with the code on `main`
(`9c760d73`, Task 299) so the owner can cut a release from it.

**Why (intent):** the last tag is `v1.1.257`, and Tasks 258–299 have landed since. Docs that
describe removed or changed behaviour as current mislead adopters reading a release, and
mislead the agent that plans the next task from BACKLOG.md.

**Explicit request:** "update our README, BACKLOG (for example `Two BACKLOG.md entries
describe validate_read_path_allowlist as current (lines 1333 and 1392). They need amending
through backlog-manager.`), and other docs so that we're ready for a release."

Named deliverables:
1. README updated.
2. BACKLOG updated, including the two entries at lines 1333 and 1392 that treat
   `validate_read_path_allowlist` as current (it was removed in Task 299), amended
   **through `backlog-manager`**, not by hand.
3. Other docs updated as needed for the release.

Out of scope, restated because they are prohibitions: tagging, pushing tags, creating a
GitHub release and merging to main are human-only actions. This task prepares the docs; it
does not cut the release.

## Success Criteria
- [ ] No BACKLOG.md entry describes removed or superseded code as current; both
      `validate_read_path_allowlist` entries (lines 1333 and 1392 at baseline) read
      correctly against Task 299's removal.
- [ ] README's statements about commands, task types, phase counts, installation,
      structure and version match the code at the task's tip.
- [ ] Every other top-level or `docs/` doc the audit flags as stale for Tasks 258–299 is
      corrected, or recorded as deliberately left alone with a reason.
- [ ] `backlog-manager validate` passes, `cwf-manage validate` passes, and `prove -r t/`
      is green at the task's tip.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: n/a · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 1.5 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 3.0 h
**Complexity**: Low–Medium (the edits are simple; the staleness audit across Tasks 258–299 is the bulk)
**Dependencies**: `backlog-manager` (`modify`), CHANGELOG.md entries for Tasks 258–299 as the source of what changed

## Major Milestones
1. **Audit**: list every stale statement across README, BACKLOG and the other docs against Tasks 258–299.
2. **BACKLOG**: amend stale entries through `backlog-manager`.
3. **README and other docs**: correct the remaining stale statements.
4. **Gates green**: the validators and the test suite pass at the tip.

## Risk Assessment
### High Priority Risks
- **Missed staleness**: 42 tasks have landed since `v1.1.257`, and a manual skim will miss some.
  - **Mitigation**: drive the audit from each CHANGELOG `### Impact` line (removed and
    renamed identifiers, skills, flags) and grep the docs for each one, rather than reading
    the docs cold.

### Medium Priority Risks
- **Hand-editing BACKLOG.md**: this bypasses the canonical-form check, and Task 299 made a non-canonical file a GLOBAL-003 error.
  - **Mitigation**: every BACKLOG change goes through `backlog-manager`; `validate` runs after each one.
- **Rewriting history**: CHANGELOG entries record what was true at the time, so "correcting" them would falsify the record.
  - **Mitigation**: CHANGELOG entries are left as written; only living docs are corrected.
- **Hashed docs**: a doc tracked in `script-hashes.json` (e.g. under `.cwf/docs/`) needs its hash updated.
  - **Mitigation**: follow `.cwf/docs/conventions/hash-updates.md`; `cwf-manage validate` gates it.

## Dependencies
- CHANGELOG.md entries for Tasks 258–299 (source of truth for what changed).
- `backlog-manager modify` supports the edits needed for the two named entries.

## Constraints
- BACKLOG.md edits go only through `backlog-manager`; the owner requires this.
- No tagging, release creation or merge to main.
- CHANGELOG.md history is not rewritten.

## Open Decisions
- Which docs count as "other docs"? Candidates: COMMANDS.md, INSTALL.md, DESIGN.md,
  CWF-PROJECT-SPEC.md, CLAUDE.md, `docs/`, and the shipped `.cwf/docs/`. Requirements
  should decide whether shipped `.cwf/docs/` is in scope or only top-level and `docs/`.
- For the two `validate_read_path_allowlist` entries: should each be reworded (the
  allowlist-configurability idea still stands for the write-side list) or retired as
  superseded? Decide per entry from its remaining value.
- Should release prep include release notes (a summary of Tasks 258–299 for the owner's
  GitHub release), or does the per-task CHANGELOG suffice? This would widen the stated
  goal, so it is the owner's call.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No; one concern (doc accuracy) across several files.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes (per doc), but each part is small.

One signal triggered (<2), so no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four milestones met. Scope widened by owner decision (FR4, 2026-10-05). 1.5 active
hours against 3.0 estimated.

## Lessons Learned
The audit, not the edits, was the bulk; estimate it in d-, not f-.
