# git hook dispatcher - Rollout
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.2
- **Review Anchor**: 81fbd9ba39cc74c50837563ff228c1a670ea3cd8

## Goal
Define deployment strategy and rollout plan for git hook dispatcher.

## Deployment Strategy
### Release Type
- **Strategy**: no release of its own. j- fast-forwards this branch into 283's, and
  283.2 builds its stack-rule hook part on top. The owner merges 283 as one squash.
- **Rationale**: the dispatcher has no CwF part to run yet. Released alone, it would
  install stubs that run empty `.d` directories and move a project's own hooks for no
  gain.
- **Rollback Plan**: below. Undoing the install is manual and is documented in
  `INSTALL.md` § "4. Git hooks", "Removal".

### Pre-Deployment Checklist
- [x] Code review: five lenses on f- (two rounds), two on g-. All findings were applied
  or answered in each report's Author Response.
- [x] All tests passing: `prove -r t/`, 123 files, 2618 tests. The one failure is the
  known, pre-existing `t/backlog-roundtrip-live.t`.
- [x] Security: `cwf-manage validate` OK. The new files are hash-registered, and
  `validate` checks installed stubs and CwF parts.
- [x] Performance: not measured, per plan.
- [x] Documentation: `INSTALL.md` § "4. Git hooks", a pointer in `cwf-init`, and two
  rows in `design-alignment.md`.
- [x] Monitoring: n/a. This is local tooling with no service.
- [x] Rollback plan: documented below and in `INSTALL.md`.

## Rollout Plan
### Phase 1: This repo
- **Scope**: done in g- (E5). `core.hooksPath` is `.githooks`, and the old value is
  saved in `cwf.previousHooksPath`. No stub or part is installed yet.
- **Success Metrics**: 283.2's part runs on a real `git checkout`/`commit` here, and
  `validate` stays OK.

### Phase 2: Installed projects
- **Scope**: projects that upgrade to the release carrying 283. `cwf-manage update`
  runs the `git-hooks` inventory row.
- **What an upgrade does** (behaviour that differs from b-/c-; the plans were not
  edited):
  - Existing hooks are renamed to `<hook>.cwf-moved`, not deleted. Until `.githooks/`
    is committed they live only in the work tree, and the install warns about it.
  - `reference-transaction` and `pre-auto-gc` are not dispatched, beside the push-time
    hooks.
  - A3 is narrower: the step is skipped only when an environment override changes
    `core.hooksPath`, not whenever any `GIT_CONFIG_*` variable is set.
  - The dispatcher gets no agent Bash grant.
  - A part with no `#!` line runs under `/bin/sh`, as git itself does.
- **Hook managers** (`.husky`, pre-commit, a path outside the repo): the path is left
  alone. The install warns that the manager must call the dispatcher itself.
- **Fresh clones**: `core.hooksPath` is local config, so each clone runs the install
  once. Until then the committed stubs do not run.

### Phase 3: Full release
- Nothing further; there are no flags or staged enablement.

## Monitoring
### Key Metrics
- `validate` violations on `.githooks/` stubs or `1N-cwf-*` parts. A mismatch is a
  tamper signal and must be surfaced, never refreshed away.
- Install warnings and skips in `cwf-manage update` output. Each names its hook or
  variable.

### Alerting
None. Both signals are reported on the run that finds them.

## Rollback Plan
### Triggers
- A hook fails in a way that blocks commits or checkouts, and no part is at fault.
- The install moves or loses a hook it should have skipped.
- A security finding in the dispatcher, the stub or the hash check.

### Procedure
1. **Immediate, per project**: `git config core.hooksPath "$(git config
   cwf.previousHooksPath)"`, or unset it if none was saved. Then unset
   `cwf.previousHooksPath`. This stops every stub without touching any file.
2. **Restore hooks**: rename each `<hook>.cwf-moved` back to `<hook>`.
3. **Code**: `git revert` the 283 squash on a new task branch, and refresh the hash
   manifest in the same commit.

## Success Criteria
- [ ] Deployment completed without issues (at 283's merge; a human action)
- [x] Monitoring: n/a
- [ ] 283.2's part runs through the dispatcher in this repo
- [x] No rollbacks required

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
There is no separate deployment: 283.1 ships inside 283. This repo is already switched
over (g-, E5). Open owner decisions are carried to j-: an absolute-path stub, a sandbox
write-deny on `.githooks`, a glossary entry, and a session-start warning for a clone
whose hooks are not switched on.

## Lessons Learned
See `j-retrospective.md`.
