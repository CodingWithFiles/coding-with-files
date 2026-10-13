# Review coverage audit, terms and sweep - Retrospective
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-12
- **Review Anchor**: 4c508d6a1cb47bda69e24cbbf7bf9d002bb40731

## Executive Summary
- **Duration**: 3.8 active hours measured against 4.85 estimated; `d-` took 2.8 of them.
- **Scope**: as planned (parent FR11–FR15 for 302.5), plus subtask 302.6 split out at `d-`
  and two backlog chores.
- **Outcome**: the status walk audits review rounds, owner records and keepalive refs;
  `checkpoints-branch-manager` sweeps a finished task's refs and has a `sweep` repair; the
  glossary describes the review window as built. Suite green (161 files, 3396 tests).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 302.5` on 2026-10-12 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | 0.1 | 0.0 | −0.1 |
| c Design | n/a | – | – |
| d Implementation plan | 0.75 | 2.8 | +2.05 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 2.5 | 0.6 | −1.9 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.85 | 3.8 (open phase) | −1.05 |

- **Variance**: `d-` ran 21 review rounds (the owner re-reviewed past the waive advice to
  collect a rework baseline), so planning absorbed the time `f-` was estimated to need: by
  `f-` the code was close to specified. The 0.0 figures for `a-`, `b-` and `e-` are what
  the helper measured; `e-` was a written phase, so treat them as under-attributed.

### Scope Changes
- **Additions**:
  - Subtask 302.6 (plan fix rounds see their previous round), added to the parent at this
    task's `d-` (owner decision 2026-10-12) from the oscillation evidence below.
  - `checkpoints-branch-manager sweep` as a repair path; `verify` resolves the task in the
    worktree.
  - `tc53-glossary-check.pl` committed as evidence (owner, `g-` round 1).
- **Removals**: a regression test for the hand-run delete went to the backlog
  (`xto8RuetvU6SPZwuuZ_bZA`); shared test fixtures likewise (`gWK8XfgOA6XZzHTTzb2vYQ`).
- **Impact**: no effect on the parent's order; 302.6 follows this task.

### Quality Metrics
- **Test Coverage**: every `d-` step and parent `e-` § 302.5 case passes. Untested by plan:
  the audit-failed guard (unreachable through the walk).
- **Defect Rate**: no test failures in `g-`. Review findings: `d-` 148 over 21 rounds,
  `f-` 26 over 3, `g-` 5 over 3.
- **Performance**: one `for-each-ref` per walk and per sweep.

### Review rounds (re-review baseline)
`d-`, all rounds (rounds 6–10 classified retroactively here; 11–21 tagged at the time):

| Rounds | Findings | New code | Old code | Oscillation |
|---|---|---|---|---|
| 1–5 | 59 | – | – | – |
| 6–10 | 34 | 12 (35%) | 17 (50%) | 5 (15%) |
| 11–21 | 55 | 29 (53%) | 16 (29%) | 10 (18%) |

Rounds 6–10 by round (new/old/oscillation): 6: 5/4/2; 7: 2/3/0; 8: 3/2/0; 9: 2/3/1;
10: 0/5/2. Round 10 has 7 numbered findings; the 8 counted in `f-` included an unnumbered
"Minor:" aside. Classified from each earlier round's Author Responses, since the reports'
plan-revision ids resolve to no git object and `d-` keeps no keepalive refs; four calls
(6 bp-1, 6 rob-6, 8 imp-1, 9 imp-1) are low confidence.

`f-` and `g-`:

| Phase round | Findings | New code | Old code | Oscillation |
|---|---|---|---|---|
| `f-` 1 | 14 | 14 | 0 | 0 |
| `f-` 2 | 9 | 9 | 0 | 0 |
| `f-` 3 | 3 | 2 | 0 | 1 |
| `g-` 1 | 2 | 0 (both on planned decisions) | 2 | 0 |
| `g-` 2 | 3 | 3 | 0 | 0 |
| `g-` 3 | 0 | – | – | – |

`g-` round 3 (`a0b90a86bc70-1791809346`, 94 lines): both lenses `no findings`. Its note was
written into `g-` after the round and the closure gate refused it, so it is recorded here.

**Root cause of `d-`'s oscillation** (subtask 302.6): `plan-round-resolve` treats every fix
round before the phase's checkpoint commit as a first round, because HEAD's plan carries no
round block yet. Reviewers never saw the previous round's reports, so each round re-judged
decisions an earlier round had settled.

**Process error**: in `d-` rounds 2–5 the reviewers were given stale `plan_source_history`
paths, so those rounds reviewed against outdated history.

## Code review that did not happen
- **`d-` WAIVED round `e968fa5425ff-1791800966`** (round 21), superseding 19 re-reviews. The
  owner waived after 21 rounds with all round-21 findings applied: "rest is code-level for
  f-'s review; non-convergence partly from plan-round-resolve (302.6)". The judgement
  holds: `f-`'s review did catch code-level carry-over (the doc copy of round 21's
  over-match).
- **`f-` WAIVED round `034f0e9d92f4-1791805608`** after its small doc fixes, which were
  checked by hand in a throwaway repo and not re-reviewed. Still looks right: all three
  findings were wording of the hand-run delete, and its test is in the backlog.
- **`g-` RE-REVIEW round `358a2884e0d3-1791809106`**: discharged by round 3, clean.
- No `unverified`, `UNPARSABLE`, `(does not bind)` or `flags:` lines in the walk.
- `keepalive refs: 6 kept` before 10.1; the sweep is checked there.

## What Went Well
- The ref scope came out anchored and validated (`ref_in_task`); `3020`, `302.backup` and
  `302.5.x/k` are refused by test and in a throwaway repo.
- The audit and the closure gate share `_flags_owed_round`, so the walk cannot disagree with
  the gate.
- The live walk on this task read correctly on its first run: 21 + 3 + 3 rounds and every
  owner record.

## What Could Be Improved
- **Copies of code in docs drift.** The hand-run delete in `security-review.md` repeated a
  defect already fixed in the code and drew 10 of `f-`'s 26 findings; every rewrite of its
  wording drew a narrower finding on itself.
- **Fix-round oscillation in `d-`**: 21 rounds, 18% of tagged findings oscillation, rooted
  in the reviewers not seeing the previous round (302.6).
- **Prose after the round**: the closure gate refuses any change after a round, a dropped
  blank line included. Finish prose before Step 8.

## Key Learnings
### Technical Insights
- Build ref patterns from the validator and anchor them; a prefix match is wrong for
  dotted task numbers.
- A destructive step that runs from a skill needs its own repair command, not just a
  warning.

### Process Learnings
- Tag every finding new code / old code / oscillation at the time; classifying later costs
  a git archaeology pass.
- Measured active hours put the cost of a review loop in planning, not exec.

### Risk Mitigation Strategies
- Risk 1 (wrong refs deleted) held: validated builder, anchored match, tests for `3020`.
- Risk 2 (sweep before audit or commit) held: the sweep runs in 10.1, after the `j-`
  commit, and declines unless `j-` reads `Finished`.

## Recommendations
### Process Improvements
- Prefer pointing a doc at a command over copying its logic; where a manual command must
  be documented, test it (`xto8RuetvU6SPZwuuZ_bZA`).
- Land 302.6 before the next plan-heavy task so fix rounds see their predecessors.

### Tool and Technique Recommendations
- Keep the new-code / old-code / oscillation tag in every Author Response until the
  baseline is judged sufficient.

### Future Work
- 302.6 (parent plan); backlog `gWK8XfgOA6XZzHTTzb2vYQ`, `xto8RuetvU6SPZwuuZ_bZA`.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-12
**Sign-off**: Task owner, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `chore/302.5-review-coverage-audit-terms-and-sweep-checkpoints`
- Review reports: `plan-reviews/implementation/`, `changeset-reviews/implementation-exec/`,
  `changeset-reviews/testing-exec/`
- `tc53-glossary-check.pl` (TC-5.3 evidence)
