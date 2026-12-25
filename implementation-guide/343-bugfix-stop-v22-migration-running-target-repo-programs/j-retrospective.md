# Stop v2.2 migration running target repo programs - Retrospective
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-25

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the backlog entry's three outcomes, with hooks and the fetch of a missing object added
- **Outcome**: the migration starts no program that the target repository names. The survey found one more command
  that can, `cwf-history-scrub`, and one setting, `CWF_SOURCE`. Both now say that the repository must be
  trusted; neither has a code fix.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 343` on 2026-12-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.5 | +0.4 |
| b Requirements | 0.15 | 0.3 | +0.15 |
| c Design | 0.25 | 1.5 | +1.25 |
| d Implementation plan | 0.15 | 0.4 | +0.25 |
| e Testing plan | 0.05 | 0.0 | -0.05 |
| f Implementation | 0.3 | 0.3 | 0 |
| g Testing | 0.15 | 0.3 | +0.15 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.15 | open when measured | – |
| Unattributed | – | 0.0 | – |
| Total | 1.3 | 3.3 without j | – |

- **Variance**: design took six times its estimate. The entry's outcome could not be met by overriding settings
  on one call, and each alternative had to be tried against real repositories. Three rounds followed, one
  of them partial because a reviewer stalled.

### Scope Changes
- **Additions**:
  - Hooks count as a program the target names, by the owner's decision.
  - The fetch of a missing object. It runs programs through several settings and reaches more calls than the
    status, so closing it also meant deciding what an unreadable object does: it ends the run.
  - Every file's content is compared with HEAD, because the filters no longer run.
- **Removals**: none
- **Impact**: 265 production edit-lines against 210 expected.

### Quality Metrics
- **Test Coverage**: each route the design lists has a marker test, shown to fire on the old code except for
  hooks, which no call started. Not tested: an older git, and macOS.
- **Defect Rate**: none of the findings from f- on was above minor
- **Performance**: not a requirement

### Code review
- **Waivers**: none.
- **Agent closes**: three. Each phase's last fixes were in the window of the next phase's round:
  - b-, 8 fixes, 2 of them security findings, reviewed in c-.
  - c-, 15 fixes, 2 of them security findings, reviewed in d-.
  - f-, 9 fixes, reviewed in g-. One finding was declined, a minor one on reading each file twice; the reason
    is in its report.
- c-'s second round is partial: one reviewer gave no report. The third round covered that work.
- g- ended on a round with no findings, so no code change is unreviewed.

### Overrides
none

## What Went Well
- Removing the exposure, with a config of our own, closed routes that nobody had to list, such as new ones
  in a later git.
- Running the finished tests on the old code showed that each marker can fire, and taking each environment
  guard out in turn did the same for the two that the old code could not show.

## What Could Be Improved
- The private directory's variables were first set for the whole process, which made the project-config lookup
  answer for the target. Review found it before any code was written.
- The code was written before its tests, against the plan.
- Two planned cases were missing until g- compared the plan with the tests, and one assertion was loosened
  while the first was added.
- Scratch scripts cost time: a marker that read its input hung the old code, a clean-up loop never ended,
  and one failed to compile just before a full test run, which then tested the unfixed code.
- Resuming a stalled reviewer damaged the launch ledger (see Future Work).

## Key Learnings
### Technical Insights
- Git settings cannot be overridden safely one by one when the target chooses the names (a filter's name, a
  submodule's config). A private git directory leaves its config out.
- `git status` runs git again inside each submodule, under that submodule's config.
- In a partial clone any read of an object can start a fetch, so `cat-file` is not a harmless call.
- With filters off, `git status` hides a line-ending conversion, so a check that refuses must compare the bytes.

### Process Learnings
- "Nothing happened" proves little alone: also assert how the run ended, and show that the event can happen.
- Before closing g-, go through the plan's cases one by one against the tests.
- Start a new reviewer instead of resuming a stopped one.

### Risk Mitigation Strategies
- The two high risks were an unlisted route and a weaker dirty check. The first was met by the private config,
  the second by leaving the existing tests unchanged and adding a case for each state.

## Recommendations
### Process Improvements
None beyond the learnings above.

### Tool and Technique Recommendations
- A private git directory for any later command that must read a repository it does not trust. `own_git_dir` has
  one user; move it to a shared module when there is a second.

### Future Work
In the backlog:
- "Resuming a stopped reviewer makes the whole launch ledger unreadable", found in d-.
- "README and INSTALL ask for Git 1.7+, which is older than CwF can run on", found in c-.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-25
**Sign-off**: the maintainer, by the fast-forward of `main`

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `bugfix/343-stop-v22-migration-running-target-repo-programs-checkpoints`
- Review reports: `plan-reviews/` and `changeset-reviews/` in this directory
