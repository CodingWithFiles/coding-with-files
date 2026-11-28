# upgrade path fixes for the last 2.0 release - Retrospective
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-28
- **Review Anchor**: 537e0afd5d5e7f7aa5deb90582cd406f63575ef7

## Executive Summary
- **Duration**: see Time and Effort.
- **Scope**: as asked: three subtasks in the order 1 → 3 → 2 (runbook, `update`,
  migration), then the parent's b–g. In b–g the owner added an end-to-end rehearsal of
  the upgrade from two real start points.
- **Outcome**: success. The rehearsal found one more defect a v2.0.x adopter would hit:
  an old updater refuses over CwF's runtime files, and its printed `git stash` does not
  move them. The parent fixed it in `INSTALL.md` step 2, and Leg A then used the fix for
  real. Both legs reached `validate` passing at `c4c4f792`; the full suite passes.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 313` on 2026-11-28 (advisory; see `.cwf/docs/glossary.md#active-hours`). The figures are the parent's own phases. The estimate covered "the three subtasks", which have their own retrospectives.

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 1 | 0.3 | −0.7 |
| c Design | 1 | 0.3 | −0.7 |
| d Implementation plan | 0.5 | 0.2 | −0.3 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 3 | 0.3 | −2.7 |
| g Testing | 1 | 0.6 | −0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.2 (open) | −0.3 |
| Unattributed | – | 4.8 | – |
| Total | 8 | 6.6 | −1.4 |

- **Variance**: the per-phase figures are not comparable with the estimate. The
  estimate spanned the subtasks' work, and 4.8 h of this task's own time is
  unattributed. Most of that is the parent's review rounds and agent waiting between
  checkpoints, which the measure cannot pin to a phase. Every reviewed phase except g-
  ran to the three-round limit, so review dominated the parent's time, not execution.

### Scope Changes
- **Additions**:
  - The parent's b–g rehearsal (owner choice "Run b–g at parent level"): two legs,
    v2.0.308 → target and 687cfb17 → target.
  - `INSTALL.md` step 2's stash remedy for an older updater (f-, found by the dry runs).
- **Removals**: task 302 dropped from Leg A (owner decision, c-); v1.1.x start and the
  file-copy method recorded as not rehearsed (owner decision, b-).
- **Changed**: in g- the agent ran the installs and updates in its sandbox. The owner
  ran only the closure reason and `--write` (owner decision; departs from b- NFR4 and
  c- D6). The target rule's literal wording was superseded twice: by the owner's "last
  non-phase-file commit" (it replaces b- NFR5's "branch tip at end of g-") and by the
  `BACKLOG.md` exemption.
- **Impact**: the rehearsal cost a few hours of review and paid for itself with one
  real adopter defect.

### Quality Metrics
- **Test Coverage**: runbook steps 1–7 all ran in a leg except step 4 (named
  deviation). Every a- criterion has evidence; criterion 5's lens-detail half has suite
  evidence only.
- **Defect Rate**: one adopter-facing defect found and fixed (the step-2 stash
  remedy, and within it the lock-file pop failure). Three found and logged: the
  updater's bare `git stash` recipe, `task-stack list` outside a repository, and the
  migration's `git status` running programs from the target repo's config.
- **Performance**: n/a.

### Overrides
Code review that did not happen as a further round (Step 6a). Each is the round limit's
agent close, with every finding flagged `applied` and reviewed by the next phase:
- b- round `26290522558f-1795819220`: AGENT-CLOSED, 6 fixed unreviewed.
- c- round `3ffdd12a7888-1795820323`: AGENT-CLOSED, 8 fixed unreviewed; security
  misalignment-1, robustness-2, security-1.
- d- round `a62a8f9887a1-1795822564`: AGENT-CLOSED, 2 fixed unreviewed; security
  security-1.
- f- round `1d8349a33364-1795860233`: AGENT-CLOSED, 4 fixed unreviewed; security
  robustness-1, security-1. Its fixes are prose in f- Step 5 and one `INSTALL.md` word.
  g-'s round 1 reviewed them and found two record inaccuracies, fixed in g-.

g- closed clean in round 3. Owner decisions in g- are recorded there: the legs run by
the agent, the `BACKLOG.md` target exemption, and the accepted residual gap.

## What Went Well
- The dry runs paid off. A builder defect (dry-1), the stash gap (dry-3), the
  pathspec trap (dry-1) and the lock-file pop failure (dry-5) were all found and fixed
  before the legs, so the legs passed first time.
- Reviewers caught a real defect the dry runs missed: the update lock breaks
  `git stash pop`. It was reproduced before the fix.
- Asking "what does this check prove?" (the owner's question in g-) cut most of the
  owner's checklist with no loss of evidence about CwF's behaviour.

## What Could Be Improved
- The owner-line trust boundary grew round on round (refs, replace refs, hooks,
  fsmonitor, `/tasks`, process listings) across c-, d- and f-, and no reviewer asked
  whether the owner needed to run the code at all. f-'s dry runs had already shown the
  sandbox allowed it. The cheaper design was visible from f- on; it surfaced only when
  the owner asked.
- The reason recorded for that decision overstated it ("only guarded"), and g-'s
  review had to correct it. A recorded reason needs the same precision as code.
- A false alarm (an "empty" task stack) came from running a helper from the wrong
  directory. It cost an investigation and found a real, minor defect.

## Key Learnings
### Technical Insights
- `git stash push -u -- <path>` fails part-way (saves, then `fatal: pathspec`) when a
  named path is absent. `stash pop` will not restore an untracked file that has been
  recreated since. Exclude pathspecs are safe when nothing matches.
- A v2.0.x updater counts CwF's own untracked runtime files as dirt until its
  `.gitignore` lines exist, which only the update itself writes.
- `git status` can run programs from repository config and attributes (fsmonitor,
  clean filters, submodules). `-c core.hooksPath=/dev/null` covers none of them.

### Process Learnings
- Before hardening a check, ask what it proves that is not already proven. If its only
  job is to make running code outside the sandbox safe, first ask whether the code needs
  to run outside the sandbox.
- A rehearsal fixture built by hand needs a real digest wherever the closure gate
  compares one (dry-1).

### Risk Mitigation Strategies
- A fresh throwaway repo per dry run kept one run's state out of the next.
- Reproducing a reviewer's claimed defect before fixing it (dry-5) confirmed it and
  showed the fix worked (dry-6).

## Recommendations
### Process Improvements
- In a plan whose owner steps run outside the sandbox, the security lens should first
  ask whether those steps could run inside it.

### Tool and Technique Recommendations
- Keep `build-900.pl`'s approach (the test fixture helpers plus `compose_round` and
  `review_record_masked_hash`) for any future migration rehearsal.

### Future Work
Already in BACKLOG, filed during this task:
- "cwf-manage update's dirty-tree remedy leaves untracked files in place" (Low).
- "task-stack list outside a repository reports an empty stack" (Low).
- "The v2.2 migration's git status runs programs from the target repo's config" (Medium).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-28
**Sign-off**: the maintainer, with the agent

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files and review records under this directory; checkpoint commits on
  `bugfix/313-upgrade-path-fixes-for-the-last-20-release-checkpoints`.
- Rehearsal scratch (not kept): `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal/`.
