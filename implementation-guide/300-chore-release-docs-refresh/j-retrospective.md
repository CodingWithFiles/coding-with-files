# Release docs refresh - Retrospective
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-06
- **Review Anchor**: d5cc076058005224c40ca4cad86933b6a1aa6cb1

## Executive Summary
- **Duration**: 1.5 active hours against 3.0 estimated (see Time and Effort)
- **Scope**: The planned staleness sweep (README, BACKLOG, COMMANDS, DESIGN, SPEC and
  conventions) plus FR4, folded in by owner decision on 2026-10-05: the phase-terminology
  root fix and the "step set" → "phase set" rename. The rest of the terminology work is a
  Very High BACKLOG entry for before the release.
- **Outcome**: Done. Three exec passes; every gate green at `c8931f1b`; BACKLOG and
  CHANGELOG changed only through 28 logged `backlog-manager` calls, replayable
  byte-for-byte from the baseline.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 300` on 2026-10-06 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.3 | 0.1 | -0.2 |
| c Design | n/a | – | – |
| d Implementation plan | 0.3 | 0.5 | +0.2 |
| e Testing plan | 0.2 | 0.0 | -0.2 |
| f Implementation | 1.5 | 0.5 | -1.0 |
| g Testing | 0.3 | 0.3 | 0.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 3.0 | 1.5 (open phase) | -1.5 |

- **Variance**: f- came in well under despite three passes, because the edits were
  mechanical once the audit in d- had listed them; d- ran over for the same reason, as
  the audit was the real work. The FR4 fold-in added passes, not hours.

### Scope Changes
- **Additions**:
  - FR4 (phase terminology root fix + "phase set" rename), by owner decision 2026-10-05.
  - README marks workflow-file format v2.0 as deprecated (removed next release).
  - `prove -rQ t/` as the documented test command (CLAUDE.md, shell-hygiene convention).
  - New-task skills point at the rubric instead of restating it (owner-applied).
  - BACKLOG entry: `cwf-check-tree-symlinks` misses chained links and passes a missing root.
- **Removals**:
  - The remainder of the terminology work, re-added as a Very High BACKLOG entry.
  - "Expand backlog-manager modify beyond --priority" left for the owner to amend.
- **Impact**: Two extra exec passes; no change to risk. One recorded deviation:
  `shell-hygiene.md` is hash-recorded and outside the planned FR4 set.

### Quality Metrics
- **Test Coverage**: TC-1 to TC-8 pass; `prove -rQ t/` 156 files, 3187 tests.
- **Defect Rate**: Reviewers found real doc errors in each pass (a false "already
  summary-only" claim about bare `prove`, a rubric step-order slip, INSTALL overclaims on
  what the symlink and manifest checks prove). All fixed in-task.
- **Performance**: n/a.

## What Went Well
- The `bm` replay log made every BACKLOG/CHANGELOG change reproducible; TC-7 proved it
  byte-for-byte on each pass.
- Driving the audit from CHANGELOG `### Impact` lines rather than skimming found the
  stale identifiers mechanically.
- Hash refreshes stayed in the editing commit; `validate` never went red.

## What Could Be Improved
- Reviewers re-raised the README Type/Skips table as "untested" twice. A document is
  judged on correctness; the finding cost owner time each round.
- I misstated what a convention covered (shell-hygiene "bare" is about PERL5OPT, not
  flags) and had to correct it.
- The rubric test pinned only one heading the skills cite; the second was unguarded
  until g- Pass 3.

## Key Learnings
### Technical Insights
- `prove -Q` keeps failure diagnostics and the summary report; verified with a
  deliberately failing probe rather than assumed.
- A drift test must pin every heading a consumer names, or a rename passes silently.

### Process Learnings
- Folding a terminology fix into a docs sweep is cheap when done mid-plan, as here.
- A replay log of helper calls is a stronger audit trail than the diff for
  helper-only files.

### Risk Mitigation Strategies
- "Missed staleness" was mitigated by grep-driven audit plus reviewer rounds; reviewers
  still found residue, so the multi-pass cost was justified.

## Recommendations
### Process Improvements
- Exec reviewers should test doc claims for correctness, not for test coverage.

### Tool and Technique Recommendations
- Keep the `bm` snap/replay pattern for any task that edits BACKLOG/CHANGELOG at volume.

### Future Work
- The Very High phase-terminology entry, before release.
- `cwf-check-tree-symlinks` chained-link / missing-root bug (BACKLOG, Low).
- Owner to amend "Expand backlog-manager modify beyond --priority".
- Retire v2.0 workflow-file support next release.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-06
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a, b, d, e, f, g in this directory; review reports under `changeset-reviews/`
- Checkpoints branch for Task 300 (created at squash)
