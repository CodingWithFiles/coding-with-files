# Assess re-review limit and finding relevance - Retrospective
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-10
- **Review Anchor**: 77516982e298058e776807881f712648e5ea4e02

## Executive Summary
- **Duration**: 9.6 active hours against 9 estimated (see Time and Effort).
- **Scope**: as planned. All four questions are answered in `report.md`, over 299 reviewed phases, 647
  rounds and 7742 findings (tasks 251–303.x, eras E1–E4). Added: rubric v4 and a judge
  tool audit.
- **Outcome**: delivered, with stated weaknesses. The FR8 recommendation is to keep a round limit of 3.
  At the limit, stop unless an important finding is open, and send an open security
  finding to the owner. Escape figures failed owner validation twice and are marked
  **[escape]**. Grades are close to never `invalid`. Bore-out was not blind.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 304` on 2026-11-10 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 1 | 1.2 | +0.2 |
| c Design | 1 | 0.8 | −0.2 |
| d Implementation plan | 0.5 | 0.4 | −0.1 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 4 | 6.8 | +2.8 |
| g Testing | 1 | 0.4 | −0.6 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9 | 9.6 (j open) | +0.6 |

- **Variance**: f- ran 1.7× its estimate, for two reasons:
  - the escape triage was re-done twice after owner validation failed;
  - three review rounds, each adding audit and fail-closed code.

  a- and e- read 0.0 because they ran inside sessions attributed to neighbouring phases.

### Scope Changes
- **Additions**:
  - Rubric v4 and its blind test, to find out whether the owner's escape rule could be
    written down. It could not: agreement was 62 % on triage and 38 % on blame.
  - `audit-judge-tools`, an allow-list audit of every judge's tool use, added in f- review
    round 2. The scratch collectors' deny-list checks had gaps.
- **Removals**: none. Effort-by-era is `n/a`: there is no effort data, as the report states.
- **Impact**: about +3 h in f-. In exchange, the report's integrity claims rest on audited
  evidence.

### Quality Metrics
- **Test Coverage**: every TC-1–TC-27 is in `analysis/t/` (147 tests). The repo suite passes unchanged
  (3562 tests).
- **Defect Rate**: no test failures in g-. Review rounds found 27 f- and 10 g- findings,
  mostly reuse-risk patterns in one-off analysis code.
- **Reproducibility**: the final re-derive and the audit re-run are byte-identical to the
  committed data.

### Code review that did not happen
Every phase from b- to g- reached its round limit, and the owner waived the last round
each time:
- b `2daac5f3313f-1794058619`; earlier in the phase, round `1c212ff2aeaa-1794003637` was
  waived and then re-reviewed;
- c `1c4a3f98d970-1794059349`; rounds `7f143063e6c7-1794009838` and
  `54e1f83446fe-1794049730` were waived and then re-reviewed;
- d `8ed5012f875c-1794060097`; round `bd35d8340b43-1794051804` was waived and then
  re-reviewed;
- f `3d5560fedefb-1794328545`;
- g `24292d1c5cf5-1794341280`.

In each case, the fixes applied after the last round went unreviewed. The recorded
reasons were the same: the fixes were small, and tests or a byte-identical re-derive
confirmed them. That judgement still looks right now the work is done. Nothing in g-
needed to change after f-'s waived fixes, and the g- waived fix swaps in existing
`CWF::Common` constants.

Two findings were raised to the owner and left unfixed by the owner's choice: g- round 1
security-3 (the write-pattern deny-list is incomplete) and best-practice-2 (an exported
mutable array).

Five waivers at the limit in one task is itself a finding. It bears directly on this
task's question, and it is consistent with the report: late rounds still find valid
things.

## What Went Well
- Committing the rules before the data held: the scope before the census, the Pass 2 rules
  before the draw, and `pass2.tsv` before any grade. The derive refuses a graded key
  outside the drawn set.
- Owner validation caught the weak measurement early. The escape figures are reported as
  weak rather than presented as findings.
- Re-deriving after every fix kept the tables honest. They came out byte-identical each
  time.

## What Could Be Improved
- Model judgement on escape triage and blame did not reach owner agreement, even after a
  codebook revision and a fitted rubric. That work cost hours and produced only a negative
  result.
- Review rounds kept finding reuse-risk issues in one-off scripts. Each was cheap, but
  together they ran every phase to the limit.
- A relative `--out` path wrote a mislabelled ref snapshot at a doubled path. Review caught
  it before commit.

## Key Learnings
### Technical Insights
- An audit is only as strong as what it refuses: deny-lists leaked, and the allow-list
  version found nothing.
- Shared constants (`$NAME_RE`, `CWF::Common`'s invisible-character classes) end the copy
  drift that reviewers kept flagging.

### Process Learnings
- Late rounds are not mostly minor (band 3+ major-or-security 0.83). A remaining-count
  trigger would have missed security findings (`replay.tsv`).
- Estimates for discovery exec should allow for validation rework.
- Running `prove -rQ t/` in the background during g- saves about 8 minutes.

### Risk Mitigation Strategies
- Owner spot-checks on fresh samples stopped a confident but wrong measurement from
  becoming a recommendation.

## Recommendations
### Process Improvements
- These are the report's four owner decisions (`report.md` § Recommendations):
  1. the FR8 stopping rule;
  2. calibrating the model's waive advice: 21 of 23 disagreements went the owner's way;
  3. treating gold-plating classes as the agent's call by default;
  4. the measurement gaps.

### Tool and Technique Recommendations
- Write output paths from the repo root, or have tools refuse relative ones (the
  `list-refs` doubled path).

### Future Work
- One BACKLOG entry carrying the four owner decisions above.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-10
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Report: `report.md`; data and tables: `analysis/data/`; rubric: `analysis/rubric.md`
- Review records: `changeset-reviews/`; phase checkpoints: the `-checkpoints` branch
