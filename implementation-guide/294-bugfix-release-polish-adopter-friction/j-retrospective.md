# release polish adopter friction - Retrospective
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-04
- **Review Anchor**: a4109869a62627798f451114473f53d1f074871c

## Executive Summary
- **Duration**: 1.0 active hours against 7.5 estimated.
- **Scope**: the five backlog items, widened by owner decision to all shipped commit text
  (item 1) and a full caller audit (item 4). One file added at review.
- **Outcome**: all five fixed with tests; six backlog entries retired, plus the Task 219
  Incidental line.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 294` on 2026-10-04 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.1 | -0.4 |
| b Requirements | 0.5 | 0.1 | -0.4 |
| c Design | 1 | 0.2 | -0.8 |
| d Implementation plan | 0.5 | 0.1 | -0.4 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 3 | 0.5 | -2.5 |
| g Testing | 1 | 0.0 | -1.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 | -0.5 |
| Unattributed | – | 0.0 | – |
| Total | 7.5 | 1.0 | -6.5 |

- **Variance**: estimates were sized in human hours; active hours count model turns, so a
  7× under-run is the expected ratio for small, well-scoped fixes, not a planning error.
  j was open at measurement.

### Scope Changes
- **Additions**:
  - `cwf-claude-settings-merge` now encodes `->latin1`: the new `atomic_write_text`
    assertion would have aborted it on any `\u` escape above U+00FF, a case it had been
    silently double-encoding.
  - Attribution id allowlist admits `[`, `]`, `@`; `@ARGV` decoded under non-UTF-8
    locales; `permute` set explicitly for `POSIXLY_CORRECT`.
  - Aggregators no longer warn on terminal statuses absent from the configured map.
- **Removals**: none. Three review findings rejected (see `f-implementation-exec.md`).
- **Impact**: one extra hashed file; four extra TCs.

### Quality Metrics
- **Test Coverage**: every FR has a TC; suite 151 files, 3092 tests, green.
- **Defect Rate**: 19 changeset findings at f (15 applied), 1 at g (applied). No defect
  found after testing.
- **Performance**: n/a.

## What Went Well
- The caller audit found a live silent-corruption bug (`settings-merge`) that the
  narrow fix would have turned into a hard stop for adopters.
- The phase-f commit was made by the new helper, so the trailer and wrap were smoke-tested
  on real output.
- Mutation checks gave red evidence for the three review-added tests.

## What Could Be Improved
- The id grammar was designed from a single example and rejected real ids.
- Mode drift from `git stash pop` and a mutation restore (wrong recorded mode assumed)
  needed two manual corrections.
- One test expectation was hand-computed and wrong (TC-A6c).

## Key Learnings
### Technical Insights
- `system` passes a Perl string's internal bytes; encode before handing text to git.
- `-CA` decodes `@ARGV` only under a UTF-8 locale; scripts taking free text must decode
  themselves.
- Tightening a shared boundary converts silent corruption into loud failure in every
  caller at once; audit indirect writers too.

### Process Learnings
- Tests added at review need red evidence as much as planned ones.
- Read the recorded mode before restoring a hashed script; never assume 0500.

### Risk Mitigation Strategies
- The planned risk (double-encoding by an existing bytes caller) was mitigated by the
  `utf8::downgrade` assertion plus TC-E7 regression on `plan-mechanical-check`.

## Recommendations
### Process Improvements
- Re-derive the hash-refresh set after review fixes.

### Tool and Technique Recommendations
- None beyond the above.

### Future Work
- None new. `Core::aggregate` deletion is already backlogged.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-04
**Sign-off**: maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoint commits: `checkpoints/294` branch.
- Review reports: `changeset-reviews/implementation-exec/34222576e9d2-1791122221/`,
  `changeset-reviews/testing-exec/b7bca511a5f3-1791123015/`.
