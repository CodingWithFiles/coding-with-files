# Accept flexible task identifiers in helpers - Rollout
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Goal
Define how the flexible-identifier changes reach CWF users, and how to reverse them if a defect surfaces.

## Deployment Strategy
### Release Type
- **Strategy**: Tagged-release rolling update. CWF has no runtime service and no user cohorts; "deployment" is the squashed commit landing on `main`, tagged `v1.1.235`, and picked up per-project via `.cwf/scripts/cwf-manage update`. Each consuming project updates on its own schedule — this is the rolling dimension.
- **Rationale**: Matches the established CWF distribution model (archaeological main + `cwf-manage` releases). No canary/blue-green machinery exists or is warranted for a local file-based toolset; the safety comes from the pre-merge review gate and per-project opt-in update timing.
- **Rollback Plan**: `git revert` of the task's squash commit (or `cwf-manage rollback` on a consuming project to the prior recorded release). The change is purely additive — bare-num call sites are unchanged (AC4) — so a revert restores exact prior behaviour with no data migration.

### Pre-Deployment Checklist
- [x] Code review completed — 7 reviewer passes across f/g (security ×2, best-practice ×2, improvements, robustness, misalignment); no security or robustness findings, advisories fixed in-changeset or backlog-deferred
- [x] All tests passing — `prove -r t/`: 1160 tests, 80 files, all pass
- [x] Security scan completed — resolver eq-matches against enumerated tasks; input-free diagnostics; `/aa` + `\A…\z` anchoring closes Unicode-digit and trailing-newline holes; `cwf-manage validate: OK`
- [x] Performance validated — enumeration is local globbing; full-suite wall-time unchanged within noise (NFR1)
- [x] Documentation updated — helper behaviour is self-describing via `--help`/usage; BACKLOG updated with two follow-ups (CWF::Options standardisation, trampoline-family extension)
- [x] Integrity refreshed — `.cwf/security/script-hashes.json` sha256 refreshed same-commit for every edited hashed file; recorded perms clamped to ceiling (0500/0700)
- [ ] Merge to `main` + tag `v1.1.235` + `cwf-manage` release — **human-only** (see Status)

## Rollout Plan
### Phase 1: Task branch (complete)
- **Scope**: `feature/235-…` branch — f and g committed (`10135ce`, `230e3ad`), validate OK.
- **Success Metrics**: full suite green; end-to-end smoke on the real repo confirms all four identifier forms resolve, must-agree conflict caught, canonical num flows downstream (FR7).

### Phase 2: Land on `main` (pending human action)
- **Scope**: squash task branch → `main`, tag `v1.1.235`.
- **Verification after landing**: re-run `prove -r t/` and `cwf-manage validate` on `main`; dog-food the migrated helpers on the next task's phases.

### Phase 3: Per-project uptake
- **Scope**: consuming CWF projects adopt on their next `cwf-manage update`.
- **Monitoring**: none automated; regressions surface through normal helper use and each project's own test runs. Backward-compat (AC4) means existing bare-num invocations are unaffected.

## Monitoring
### Key Metrics
- **Correctness**: `cwf-manage validate` clean on `main` post-merge; full `t/` suite green.
- **Behaviour**: migrated helpers accept the new forms and reject conflicts/malformed input with input-free diagnostics; bare-num call sites unchanged.

### Alerting
- No runtime alerting (local tool). The integrity signal is `cwf-manage validate`; a sha256/permission drift is surfaced, never smoothed.

## Rollback Plan
### Triggers
- A migrated helper mis-resolves an identifier (wrong task) or breaks a bare-num call site.
- `cwf-manage validate` reports a hash/permission mismatch attributable to this change.
- Any resolver path leaks raw input into a shell/path/git (security regression).

### Procedure
1. **Immediate**: identify the offending helper from the failing invocation / test.
2. **Rollback**: `git revert` the squash commit (change is additive, no migration to undo), or `cwf-manage rollback` on an affected consuming project.
3. **Re-validate**: `prove -r t/` + `cwf-manage validate` to confirm restored state.
4. **Analysis**: capture the mis-resolution case as a regression test before re-attempting.

## Success Criteria
- [x] Deployment path defined (tagged release + `cwf-manage update`), matching CWF's distribution model
- [x] Pre-deployment checklist complete except the human-only merge/tag/release step
- [x] Phased plan reflects branch → main → per-project uptake
- [x] Rollback plan documented (additive change → clean revert)
- [ ] Landed on `main` and released — deferred to human (merge/tag/release are human-only)

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: Merge to `main`, tag `v1.1.235`, and `cwf-manage` release are human-only actions — not performed here.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Rollout plan tailored to CWF's file-based, tagged-release distribution. No runtime deployment to perform: the change is committed on the task branch (f=`10135ce`, g=`230e3ad`), validate OK, 1160 tests green. Landing on `main` + tagging + release remain human-only and are intentionally not executed here.

## Lessons Learned
The stock rollout template assumes a user-facing service (cohorts, canary, error-rate alerting); CWF's reality is a local tool shipped by tagged release, so the phased-% framing was re-cast as branch → main → per-project uptake. The additive design (AC4 backward-compat) is what makes rollback a clean `git revert` with no migration.
