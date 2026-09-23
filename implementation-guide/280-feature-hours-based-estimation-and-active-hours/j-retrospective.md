# Hours-based estimation and active-hours measure - Retrospective
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-23
- **Review Anchor**: 1546964f266b81f13293d05d69bb02cef347b8dd

## Executive Summary
- **Duration**: see Time and Effort. The task measured 1.0 active hours, with no estimate
  to compare, because this task replaced the estimate field.
- **Scope**: widened from R6 as written (a complexity tier plus risk register instead of
  days) to an hours estimate per phase, compared with a measured actual. The measure is a
  new transcript-derived helper. It began as a chore and was restarted as a feature.
- **Outcome**: all five success criteria are met. Criterion 5, the R-list refresh, was
  done in this phase.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 280` on 2026-09-23 (advisory; see `.cwf/docs/glossary.md#active-hours`). Diagnostics: 28 files, 3919 entries, nothing skipped, mtime pre-filter on, j- open at the run.

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | – | 0.2 | – |
| b Requirements | – | 0.1 | – |
| c Design | – | 0.2 | – |
| d Implementation plan | – | 0.1 | – |
| e Testing plan | – | 0.0 | – |
| f Implementation | – | 0.3 | – |
| g Testing | – | 0.0 | – |
| h Rollout | – | 0.0 | – |
| i Maintenance | – | 0.0 | – |
| j Retrospective | – | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | – | 1.0 | – |

- **Variance**: none can be computed, because the plan predates the hours field: its
  Effort reads "n/a (the field this task replaces)". The actuals are the baseline for the
  next task.
- **Reading the figures**:
  - They are far below the calendar span, because human waits are excluded, as intended.
  - At f-, a structure-only check confirmed that the only long gaps follow turn ends.
  - a- carries the deleted `chore/280-…` branch's time. Its checkpoints are unreachable,
    so that time falls before the feature's first boundary (D-C).
  - The g- to i- rows read 0.0 because they were short phases, not because anything
    failed. Each closed within minutes of the one before.
  - Permission-prompt waits count as active: a known case the measure cannot see
    (glossary).

### Requirements vs design: a recorded disparity
The design departs from FR4 in two places. The owner chose the design both times, and
the requirements were not amended:
- **Other-branch time.** FR4 says time on other branches "does not" count. Design D-B
  reports other-branch time in the task window, from transcript files that also hold task
  activity, as **unattributed**. It sits beside the phases and is included in the total,
  not dropped. Owner, at f-: "this is the way".
- **Pre-first-boundary time.** FR4 AC3 expects activity before the first boundary to be
  reported as unattributed. Design D-C puts it in the first boundary's phase (a-), because
  planning work happens before the a- checkpoint by definition. The owner confirmed this
  at e- (`8a9ca582`), and TC-7 tests the design rule.

A reader checking the code against `b-requirements-plan.md` will find both mismatches.
`c-design-plan.md` and this section are the authority.

### Scope Changes
- **Additions**:
  - The per-phase hours estimate and the `cwf-active-hours` measure (owner widening at
    requirements).
  - `TaskState::baseline_get`.
  - The glossary carve-out to the standing rejection of transcript parsing, scoped to
    attribution and gates.
- **Removals**: none. Estimated rollout lines were out of scope from the start.
- **Impact**: the task grew from a template edit to a library, a helper and four test
  files. It stayed one task (D8).

### Quality Metrics
- **Tests**: 21 unit subtests and 9 helper subtests, plus additions to two existing files.
  The suite went from 115 files and 2404 tests to 117 and 2436, all green.
- **Defects**: the f- review round found real defects in same-phase work, all fixed:
  - a no-activity run printed `0.0` instead of `-`;
  - an odd entry from a sibling project could refuse the whole run;
  - the refusal rule covered exit 1 only;
  - a duplicate BACKLOG entry.
- **Performance**: 5.0 s wall for 26 files. NFR1 is a target, not a gate.

## Code review coverage
The status walk printed no `code review:` line, so nothing was waived, deferred or
halted. Two coverage gaps remain, both recorded in g-:
- **The fixes applied after f-'s review round are unreviewed.** They went into f-'s
  checkpoint, which became g-'s anchor, so no lens saw them. They are tested. The owner
  saw the gap before rollout and continued.
- **g-'s own round was thin.** It was launched before the g- results were written, so
  both lenses reviewed a template stub.

## What Went Well
- **The shape-check design.** Each used key is checked on each entry kind, and the run
  stops at the first failure. The rename, move and retype test matrix makes a format change
  a named refusal, never a silent miscount.
- **Pinning the rules** (D-A to D-E) at design. They made the fixtures concrete, and every
  AC maps to a subtest.
- **Owner decisions at the moment of ambiguity**: the pre-first-boundary rule and
  other-branch time. They were not resolved silently, and both are recorded.
- **The live run agreed with a structure-only cross-check** that never read content.

## What Could Be Improved
- **Review-fix placement.** Fixes applied after a review round, then committed in the
  same checkpoint, fall between rounds. Either commit them separately before the
  checkpoint, so the next round sees them, or run a supplementary round.
- **Launch order.** g-'s reviewers were launched before g- was written. Fill in the phase
  first, then review it.
- **Duplicate BACKLOG entry.** I added an entry without searching for the one the d-
  phase had created. Search by subject before adding.
- **One false claim.** I first said the post-review fixes were "covered by g-'s review",
  which was untrue and was corrected. Claims about review coverage need checking against
  the anchor.
- **Requirements drift.** When the owner chooses a design rule that contradicts an AC,
  amend the AC at the time, or record the disparity then, not at the retrospective.

## Key Learnings
### Technical Insights
- A JSON value decoded as a string is detected with the `B::SVp_POK` flag. Without it, a
  key retyped from string to number reads as unchanged.
- The validator's line-model rule accepts `split /^/`, which needs no exemption.
- `git log --all` author time survives amend and rebase. Unreachable checkpoints, from a
  deleted branch, silently move time into the next phase that is still reachable.

### Process Learnings
- **Estimation.** This task sets the baseline: about 1 active hour for a
  medium-complexity feature of this size, against calendar days.
- **Review-round boundaries** matter as much as the rounds themselves (see above).

### Risk Mitigation Strategies
- Risk 1, format change, is mitigated by the shape check. Risk 2, mis-attribution, is
  mitigated by D-A to D-C and their fixtures. Risk 3, the glossary rejection, is resolved
  by the scoped carve-out.

## Recommendations
### Process Improvements
- Commit review-round fixes before the phase checkpoint, or record them for a
  supplementary round.
- Record a design-versus-requirements disparity in the requirements file when the owner
  decides it.

### Tool and Technique Recommendations
- Run `cwf-active-hours` at each retrospective. The first real estimate-versus-actual
  comparison comes from the next task created with the new template.

### Future Work
- BACKLOG "Share the checkpoint commit subject between its writer and its two readers"
  (added at h-).
- BACKLOG "Move the three inline Baseline Commit parsers onto TaskState::baseline_get"
  (d-).
- Task 219 R5 is still open in part; see the R-list refresh below.

## Retrospective sub-step: Task 219 R-list refresh
Done in `BACKLOG.md`, in the entry "Task 219 cross-project friction remediation":
- **R4**: marked delivered by Task 228 (`b77a8c1b`).
- **R5**: checked against the tree, part by part, and left open:
  - runbook: partial (`INSTALL.md` covers update and the stuck-install recovery);
  - `.cwf/version` restage: **open** (`scripts/install.bash` clears the index, then writes
    the file unstaged);
  - lock before clean-tree: fixed;
  - sandbox-off doc: **open**;
  - perm drift: largely moot, because `cwf-manage update` clamps via
    `apply_exact_perms_or_die`.
- **R6**: marked delivered by this task.
- **Priority line**: now names R4 (Task 228) and R6 (Task 280).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-23
**Sign-off**: the maintainer, with the CwF agent

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/280-hours-based-estimation-and-active-hours-checkpoints`.
- Review reports: `changeset-reviews/` in this task directory.
