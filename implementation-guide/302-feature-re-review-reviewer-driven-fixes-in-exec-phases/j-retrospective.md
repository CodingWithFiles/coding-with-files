# Re-review reviewer-driven fixes in exec phases - Retrospective
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-13
- **Review Anchor**: b49d5e406fca5d332e966f633318801d00479c0d

## Executive Summary
- **Duration**: 2026-10-08 to 2026-10-13; see Time and Effort
- **Scope**: the explicit request (re-review reviewer-driven fixes in f-/g-), widened by the
  owner to d- (2026-10-08) and to the whole review-window build from Task 276; widened again
  at 302.6 to shared rounds for every reviewed phase in a new format, v2.2, with a migration
- **Outcome**: all seven success criteria met through 302.1–302.6; this repository still runs
  v2.1 until Task 303 migrates it

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302` on 2026-10-13 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 1 | 0.1 | -0.9 |
| b Requirements | 2 | 0.3 | -1.7 |
| c Design | 4 | 0.4 | -3.6 |
| d Implementation plan | 3 | 0.5 | -2.5 |
| e Testing plan | 2 | 0.0 | -2.0 |
| f Implementation | 16 | 0.1 | -15.9 |
| g Testing | 4 | 0.4 | -3.6 |
| h Rollout | 1 | 0.0 | -1.0 |
| i Maintenance | 0.5 | 0.0 | -0.5 |
| j Retrospective | 1 | 0.0 (open) | – |
| Unattributed | – | 21.0 | – |
| Total | 34.5 | 23.0 | -11.5 |

- **Variance**: the parent's phase figures are small because the work ran in the subtasks;
  their time lands in Unattributed here. The 34.5 h estimate predates two scope widenings and
  302.6 (estimated 15 h alone), so the total is under the estimate despite a larger scope. The
  cost driver was review rounds, not code: 302.5 d- took 21 rounds, 302.6 f- 10, 302.4 d-/f- 9
  each.

### Scope Changes
- **Additions**:
  - d- re-review (owner, 2026-10-08): d- is the last reviewed plan phase, so its post-review
    edits were otherwise never reviewed.
  - The whole review-window build from Task 276 `c-` (owner, 2026-10-08).
  - 302.6 re-scoped (owner, 2026-10-13): shared rounds for b/c/d/f/g in v2.2, a configurable
    round limit (default 3), and the v2.1 → v2.2 migration.
- **Removals**: Task 276 D5 (subtask end adoption) and D8 (manual attestation) stay in their
  deferred BACKLOG entry. Running the migration on this repository moved to Task 303.
- **Impact**: two formats live side by side until Task 303; the v2.1 path is deprecated.

### Quality Metrics
- **Test Coverage**: every FR traced to passing cases (g- TC-P.2); 164 files, 3441 tests PASS.
- **Defect Rate**: no code defect at parent level; the first g- run failed on permission drift
  from the fast-forward checkout, not on code.
- **Performance**: 302.6 NFR1 producer run 608 ms.

## Code review that did not happen
- **f- WAIVED** (window `dd97097…` phase f, 10,315 production lines over a 2,000 cap, 669
  files; status line ends `reason record-absent`). Reason recorded: integration only, no new
  code; every line was reviewed in the subtasks' terminal f-/g- rounds. Still right: f- adds no
  code, and each subtask's rounds are listed below. A parent integration phase will always
  breach the cap; that is expected, not a sign of oversized changesets.
- **g- RE-REVIEW** on round `984575fabcdd-1791919943`: the owner's answer at the third-round
  stop; round 3 was clean.
- **d- rounds `aff70a76…`, `4d27157f…`, `7c5e56b2…`, `a7c4be14…`: `unverified
  (record-absent)`**. These predate 302.2, which introduced round records; the reports are
  preserved but the rounds have no record to verify. Treat as unrecorded, not unreviewed.
- **Subtasks**, as the status walk reports them:
  - 302.1: every d-/f-/g- round `unverified (record-absent)`, for the same reason (before 302.2).
  - 302.2: f- WAIVED over cap (2,776 lines); two f- rounds `record-absent`; d- round
    `record-absent`; g- last round `flags: absent`.
  - 302.3: d- and g- last rounds `flags: absent`.
  - 302.4: d- last round `flags: absent`.
  - 302.5: d- WAIVED at round `e968fa54…` after 19 re-reviews; f- WAIVED at round
    `034f0e9d…`; g- RE-REVIEW at round `358a2884…`.
  - 302.6: d- WAIVED at round `09c64b57…` after 5 re-reviews.
  - `flags: absent` rounds predate 302.4's resolution records; each subtask's retrospective
    reported its own.

## What Went Well
- Building the feature in six subtasks let each one use the mechanism the previous one
  shipped: 302.4's closure refusal caught this task's own post-round edit (g- TC-P.1).
- The over-cap halt and owner routes worked as designed at parent level: halt recorded,
  owner waived, review window advanced.

## What Could Be Improved
- Review rounds dominated the cost; 302.5 d- needed 21. The v2.2 round limit addresses this
  for new tasks only.
- Scope widened twice after planning; each widening reopened earlier phases (a-, c-) as
  record amendments.
- A fast-forward checkout leaves hash-tracked files above their permission ceiling, and the
  sandbox cannot clamp `.claude/agents/`, so `prove` fails until the owner runs
  `fix-security`.

## Key Learnings
### Technical Insights
- Recording the reviewed end, not just the start, is what makes a fix round reviewable on
  its own: the window is "since what the last round read".
- A post-round edit to the wf file itself is content no reviewer saw; evidence of closure
  belongs in the commit, not in the file.

### Process Learnings
- Parent estimates should be re-baselined when the owner widens scope.
- A parent f- over the cap is normal; plan the waiver in d- (done here, d- Step 6).

### Risk Mitigation Strategies
- Keeping v2.1 rules unchanged for existing trees avoided a mid-task format switch.

## Recommendations
### Process Improvements
- After a fast-forward, run `cwf-manage validate` before `prove`.

### Tool and Technique Recommendations
- None new.

### Future Work
- **Task 303**: owner decides on the 78 held trees, then migrates this repository to v2.2.
- **v2.1 path removal**: when no supported install holds a v2.1 tree.
- Deferred entry "Adopt a subtask's review end, and record a manual attestation" (276 D5, D8).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-13
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Subtask squashes: 302.1 `8bdd9954`, 302.2 `ab9790ba`, 302.3 `4e10238b`, 302.4 `6331bc28`,
  302.5 `95bfa052`, 302.6 `43fcccdc`
- Phase checkpoints: `feature/302-re-review-reviewer-driven-fixes-in-exec-phases-checkpoints`
- Review reports: `changeset-reviews/` and each subtask's
