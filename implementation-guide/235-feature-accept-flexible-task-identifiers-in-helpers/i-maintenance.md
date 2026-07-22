# Accept flexible task identifiers in helpers - Maintenance
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.1

## Goal
Define ongoing maintenance for the flexible-identifier resolver and the migrated helpers. CWF is a local, file-based toolset with no runtime service, so "maintenance" here means integrity, regression coverage, and completing the migration across the remaining helpers.

## Monitoring Requirements
### System Health
- **Integrity**: `cwf-manage validate` must stay green. Any sha256 mismatch on `CWF::TaskPath`, `CWF::Common`, `CWF::TaskContextInference`, or a migrated helper is surfaced — never smoothed. Permission drift is fix-on-sight via `cwf-manage fix-security`.
- **Regression**: `prove -r t/` (currently 1160 tests) is the health signal; `t/taskpath.t` TIER B is the resolver's contract test.

### Application Metrics
- **Correctness signal**: helpers resolve all four identifier forms and reject conflicts/malformed input with input-free diagnostics; bare-num call sites behave identically (AC4).
- No engagement/KPI/error-rate telemetry — not a service.

### Alerting Rules
- **Critical**: `cwf-manage validate` reports a sha256 mismatch on a resolver file → stop and surface (possible tampering).
- **Warning**: a helper mis-resolves an identifier → capture as a regression test before fixing.
- **Info**: reviewer advisories deferred to backlog (below) tracked as normal backlog items.

## Maintenance Tasks
### Regular Maintenance Schedule
- **Per-task (ongoing)**: any edit to a hashed resolver file refreshes its sha256 in the same commit (hash-updates convention).
- **On migration follow-up**: when the two backlog items land, re-run the full suite and add fixture coverage mirroring `t/taskpath.t` TIER B.
- **Periodic**: dead-code audit (see `.cwf/docs/dead-code-audit.md`) — the promotion of `_enumerate_all_tasks` → `enumerate_tasks` removed one private scanner; confirm no third re-implementation reappears.

### Preventive Maintenance
- Keep the resolver the single enumeration source — new helpers needing a task should call `resolve_arg`/`resolve_any`, not re-glob `implementation-guide/`.
- Guard the two anchoring invariants (`\A…\z` + `/aa`) when touching `validate`/`scratch_dir`; a regression re-opens the trailing-newline / Unicode-digit holes (covered by `t/taskpath.t` TC-16 and `t/scratch.t` TC-14).

## Incident Response
### Common Issues
- **Ambiguous identifier resolves wrong task**: resolver returns `ambiguous identifier; candidates: <nums>` by design (dedupe by `full_path`). If a caller silently picks first-match instead, that caller is bypassing `resolve_arg` — route it through the resolver.
- **`conflicting task identifiers (resolved to X and Y)`**: `--task-num` and `--task-path` disagree; expected — the user must supply agreeing identifiers or just one.
- **`cannot enumerate tasks (not in a CWF repo?)`**: helper invoked outside a CWF repo / with an empty `implementation-guide/`; distinct from `no task matches identifier` on purpose (TC-9).

### Troubleshooting Guide
- **Symptom**: helper exits non-zero on a form that should resolve.
  - **Diagnosis**: reproduce with the bare resolver via `t/taskpath.t` fixture or a direct call; check the leading reason token (invalid / cannot enumerate / no task matches / ambiguous / conflicting / missing).
  - **Resolution**: fix at the resolver if the form is genuinely valid; else the input is malformed by contract. Add a TC to `t/taskpath.t`.
- **Symptom**: `cwf-manage validate` fails after editing a resolver file.
  - **Diagnosis**: sha256 vs permission — permission is clamp-on-sight; sha256 means the hash wasn't refreshed in-commit (or tampering).
  - **Resolution**: refresh the hash in the same commit as the edit; never add tooling that silences the signal.

### Escalation Procedures
- **Level 1**: reproduce via the test suite; most issues are contract questions answered by `t/taskpath.t`.
- **Level 2**: resolver-design change → return to `/cwf-design-plan` for a follow-up task.
- **Level 3**: N/A (no production incident surface).

## Performance Optimisation
### Optimisation Areas
- Enumeration is a single `glob` over `implementation-guide/*-*-*` plus descendant scan per resolve. Task counts are small (hundreds); no optimisation warranted. If a helper resolves repeatedly in a hot loop, cache the `enumerate_tasks` result at the call site rather than complicating the resolver.

### Scaling Strategy
- N/A — local file scan; scales with task-directory count, which is bounded by project history.

## Documentation
### Runbooks
- Migrating a further helper: add `--task-num`/`--task-path` parsing, call `resolve_arg(num_cand, path_cand, positional)`, key exit codes off the leading reason token (REASON-TOKEN CONTRACT comment in `CWF::TaskPath`), derive all downstream paths from the resolved canonical `num` (FR7), print reasons input-free (FR6). Refresh the file's sha256 same-commit.

### Knowledge Base
- Deferred follow-ups (BACKLOG.md):
  - **Standardise command-helpers on `CWF::Options`** (Medium) — several helpers still hand-parse options.
  - **Extend flexible task identifiers to the version-router trampoline helpers** (Medium) — `status-aggregator`/`context-inheritance` route on a bare-num `detect_version`; flexible forms need canonicalising before routing.
  - **Unify directory-scan helpers** (annotated) — related to the enumeration consolidation.

## Success Criteria
- [x] Integrity + regression signals identified (`cwf-manage validate`, `prove -r t/`)
- [x] Maintenance schedule tied to CWF's actual cadence (per-task hash refresh, migration follow-ups, periodic dead-code audit)
- [x] Common issues documented with the resolver's reason-token contract
- [x] Migration runbook captured for the remaining helpers
- [x] Next steps suggested

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance framed around integrity (`cwf-manage validate`), regression coverage (`t/taskpath.t` TIER B), and the two backlog follow-ups that complete the migration. No runtime monitoring applies. The single-enumeration-source rule and the two anchoring invariants are the standing things to protect.

## Lessons Learned
Like the rollout template, the maintenance template assumes a running service (SLA, on-call, auto-scaling). For a file-based tool the durable maintenance concerns are integrity signals and preventing re-divergence (a third re-implementation of task enumeration, or a regression re-opening the anchoring holes) — captured as preventive rules rather than dashboards.
