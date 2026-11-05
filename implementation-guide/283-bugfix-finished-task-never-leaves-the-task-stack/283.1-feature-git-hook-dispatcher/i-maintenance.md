# git hook dispatcher - Maintenance
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.2
- **Review Anchor**: 81fbd9ba39cc74c50837563ff228c1a670ea3cd8

## Goal
Define ongoing maintenance, monitoring, and support requirements for git hook dispatcher.

## Monitoring Requirements
This is local tooling with no service, so there is no uptime or alerting. Three runs act
as the checks:
- **`cwf-manage validate`**: a `sha256` violation on a `.githooks/` stub or a
  `1N-cwf-*` part. That is tampering or an unrefreshed template, and it is surfaced,
  never smoothed.
- **`cwf-manage update`**: install skips and warnings, each naming its hook or variable.
- **The hook itself**: `[CWF] ERROR: cwf-git-hook-dispatch: <hook>: <part>: …` on
  stderr when a part fails or is refused.

## Maintenance Tasks
- **New git versions**: `@DISPATCHED` in `CWF::GitHooks` is githooks(5) minus
  `@EXCLUDED`. A hook git adds later is not dispatched until it is added to one list.
  Check githooks(5) when the minimum supported git version moves.
- **pre-commit marker**: `PRE_COMMIT_MARKER` is copied from upstream's `hook-tmpl`. If
  pre-commit changes that line, the manager is no longer detected, and the install
  would move its hook. Re-check it when a pre-commit major version ships.
- **Stub or part template edits**: refresh the template's hash in `script-hashes.json`
  in the same commit, or every installed copy reads as tampered.
- **Adding a CwF part** (283.2 first): name it `1N-cwf-<name>`, ship its template under
  `.cwf/templates/install/githooks/`, and record its hash. The dispatcher refuses an
  unrecorded one.
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) as usual.

## Incident Response
### Common Issues
- **`<dispatcher> is missing from this checkout`**
  - **Cause**: a branch older than the dispatcher is checked out, or `.cwf/` is absent.
  - **Resolution**: check out a branch that has it, or restore `core.hooksPath` (below).
- **`<part>: refused: …`**
  - **Cause**: a CwF part differs from its recorded template hash.
  - **Resolution**: treat it as tampering first. Re-run the install to rewrite it from
    the template only after the difference is explained.
- **A project hook stopped running after the install**
  - **Cause**: it was moved to `<hook>.cwf-moved`, or it was skipped (excluded hook,
    manager mode).
  - **Resolution**: read the install warnings. Move its body into
    `.githooks/<hook>.d/50-repo-default` (or its own `NN-name` part).
- **Moved hooks lost**
  - **Cause**: `git clean -fdx` or `git stash -u` before `.githooks/` was committed.
  - **Resolution**: none from CwF; the install warns about this. Commit `.githooks/`.
- **Hooks don't run in a fresh clone**
  - **Cause**: `core.hooksPath` is local config.
  - **Resolution**: run the install once per clone (`INSTALL.md`, "Fresh clones").

### Escalation
Remove the hooks per project: set `core.hooksPath` back to `cwf.previousHooksPath` (or
unset it), and unset `cwf.previousHooksPath`. See `INSTALL.md` § "4. Git hooks",
"Removal".

## Performance Optimisation
One fork and exec per part, and stdin is read once. Nothing to tune unless a hook
gains many parts.

## Documentation
- `INSTALL.md` § "4. Git hooks": behaviour, trust limits, managers, removal.
- The dispatcher's header comment: usage and exit codes.
- `docs/conventions/design-alignment.md`: the "Install template" and "CwF git hook
  part" rows.

## Success Criteria
- [x] Monitoring: `validate`, install output and hook stderr (no service)
- [x] Maintenance procedures documented
- [x] Common issues documented with resolutions
- [ ] 283.2's part runs clean through the dispatcher

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance is by exception. The two external couplings are the githooks(5) name list
and the pre-commit marker line.

## Lessons Learned
See `j-retrospective.md`.
