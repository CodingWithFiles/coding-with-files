# validation and remaining walker sites - Retrospective
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-01
- **Review Anchor**: 5037658d848543628dd6d803f1eb60c0e8552755

## Executive Summary
- **Duration**: 1.1 active hours against 2.8 estimated.
- **Scope**: as planned. Seven walker sites plus the PerlConventions guard row. The
  review round added two TaskPath helpers (`unreadable_detail`, `list_files`).
- **Outcome**: success. Both validators now walk the tree through the walker. An
  unreadable directory is reported once (by Workflow), every name is clamped, and the
  `-d` pre-gates now tell EACCES from ENOENT. Valid-tree output is unchanged (parent
  AC10), and `validate` runs about 12% faster.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289.4` on 2026-10-01 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | −0.1 |
| b Requirements | 0.2 | 0.1 | −0.1 |
| c Design | 0.2 | 0.2 | 0.0 |
| d Implementation plan | 0.2 | 0.1 | −0.1 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 1.5 | 0.6 | −0.9 |
| g Testing | 0.3 | 0.1 | −0.2 |
| h Rollout | n/a | n/a | – |
| i Maintenance | n/a | n/a | – |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.8 | 1.1 | −1.7 |

- **Variance**: under by about 60%, as 289.3 was (2.3 estimated, 1.4 measured). Two
  things kept it short. The design was already settled in the parent (D10–D12), and
  each step's guard tests were captured before its change, so no step needed rework.
  Scaling 289.3's figure by the number of sites overestimated the work, because each
  site was small.

### Scope Changes
- **Additions**:
  - `unreadable_detail` and `list_files` in `CWF::TaskPath`, from the f- review: one
    parser for the unreadable croak instead of three regexes, and no hand-copied
    `read_task_level` contract.
  - A symlinked-root count test: Step 3 had passed the resolved root, and the review
    caught it.
- **Removals**: none. b-'s open owner decision (the BACKLOG title character set)
  was not folded into this task. The owner resolved it as a separate BACKLOG entry,
  "One heading and field-line character rule, bidi controls included" (`6cb19254`).
- **Impact**: none on the timeline; the additions shrank the code.

### Quality Metrics
- **Test Coverage**: every AC (AC1–AC11) and every design-added case has a named,
  passing test; 303 tests across the twelve touched files, none skipped. Full suite:
  146 files, 2952 tests, all passing.
- **Defect Rate**: one defect, found in review before testing (the symlinked-root
  count). None found in g-.
- **Performance**: status within +3% (noise); `validate` 4.988 s against 5.663 s.

## What Went Well
- **Guards before change.** The golden `validate --verbose` output over six fixture
  trees caught each step's drift at once, including one unrelated cause: a dirty
  hashed file in the copied `.cwf/`.
- **Most review findings were taken.** The five-lens round produced two new shared
  helpers rather than more local code. Two findings were rejected, each with its
  reason recorded.
- **One walk in Workflow** both removed the duplicate unreadable report and made
  `validate` faster.

## What Could Be Improved
- **The test plan assumed the wrong order for TC-19.** It expected
  `cwf-checkpoint-commit` to read the phase files first, but task resolution already
  refuses an unreadable task directory before then. TC-19 became a guard. Reading the
  resolution path at e- would have caught this.
- **TC-7c was labelled fail-first but passed before the fix.** The g- review caught
  it and it was relabelled a guard. A fail-first label should be checked against the
  red run recorded in f-, not taken from e-.
- **The NFR1 opendir counter counted attempts, not successful opens**, so a probe
  that failed still counted. A count meant to assert "no extra directory reads" should
  count successful opens.

## Key Learnings
### Technical Insights
- When a site resolves a root and then checks it, it must pass the **configured** root
  on. Passing the resolved real path silently defeats `task-dir-symlink` detection.
- Carp's `at X line N.` suffix can follow a path that contains whitespace, so it must
  be stripped from the last occurrence, greedily. A per-site regex got this wrong in
  three places.
- A one-level listing that has to tell absent from unreadable belongs in TaskPath. The
  new PerlConventions row 8 now enforces that.

### Process Learnings
- Two subtasks in a row came in near 40% of their estimate. When the design is
  inherited and settled, smaller estimates are justified.
- Stashing a change to get a red run reset a recorded mode (0500 to 0700). Restore
  the mode after each stash pop.

### Risk Mitigation Strategies
- Both high risks (output drift, a lost Consistency check) were covered by the golden
  output plus parent AC10. TC-20/21 were rewritten and the reason recorded.

## Recommendations
### Process Improvements
- At e-, when planning a fail-first case, trace the call path to the point it targets
  and confirm nothing earlier refuses first.

### Tool and Technique Recommendations
- The `CWFTest::ValidateTree` golden-tree pattern is reusable for any change to
  validator output.

### Future Work
- The heading/field-line character rule: BACKLOG entry `6cb19254` (already recorded).
- Parent 289: f-, g-, j- once this subtask is merged back.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-01
**Sign-off**: CwF maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch for 289.4 (created at squash).
- Review reports: `changeset-reviews/implementation-exec/159e05dcd098-1790873069/`,
  `changeset-reviews/testing-exec/6bff8c26e6e6-1790873676/`.
