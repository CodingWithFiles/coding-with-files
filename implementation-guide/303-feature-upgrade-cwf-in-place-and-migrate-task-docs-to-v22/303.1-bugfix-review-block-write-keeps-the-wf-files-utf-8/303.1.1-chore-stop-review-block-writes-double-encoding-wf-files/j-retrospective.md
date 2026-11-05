# Stop review-block writes double-encoding wf files - Retrospective
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-15
- **Review Anchor**: e66d7169fd2fa1b23f89f68b1aea4474ae05f5ca

## Executive Summary
- **Duration**: 1.4 active hours against 2.5 estimated
- **Scope**: the planned defect fix, plus the review-record mask (security-1, folded in
  by the owner)
- **Outcome**: review-block writes keep phase files UTF-8; every block written since is
  clean and the scratch repair script is retired

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.1.1` on 2026-10-15 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | −0.25 |
| b Requirements | 0.25 | 0.2 | −0.05 |
| c Design | n/a | – | – |
| d Implementation plan | 0.25 | 0.1 | −0.15 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 1 | 1.0 | 0 |
| g Testing | 0.25 | 0.0 | −0.25 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.5 | 1.4 | −1.1 |

- **Variance**: the design was settled in 303.1's c- and d-, so the plan phases were
  short. f- matched the estimate despite three rounds and the fold-in.

### Scope Changes
- **Additions**: the mask now refuses what the writer refuses (security-1, owner's
  choice), via one shared `record_free_text_ok`; nine mask tests;
  `security-review.md` names the new limits.
- **Removals**: none. The planned repair of 303's trees found nothing to repair.
- **Impact**: four hash entries refreshed instead of three.

### Quality Metrics
- **Test Coverage**: every changed branch has a case (g-).
- **Defect Rate**: none found in g-; AC1 failed first on the unfixed code, as planned.
- **Performance**: n/a.

## Code Review Records
- **b- round `9bf400c96e1f-1792014885`: RE-REVIEW** (owner record; `superseded:
  re-review`). The owner chose a further round; it was held and closed.
- **f- round `a46b4392dd62-1792045015`: WAIVED** (owner record; `superseded:
  re-review`). Reason: both round-3 findings were cosmetic (a rename and an import),
  applied with no logic change. Still right: g-'s round reviewed exactly that change
  and found nothing. Round 1's security finding was a re-review by the owner, folded in.
- No `unverified`, `flags: absent` or open `applied`/`raised` lines.

## What Went Well
- Test-first: AC1 reproduced the double-encoding before the fix.
- The pre-scan of all 2475 tracked phase files showed the mask change moves no
  recorded hash before it was made.

## What Could Be Improved
- The writer's new refusal set was planned without its reader-side twin, the mask.
  Security caught the gap in f- round 1; it should have been found in d-.

## Key Learnings
### Technical Insights
- Perl's strict `UTF-8` encoder writes noncharacters (U+FDD0) as U+FFFD, so a fixture
  that must carry one needs lax `utf8`.
- A rule that decides what a record may hold belongs in one function, called by both
  the writer and the verifier.

### Process Learnings
- When tightening what a writer accepts, list every reader that masks or trusts the
  same field in d-.

### Risk Mitigation Strategies
- Reading the fixed code's own review blocks back with the double-encoding grep proved
  the fix on live output, not just in tests.

## Recommendations
### Process Improvements
- None beyond the learning above; it applies to 303.1.2's call-site sweep.

### Tool and Technique Recommendations
- Keep `dblenc-grep.sh`'s check in 303.1.2's tests rather than scratch.

### Future Work
- 303.1.2 (`CWF::IO` and every call site) and 303.1.3 (docs, PERL5OPT removal, rules),
  already planned.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-15
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `chore/303.1.1-stop-review-block-writes-double-encoding-wf-files-checkpoints`
- Review rounds: `changeset-reviews/` and `plan-reviews/` in this directory
