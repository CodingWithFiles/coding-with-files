# Mechanical v2.2 pass over the phase files - Retrospective
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-26
- **Review Anchor**: 357e1b9f9817fe6b1fb0edf333a619fe1745b169

## Executive Summary
- **Duration**: 4.3 active hours against 6.5 estimated.
- **Scope**: as planned. The shipped migration ran once over `implementation-guide/`, and
  every task directory still below v2.2 is listed for 303.4.
- **Outcome**: 196 of the 274 v2.1 trees outside the held-back set are at v2.2
  (`63d363f8`). 78 trees are blocked by open closure refusals; they, `1-chore-rollup`
  (held back) and the 27 v2.0 directories are in `open-task-dirs.md` (122 rows, 204
  items). No CwF code changed.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.3` on 2026-10-26 (advisory; see `.cwf/docs/glossary.md#active-hours`); j- was still open

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.5 | +0.25 |
| b Requirements | 0.5 | 0.1 | −0.4 |
| c Design | n/a | – | – |
| d Implementation plan | 0.75 | 1.3 | +0.55 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 3 | 0.6 | −2.4 |
| g Testing | 1 | 0.0 | −1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 | −0.5 |
| Unattributed | – | 1.7 | – |
| Total | 6.5 | 4.3 | −2.2 |

- **Variance**: d- took most of the time: eight review rounds, including the rewrite
  around a disposable clone. f- was far under because the scripts and the clone design
  were settled in d-; the migration itself is fast. The 1.7 unattributed hours are
  mostly d- and f- work between checkpoints, so the per-phase split is rough.

### Scope Changes
- **Additions**: the clone design (d- re-run at the owner's request): every write and
  commit happens in a scratch clone, and this repository moves only by
  `git merge --ff-only`.
- **Removals**: none. The 78 blocked trees were always 303.4's (b- FR2).
- **Impact**: the clone made the one exec failure free to recover from.

### Quality Metrics
- **Test Coverage**: every refusal cause has a failing fixture (19 runs); every AC has a
  recorded check (g- TC-1 to TC-8, NFR4, NFR5).
- **Defect Rate**: one defect in exec. The scratch scripts' slug pattern rejected a dot,
  so the gate refused the first `--write`. Fixed, re-proven, rerun from a fresh clone.
- **Performance**: n/a.

### Code review that did not happen
- **b- WAIVED, round `ce607ba69a4b-1792937869`**: the one finding (failing runs name
  their cause) was applied, restoring wording round 2 reviewed. Still looks right.
- **d- WAIVED, round `1b7b17acb0a6-1793011132`**: fixes were one gate refusal, one
  path check and wording. Superseded on the way: four re-reviews, a waiver of round
  `2679a51bcbf9-1793009032`, and one more re-review, all owner choices. The final
  waiver still looks right: f- and g- found no defect in the plan.
- **f- WAIVED, round `cfd9cb164442-1793019255`**: five output-only findings applied;
  two citation-form findings on d-/e- raised and left as is. Still looks right; the
  citations are correct, only their form differs.
- Three waivers in one subtask, all at the round limit. The d- count (eight rounds) is
  the signal, not the waivers.

## What Went Well
- The clone design: a failed run cost a deleted directory, not a repair of this
  repository.
- Proving each scratch script with failing fixtures before use; the gate caught the
  slug defect before anything was committed.
- Four commits by kind (records, migration output, FR2 list, subtask files), each
  revertible on its own.

## What Could Be Improved
- d- took eight rounds. Many findings were applied without weighing whether the fix
  was worth its cost; the owner's useful > correct > simple > efficient model, now a
  backlog item, addresses that.
- The fixtures did not include a real slug with a dot, although such slugs exist. A
  census of the actual slugs would have caught it in Step 1.
- e-'s Review Anchor still reads `da8cafed`, from before the d- rewrite.

## Key Learnings
### Technical Insights
- The migration exits 0 when a tree has open closure items, so a gate must read the
  per-tree reasons, not the exit status.
- Records carry no line numbers, so the FR2 list names phase files only.

### Process Learnings
- Fixtures drawn from the real data beat invented ones for pattern checks.
- A plan phase that keeps reopening is cheaper to stop and weigh than to re-review.

### Risk Mitigation Strategies
- Report mode before writing, the gate before staging, and the clone before
  fast-forwarding: each stage could fail without touching this repository.

## Recommendations
### Process Improvements
- Weigh each review finding against the objectives model before applying it (backlog
  item "objectives and their tradeoffs" model).
- Derive pattern fixtures from a census of the real inputs.

### Tool and Technique Recommendations
- The disposable-clone pattern suits any bulk rewrite of tracked files.

### Future Work
- 303.4: the hand fixes for the 78 closure-blocked trees, `1-chore-rollup` and the
  v2.0 directories, from `open-task-dirs.md`.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-26
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files in this directory; preserved review rounds under `changeset-reviews/`
  and the plan-review directories
- Commits: judgement `e012890a`, mechanical `63d363f8`, FR2 list `71e9886d` and
  `0ad3194b`
- FR2 list: `../open-task-dirs.md`
