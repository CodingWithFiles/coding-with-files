# Owner verified tap gate - Rollout
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Define deployment strategy and rollout plan for Owner verified tap gate.

## Deployment Strategy
It ships with the next release, with no stages. Installed projects get it when they next upgrade: `cwf-manage update` runs the
settings merge, which registers both hooks. A new session is needed before they act.

- What users notice: a waiver is a question with Yes and No, and a Yes runs the command shown. Nothing is pasted
- The typed command still works. It is the way when the signing key waits for a passphrase or a touch, or there is no
  question tool
- A question sent with its answer filled in is now refused, in every project, whatever it asks

### Pre-Deployment Checklist
- [x] The test cases and the suite pass; the owner accepted the automated case for the one half that could not run live
- [x] `cwf-manage validate` is OK, with the changed hashes refreshed
- [x] A real waiver was given by a tap on a phone
- [ ] The owner merges, tags and releases

## Monitoring
See i-maintenance.md.

## Rollback Plan
### Triggers
- A command runs without the owner's Yes
- A filled-in answer gets past the check, for example after a Claude Code update
- Ordinary questions are refused

### Procedure
Revert this task's commit. In this repository that also takes both registrations out of `.claude/settings.json`. In an
installed project, check that file after the downgrade, and remove any entry left for `posttooluse-owner-tap`. Waivers
already given stay valid: they are ordinary waiver seals with one extra line.

## Success Criteria
- [x] The change can be released as it stands
- [x] It can be undone with one revert

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Ready to release; the owner merges, tags and releases.

## Lessons Learned
None.
