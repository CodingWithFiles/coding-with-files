# Upgrade CwF in place and migrate task docs to v2.2 - Maintenance
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Review Anchor**: 669804802637800d36daa5d34b13152faeb1e995

## Goal
Define ongoing maintenance, monitoring, and support requirements for Upgrade CwF in place and migrate task docs to v2.2.

## Monitoring Requirements
- `cwf-manage validate` after every commit: no deprecation count, no provenance or
  sha256 violation. A permission violation is clamped with `fix-security` on sight.
- The migration's held-file report when another install runs it.

## Maintenance Tasks
- Known limit, BACKLOG "Latest-chain forward walk drops an over-cap waiver after a
  self-loop or revert round": fails closed; another round recovers.
- BACKLOG "security-review-changeset reads the main checkout's task directory from a
  linked worktree": dry runs of the probe must use the main checkout until fixed.
- The source of the `security-review-changeset` 0700 drift found before 303 g- is
  unknown; if it recurs, find what writes the mode.

## Incident Response
### Common Issues
- **Closure refuses a clean phase**: run `security-review-changeset --probe
  --wf-step=<step> --task-num=<n>`; the reason token names the cause.
- **A phase file reads not v2.2**: re-run the census from 303 g- TC-13; fix by hand and
  record it as 303.4 did in `hand-changes.md`.

## Success Criteria
- [x] Open defects recorded in BACKLOG.md
- [x] Validate OK at the rollout checkpoint

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
No maintenance work beyond the BACKLOG items above.

## Lessons Learned
See j-retrospective.md.
