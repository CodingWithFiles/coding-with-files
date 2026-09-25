# git hook dispatcher - Retrospective
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-25
- **Review Anchor**: 81fbd9ba39cc74c50837563ff228c1a670ea3cd8

## Executive Summary
- **Duration**: 1.4 active hours against 3 h estimated.
- **Scope**: as planned: a dispatcher that runs `.githooks/<hook>.d/NN-*` parts,
  committed stubs, a `hooks-dispatch` install strategy, and a `validate` check on CwF's
  stubs and parts. Exec added the `.cwf-moved` rename, two more excluded hooks, a
  narrower A3, and a shared `CWF::GitHooks` module.
- **Outcome**: done. 283.2 can ship its stack-rule part as `1N-cwf-*`. This repo's
  `core.hooksPath` is already `.githooks`.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 283.1` on 2026-09-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | −0.1 |
| b Requirements | 0.1 | 0.1 | 0 |
| c Design | 0.1 | 0.1 | 0 |
| d Implementation plan | 0.1 | 0.1 | 0 |
| e Testing plan | 0.1 | 0.0 | −0.1 |
| f Implementation | 1.5 | 0.8 | −0.7 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | 0.1 | 0.0 | −0.1 |
| i Maintenance | 0.1 | 0.0 | −0.1 |
| j Retrospective | 0.25 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 3 | 1.4 (includes an open phase) | −1.6 |

- **Variance**: f and g account for all of it. The measure does not count review
  agents' own run time or human waits, and f ran two five-lens rounds. Read the
  figures as a floor.

### Scope Changes
- **Additions**:
  - `CWF::GitHooks`: the dispatcher, the install and `validate` must agree on hook
    names, part names, template paths and the hooks path, so those facts live in one
    module.
  - `<hook>.cwf-moved` rename (review): a delete lost a project's hook if `.githooks/`
    was never committed.
  - An unreadable directory fails the step. Before, it read as empty, which could
    prune CwF's parts or give a clean `validate`.
  - No agent Bash grant for the dispatcher.
- **Removals**:
  - The `/bin/sh` fallback; `execvp` already does it (g-).
  - A3's blanket `GIT_CONFIG_*` skip, narrowed to an override that changes
    `core.hooksPath` (g-).
- **Impact**: a wider f-diff and a second review round. There was no schedule effect.

### Quality Metrics
- **Test Coverage**: every acceptance case maps to a TC, plus six review-added TCs.
  `prove -r t/`: 123 files, 2618 tests. The one failure predates the task
  (`t/backlog-roundtrip-live.t`).
- **Defect Rate**: three found in g-, all fixed there. The environment skip would have
  stopped every agent-run install.
- **Performance**: not measured, per plan.

## What Went Well
- **E5 on the real repository** found the environment-skip defect. Unit tests could
  not: `isolate_git` deletes every `GIT_*` variable, the harness's included.
- **Re-running fail-first in g-** found dead code (TC-D11 green without the fallback).
  It also found a test that passed on the old code for the wrong reason.
- **The shared module** kept three consumers from drifting on one rule: which hooks
  are dispatched.

## What Could Be Improved
- **f- could not record fail-first cleanly**, so g- re-established it from a scratch
  copy. Recording each red run as its case is written avoids that second pass.
- **A hashed file edited after hashing** cost a `t/cwf-manage-fix-security.t` failure.
  Refresh hashes last, after the final edit.
- **`script-hashes.json`'s working mode** was set to 0400 by mistake. Its working mode
  is 0600, and it has no recorded mode.

## Key Learnings
### Technical Insights
- Claude Code sets `GIT_CONFIG_COUNT/KEY_n` (`safe.directory`) and
  `GIT_CONFIG_PARAMETERS` in every session. A rule keyed on whether those variables
  are present misfires on every agent run. Compare the values they produce instead.
- Perl's `exec` is `execvp`, which runs an ENOEXEC file with `/bin/sh`, as git does. It
  searches `PATH` only when the name has no `/`.
- `realpath` accepts a missing last path component. An "unresolvable path" test needs
  two missing levels.
- `reference-transaction` stops firing for a received push once `core.hooksPath` moves
  (measured). Excluding `pre-auto-gc` follows by the same reasoning, unmeasured.

### Process Learnings
- A fail-first case must assert the property the fix changes. The equal-override case
  matched `/overrid/` on both old and new code until it was tightened.
- The sandbox mounts `/dev/null` at `.git/config.lock`, so a git config write needs an
  unsandboxed run through the permission gate. The helper failed closed, as designed.

### Risk Mitigation Strategies
- Renaming instead of deleting moved hooks makes the install reversible by hand.
- Saving `cwf.previousHooksPath` gives a one-command rollback per project.

## Recommendations
### Process Improvements
- Run an exec phase's manual end-to-end check inside the agent environment, not only
  in hermetic tests, when the code reads process environment.

### Tool and Technique Recommendations
- None new.

### Future Work
Owner decisions, open and not filed as BACKLOG entries (deciding them is the owner's):
1. Should the stub call the dispatcher by an absolute path fixed at install? That stops
   a checked-out branch substituting its own dispatcher, but breaks moved clones and
   extra worktrees.
2. Block writes to `.githooks` in CwF's managed sandbox (the sandboxing feature)?
3. A glossary entry for hook, part and slot.
4. A session-start warning for a clone whose `core.hooksPath` is not switched on.
5. Confirm FR2's change for manager-owned projects: the manager calls the dispatcher.

Next in 283: 283.2, the stack rule as the first CwF part.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-25
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints: `feature/283.1-git-hook-dispatcher-checkpoints`
- Reviews: `changeset-reviews/implementation-exec/`, `changeset-reviews/testing-exec/`
- Install and removal: `INSTALL.md` § "4. Git hooks"
