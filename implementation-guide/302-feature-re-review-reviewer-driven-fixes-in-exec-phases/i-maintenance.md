# Re-review reviewer-driven fixes in exec phases - Maintenance
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.1
- **Review Anchor**: b49d5e406fca5d332e966f633318801d00479c0d

## Goal
Define ongoing maintenance, monitoring, and support requirements for Re-review reviewer-driven fixes in exec phases.

## Monitoring Requirements
- `cwf-manage validate`: hashes, permissions, provenance, and the count of unmigrated
  v2.1 trees (275 until Task 303).
- Rounds per phase and owner-choice stops: the review-convergence data behind the v2.2
  limit's default (302.6 f- took ten rounds; 302 g- needed the owner for a third).
- Closure refusals (`post-round-change`): each one is content no reviewer saw.

## Maintenance Tasks
- **Task 303**: migrate this repository after the owner decides on the 78 held trees.
- **v2.1 path removal**: once no supported install holds a v2.1 tree, remove the v2.1
  round rules and the deprecation notice in one task (302.6 i-).
- **Permission clamp after checkout**: a fast-forward leaves hash-tracked files above
  their ceiling; run `cwf-manage fix-security` before `prove`.
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using documented methodology.

## Incident Response
### Common Issues
- **Closure refuses with "content changed after the last review round"**: run a fix
  round (Step 8 again); its window starts at the last round's end.
- **Changeset helper exits 3 (`third-round-needs-owner`)**: v2.1 stops before a third
  round; the owner waives the last round or re-reviews.
- **Changeset helper exits 2 (over cap)**: the halt is recorded; the owner reviews,
  waives, defers or discusses. Parent integration phases expect a waiver.
- **Permission tests fail after a checkout**: `validate` names the files; clamp with
  `fix-security` (the owner runs it for `.claude/agents/`).
- Migration issues: see 302.6 i-.

## Success Criteria
- [x] Archive ref `refs/archive/302.6-chore` removed (302.6 i-, TC-9; none left)
- [x] Monitoring named
- [x] Common issues documented with resolutions

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`git for-each-ref refs/archive/` lists nothing: the 302.6 archive ref is already gone.

## Lessons Learned
None new.
