# Upgrade CwF in place and migrate task docs to v2.2 - Retrospective
**Task**: 303 (feature)

## Task Reference
- **Tracker ID**: internal-303
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-05
- **Review Anchor**: 669804802637800d36daa5d34b13152faeb1e995

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as requested. The mechanical migration (303.3) ran first, then the hand fixes
  (303.4). Three defects the run exposed each got their own subtask: 303.1 (with
  303.1.1–303.1.4), 303.2 and 303.5.
- **Outcome**: every phase file reads v2.2 (300 top-level, 27 subtasks, 0 not v2.2);
  validate OK; `prove -rQ t/` 3562 tests PASS.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303` on 2026-11-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.1 | -0.4 |
| b Requirements | 1 | 1.8 | +0.8 |
| c Design | 2 | 2.2 | +0.2 |
| d Implementation plan | 2 | 0.9 | -1.1 |
| e Testing plan | 1 | 0.0 | -1.0 |
| f Implementation | 8 | 2.6 | -5.4 |
| g Testing | 2 | 0.7 | -1.3 |
| h Rollout | 0.5 | 0.0 | -0.5 |
| i Maintenance | 0.5 | 0.0 | -0.5 |
| j Retrospective | 1 | 0.0 (open) | – |
| Unattributed | – | 27.6 | – |
| Total | 18.5 | 35.9 | +17.4 |

- **Variance**: about twice the estimate. Most of the work, and nearly all of the
  unattributed 27.6 h, sits in the subtasks: three defect subtasks were not in the plan,
  and 303.1 alone split into four more.

### Scope Changes
- **Additions**:
  - 303.1–303.1.4: the review-block write double-encoded UTF-8, which led to routing all
    IO through `CWF::IO`. Found by the first writes.
  - 303.2: stop and wait when an owner question times out (a timed-out question was
    treated as consent).
  - 303.5: the closure gate judged every round chain, so 303 g- read `end-ambiguous`
    after two clean rounds.
  - f- Pass 2: a waived migration write needs the owner at a terminal (NFR4 fail).
- **Removals**: the first 303.3 (an old install upgraded in scratch) was deleted when the
  owner clarified the request (2026-10-25).
- **Impact**: about twice the time; each defect is now fixed in code, not worked around.

### Quality Metrics
- **Test Coverage**: every e- case passed (g-); suite grew to 3562 tests.
- **Defect Rate**: the defects above, all found before merge. One permission drift
  (`security-review-changeset` 0700 over 0500) before 303 g-, clamped, cause unknown.

## Code review that did not happen
The status walk's owner records for 303:
- **b-**: RE-REVIEW of round `2cf286aebc76-1792921432`; superseded: two waivers (one of
  round `83da06ccc59c-1792605066`) and five re-reviews. A later round reviewed it.
- **c-**: WAIVED round `7d85c02515cd-1792927934`: "three narrow fixes applied as the
  reviewers worded them; security, misalignment and best-practice clean". Superseded:
  a waiver of `590b88f5c62e-1792844077` and eight re-reviews. The judgement still holds.
- **d-**: WAIVED round `9ec9cf63b536-1792933501`, same reason, with improvements in
  place of misalignment. Superseded: a waiver of `569428708106-1792847081` and four
  re-reviews. Still holds.
- **f-**: WAIVED round `b4f029bed605-1793473847`: "round 7 fixes are test harness,
  docs and two small refactors; security clean". Superseded: a waiver of
  `abe305a38b5f-1793393288` and five re-reviews. Still holds; g- passed on that code.
- **g-**: WAIVED round `46182627866a-1793479974`: "end-ambiguous bug; both g- Pass 2
  rounds clean". This is the waiver 303.5 made usable. Still holds.

Subtask waivers are reported in each subtask's own j-. Owner waivers are now routine:
every planning phase here needed rounds beyond the cap. The re-review history (BACKLOG
memory: re-reviews past my waive advice are deliberate) is the data for that question.

## What Went Well
- Running the migration here first found real defects before other installs hit them.
  That was the goal.
- Fixing each defect in its own subtask kept the migration's history readable.
- The owner's backup and the dry run before every write meant no phase file was lost.

## What Could Be Improved
- The estimate had no allowance for defects found on first use of new tooling.
- Review rounds over the cap were the norm in b–d: many re-reviews per phase.
- Diagnosis of 303 g-'s `end-ambiguous` took a subtask; the gate's refusal named the
  symptom, not the cause.

## Key Learnings
### Technical Insights
- The closure gate should judge only the latest round chain (303.5); older chains are
  history, not evidence.
- In a linked worktree, `security-review-changeset` reads the main checkout's task
  directory (BACKLOG).

### Process Learnings
- A first run of a migration on real history is a discovery task: estimate it as one.
- A timed-out owner question is not an answer (303.2, now a rule).

## Recommendations
### Future Work
- BACKLOG "Latest-chain forward walk drops an over-cap waiver after a self-loop or
  revert round".
- BACKLOG "security-review-changeset reads the main checkout's task directory from a
  linked worktree".
- No new items.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-05
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/303-upgrade-cwf-in-place-and-migrate-task-docs-to-v22-checkpoints`
- Hand changes: `hand-changes.md`; gap review: `gap-review-2026-10-20.md`
