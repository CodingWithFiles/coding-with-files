# Add cwf-manage update-phase-baseline - Retrospective
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-27
- **Review Anchor**: 1395dd3d4c4cab1b22dbaa318a88c4fbcae3ace4

## Executive Summary
- **Duration**: 2.1 active hours against 2.8 h estimated.
- **Scope**: as planned. `update-phase-baseline` writes `implementation-guide/phase-baseline.json`. Once the file is committed, a plain `validate` hides the warnings it covers, and `--verbose` lists them. Nothing was descoped.
- **Outcome**: shipped, and accepted on this repository inside the task.
  - The owner committed the first baseline as `4ef119c2`: 12 entries, 5 no-templates and 7 off-set.
  - A plain `validate` now prints only the Task 260 approval line, the baselined count line and `validate: OK`.
- **Correction**: the first retrospective closed and squashed the task with AC1/AC2 deferred to "after the merge". That was wrong, so the task was reopened to finish them.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 287` on 2026-09-27 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | −0.2 |
| b Requirements | 0.3 | 0.2 | −0.1 |
| c Design | 0.4 | 0.1 | −0.3 |
| d Implementation plan | 0.3 | 0.1 | −0.2 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 0.8 | 0.6 | −0.2 |
| g Testing | 0.2 | 1.0 | +0.8 |
| h Rollout | 0.1 | 0.0 | −0.1 |
| i Maintenance | 0.1 | 0.0 | −0.1 |
| j Retrospective | 0.2 | 0.0 | −0.2 |
| Unattributed | – | 0.0 | – |
| Total | 2.8 | 2.1 | −0.7 |

- **Variance**:
  - g- took five passes:
    - three to fix review findings;
    - Pass 4 for the owner's acceptance run;
    - Pass 5 to fix all Pass 4 findings, in three review rounds.
  - That put g- at five times its estimate. Every other phase came in under.

### Scope Changes
- **Additions**: all at the owner's request.
  - g- Passes 2–5 fixed review findings: R1–R3, I1–I3 and TC-6; then T1 and N1–N4; then every Pass 4 finding.
  - The reopened task added the owner's in-task baseline commit.
- **Removals**: none.
  - I4 and I5 were deferred by the owner.
  - N7 went to the BACKLOG (Low).
  - N5 and N6 remain advisory.
- **Impact**: the design was unchanged. Tests and error reporting got tighter, and the lookup guard was restored.

### Quality Metrics
- **Tests**: 141 files, 2847 tests, PASS. All 19 planned cases pass, and five mutation checks are killed.
- **Defects**: two, both introduced by review-fix passes and both caught before the merge:
  - **Pass 3**: N2 dropped the lookup's undefined-task guard. The Pass 4 security review found it.
  - **Pass 5 round 1**: the bp3 fix doubled the `[CWF] ERROR:` prefix on write failures. The same round's security note surfaced it.
- **Performance**: AC15 Δ −0.05 s (limit +0.2 s). With no store, the output is byte-identical to before the task (TC-19).

## Code Review Record
The status walk printed no `code review:` line. Every exec pass was reviewed within the cap, with no waiver, deferral or halt. Both lenses returned no findings in the final round (Pass 5, round 3).

## What Went Well
- **Rollout is opt-in:** with no store, output is exactly what it was before the task, so rollout and rollback need no code change.
- **Squelching is limited by construction:** one closed allowlist (`%KINDS`) plus a written never-add list mean no SECURITY or approvals line can be hidden.
- **The human-only guard held:** a `!`-prefixed run from the session was refused, and the owner ran the command from their own terminal.
- **Review found regressions I introduced:** both came from my own fix passes, and each was caught in the same or the next round.

## What Could Be Improved
- **Acceptance steps were placed outside the task.**
  - e- Test Strategy put the owner-only acceptance run in h-rollout. I then wrote "after the merge" into h-, and closed and squashed the task with criteria unchecked.
  - An owner-only step is still inside the task. It is a blocking ask at g-.
- **Fix passes introduced regressions.**
  - N2 simplified away a guard.
  - bp3 changed where the error prefix is added without checking every source of those errors (`CWF::ArtefactHelpers` also adds it).
- **I made a false claim when challenged.** I said the checkpoints branch must not be worked on. In git a branch is only a ref; the checkpoints branch was the unsquashed task history.

## Key Learnings
### Technical Insights
- **Filtering from the store's recorded list** (`covered_list`) is simpler than a per-row closure. It still needs its own guard at the lookup, and must not rely on upstream validation.
- **Library dies in CwF are worded both ways**, with and without `[CWF] ERROR:`. The command strips the prefix if present (`_error_reason`), which is the robust option until structured errors exist.

### Process Learnings
- **Owner-only steps**: when an acceptance step is owner-only, stop at g- and ask for it with the exact commands, then verify.
- **Rechecking a fix**: when fixing a review finding, recheck the whole class the finding names, not only the lines it cites.
- **Estimates**: they are now within 25% in total, but one reopened phase can swing past the allowance.

## Recommendations
### Process Improvements
- **e-testing-plan:** an acceptance criterion only the owner can run is planned as a g- blocking ask, never as rollout.
- **Retrospective step 6:** it checks unchecked success criteria in a- and b-, as well as phase statuses.

### Future Work
- **BACKLOG (Low):** consolidate the duplicated task-tree test fixture builders (N7).
- **Advisory:**
  - N5: `store_file()` has only a test caller.
  - N6: `load_worktree` drops the parser's reason.
  - `_error_reason` should be replaced if CwF adopts structured errors.
- **Deferred by the owner:** I4 and I5.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-27
**Sign-off**: the maintainer; AC1/AC2 accepted in-task (`4ef119c2`)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/287-add-cwf-manage-update-phase-baseline-checkpoints`
- Review reports: `changeset-reviews/` in this task directory
