# Settle phase vs workflow step terminology - Retrospective
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-13
- **Review Anchor**: 39850beed21f0c15750954d7f401aa13881c994a

## Executive Summary
- **Duration**: 3.0 active hours against 11 estimated.
- **Scope**: as planned. "Phase" is the term in the glossary, docs, skills, code and the
  five public surfaces. The old names (`--wf-step`, `--current-step`, `wf_step_config`,
  `workflow_step`, the `workflow-steps/` path) still work: each old flag warns and maps
  to its new name, and the old path is a validated link.
- **Outcome**: done. The suite passes (175 files, 3638 tests) and validate is OK. Both
  exec phases went over the review cap and the owner waived them (below).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 306` on 2026-11-13 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 1 | 0.6 | −0.4 |
| c Design | n/a | – | – |
| d Implementation plan | 1.5 | 0.3 | −1.2 |
| e Testing plan | 1 | 0.0 | −1.0 |
| f Implementation | 5 | 1.8 | −3.2 |
| g Testing | 1.5 | 0.2 | −1.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 11 | 3.0 | −8.0 |

- **Variance**: the work took about a quarter of the estimate. The estimate was sized
  by the number of files touched (≈80 files of prose, ≈360 identifier lines), but most
  of those edits were mechanical and quick. Most of the elapsed time went on review
  rounds and owner decisions. This measure counts those as owner time, not active
  time.

### Scope Changes
- **Additions**:
  - Every helper that needs the list of review tokens now gets it from one function,
    `CWF::TaskLayout::review_tokens`. This came out of the f- fix-review.
  - `workflow-manager control` now refuses to run when it cannot read the phase set,
    and the old `--phase` flag of `review-report-preserve` is now refused and tested.
  - g- TC-13 found `%KNOWN_PHASES`, a hand-written copy of the phase list. The owner
    decided to keep it hard-coded as a second FR13 exception, with a test that fails
    if it drifts from the derived list. A version that derived the list was reviewed
    and then reverted (two low-severity security findings).
- **Removals**: none.
- **Impact**: the f- fix rounds roughly doubled the changeset. That growth is what
  pushed both exec phases over the cap.

### Quality Metrics
- **Test Coverage**: every TC in e- maps to at least one assertion; none is skipped.
- **Defect Rate**: no failures in the suite. TC-13 found two things the plan had not
  classified: four test names still using the old words, and `%KNOWN_PHASES`. Both
  were resolved inside the task.
- **Performance**: no performance requirement (NFR1: none).

## Code review that did not happen
- **b- AGENT-CLOSED** (round a0a4e65b9421-1794497615): I closed the phase at its round
  limit with 5 fixes applied and not re-reviewed in b-. d-'s review rounds read the
  requirements those fixes changed. **RE-REVIEW** of round dc80689ff5b6-1794488491:
  the owner chose to have that round reviewed again. It shows as `partial` and was
  superseded by the later terminal rounds.
- **d- AGENT-CLOSED** (round e162eba901c1-1794499946): I closed the phase with 5 fixes
  not re-reviewed in d-, one of them a security finding (security-1). f-'s changeset
  review covered the code they produced, but f- was then waived over the cap (next
  item). So the d- security fix was reviewed only through the f- split reviews and the
  owner-requested fix-review, not by a full f- round.
- **f- WAIVED**. Window: `39850bee… phase f production 2789 cap 2000 files 133`, ending
  at `8e33b71a`. Reason recorded: record-absent. The changeset was over the cap. At the
  owner's request it was reviewed in pieces (14e517dd, 23d7ec34), the findings were
  fixed, and then the owner waived the window. Round aa7a2dcf6634 shows
  `unverified (record-absent)`, so the walk counts that round's code as unreviewed;
  the split reviews are the evidence that a review did happen. The judgement still
  looks right: every split-review finding was fixed or explicitly skipped by the owner.
- **g- WAIVED**. Window: `39850bee… phase g production 2810 cap 2000 files 153`, ending
  at `0d470673`. The window re-spans f-, because the f- checkpoint copied f-'s Review
  Anchor into g-. Only g-'s own delta was reviewed, by the security and best-practice
  lenses. The final 7-line revert in `PlanningGuard.pm` was not re-reviewed. It removes
  code rather than adding it, so the risk is low.
- **Pattern**: both exec phases were waived for the same reason, an anchor that did not
  advance. The cap itself was respected: the changesets really were over 2000 lines.
  The waivers are the visible cost of the inherited-anchor bug, which is now in the
  backlog. The j- checkpoint inherited the same anchor `39850be` again.

## What Went Well
- The compatibility shims (one shared `resolve_renamed_flag` helper and the link check
  in validate) kept the rename invisible to existing callers. The tests check that the
  old and new names give the same exit code, stdout and stderr, apart from the
  warning line.
- Reviewing in pieces (by commit) kept each over-cap round small enough to finish.
- The TC-13 census, classified per file, caught the leftovers that grep-based ACs miss.

## What Could Be Improved
- Each fix round grew the f- changeset further. A rename this wide should split the
  mechanical prose changes from the behaviour changes, so that each piece fits under
  the cap.
- I derived `%KNOWN_PHASES` without first checking where the derived list comes from:
  template directories that validate does not hash. Security review caught it; a
  minute's look beforehand would have saved the round.

## Key Learnings
### Technical Insights
- Text that reaches the agent should be built from hash-checked sources only. A list
  derived at run time from unhashed files lets someone who can write those files put
  words into the deny reason. Keeping a hard-coded copy and adding a drift test closes
  that gap.
- An allowlist of flag values that become path segments has to be exact-match. The
  prefix match in `phase_setting` was a real bug, found in fix-review.

### Process Learnings
- Active hours do not count review and owner-decision time, which is where most of
  this task went. Estimates based on file counts overstate a mechanical rename.
- Over-cap waivers became routine here only because of the anchor bug. They are not
  evidence that the cap is too low.

### Risk Mitigation Strategies
- Keeping the old names as warned aliases removed the risk of breaking sibling
  installs, which run v2.1 and v2.0.

## Recommendations
### Process Improvements
- Split wide renames by kind: prose in one phase or subtask, behaviour changes in
  another.

### Tool and Technique Recommendations
- After any rename, run a census that classifies each hit by file, as TC-13 did.

### Future Work
- "Over-cap waiver does not advance the next phase inherited review anchor" (backlog,
  added in g-).
- The FR12 entry: the time-boxed removal of the old aliases and links.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-13
**Sign-off**: The maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `plan-reviews/` and
  `changeset-reviews/`.
- Checkpoint history: `chore/306-settle-phase-vs-workflow-step-terminology-checkpoints`.
