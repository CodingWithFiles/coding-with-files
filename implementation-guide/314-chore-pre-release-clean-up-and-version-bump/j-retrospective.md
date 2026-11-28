# pre-release clean-up and version bump - Retrospective
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-28
- **Review Anchor**: 56f972bab93491dd2badf3664421dca74e1b3c9d

## Executive Summary
- **Duration**: 0.8 active hours against 1.2 estimated (see Time and Effort).
- **Scope**: a- named six items (CHANGELOG headings, README example, "next minor"
  statements, two backlog updates, version bump). At b- the owner widened item 3 to
  the `cwf-manage` and `review-report-preserve` strings and to every user-visible
  instance, help text included. All delivered.
- **Outcome**: the last 2.0 release ships with release-facing text that names v2.1
  as the removing release and `v2.0.314` as the last one with each old name, correct
  CHANGELOG headings and `last_released` at `v2.0.314`.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 314` on 2026-11-28 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.2 | 0.3 | +0.1 |
| c Design | n/a | n/a | n/a |
| d Implementation plan | 0.1 | 0.1 | 0.0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.3 | 0.2 | -0.1 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 1.2 | 0.8 (open phase included) | -0.4 |

- **Variance**: under overall. b- ran over: three review rounds and two owner scope
  decisions. Exec size was 92 edit-lines against an expected 14; d- counted edit
  sites, not edit-lines (g- "Size against plan").

### Scope Changes
- **Additions**: the `cwf-manage` and `review-report-preserve` statements, then all
  user-visible help/usage text (owner's choice at b-). Task 314's own CHANGELOG
  heading set explicitly at j- (added by the b- review).
- **Removals**: none. Code comments and lib POD were exempt by the owner's choice at
  b-, not deferred.
- **Impact**: nine hash refreshes instead of two; no effect on risk.

### Quality Metrics
- **Test Coverage**: one check per AC (TC-1 to TC-5), all PASS; `prove -rQ t/` PASS
  (183 files, 3832 tests).
- **Defect Rate**: no defect in the change. f- review found five minor wording and
  record issues over three rounds, all fixed.
- **Performance**: n/a.

### Overrides
none

## What Went Well
- The pre-edit validate and per-file `git log` check (added by the d- review)
  showed every hashed file unchanged since its hash was set before any refresh.
- `backlog-manager changelog --title-file` retitled the headings idempotently
  (TC-5).

## What Could Be Improved
- The round-1 hash refresh used a scratch rewriter instead of `sha256sum` and a
  hand edit. The digests were right, but no reviewer could see the tool. Later
  refreshes followed the convention.
- Rewraps were done piecemeal and twice claimed done when they were not, costing two
  of f-'s three rounds. Rewrap a paragraph whole, and check it before writing that
  it is done.
- A `prove` started during f- was then invalidated by edits to hashed files while it
  ran (the install tests copy the live working tree). Start the gate run only on a
  settled tree.

## Key Learnings
### Technical Insights
- The install tests (`install-bash-*.t`, `cwf-manage-update-end-to-end.t`) lay
  down the working tree and run `fix-security`, so a mid-run edit to any hashed file
  fails them with `UNFIXABLE` sha256 lines.

### Process Learnings
- The expected-size estimate should be in edit-lines: manifest, CHANGELOG and
  rewrapped lines all count.

### Risk Mitigation Strategies
- The pin risk (another task finishing before the tag) is recorded in b-; the owner
  checks `last_released` before tagging.

## Recommendations
### Process Improvements
- Gate `prove` runs start after the last edit of the phase, not alongside review
  rounds.

### Tool and Technique Recommendations
- Hash entries: `sha256sum` then Edit, per `hash-updates.md`, even for nine files.

### Future Work
- "CHANGELOG titles derived from the task directory drop dots and hyphens" (added
  in f-). Task 314's own heading would have hit it ("pre release clean up").

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-28
**Sign-off**: the maintainer, with Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a, b, d, e, f, g in this directory; review records under
  `plan-reviews/` and `changeset-reviews/`.
- Checkpoint commits on `chore/314-pre-release-clean-up-and-version-bump-checkpoints`.
