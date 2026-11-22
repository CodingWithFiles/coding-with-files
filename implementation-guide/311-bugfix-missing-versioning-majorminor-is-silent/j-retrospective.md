# Missing versioning major_minor is silent - Retrospective
**Task**: 311 (bugfix)

## Task Reference
- **Tracker ID**: internal-311
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/311-missing-versioning-majorminor-is-silent
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-22
- **Review Anchor**: 57a541ea1a5d3f9aed4e69950a1911218929cf5c

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the three backlog asks (validate reports the key, callers stop swallowing it,
  audit) plus the owner's widening (fresh installs seed the key). All delivered.
- **Outcome**: a missing `versioning.major_minor` no longer silently disables review
  exclusions, the review line cap or `directory-structure.base-path`. Validate names it,
  and `cwf-version-seed` / `cwf-init` set it.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 311` on 2026-11-22 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | -0.5 |
| b Requirements | 0.5 | 0.5 | 0 |
| c Design | 0.5 | 0.3 | -0.2 |
| d Implementation plan | 0.5 | 0.2 | -0.3 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 1.5 | 0.9 | -0.6 |
| g Testing | 1 | 0.1 | -0.9 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 5.5 | 2.1 (open phase) | -3.4 |

- **Variance**: under on every phase. g- was one green suite run and a two-lens review
  with no findings; f- absorbed the rework (three review rounds, 17 findings).

### Scope Changes
- **Additions**: `cwf-version-seed` and the `cwf-init` seed step (owner widening, OD3);
  owner-applied `.claude/` patch for the allowlist and skill.
- **Removals**: converging `CWF::WorkflowFiles::load_config` and `alignment-resolve` on
  `project_config` went to backlog (audit outcome, c- D4). The `File::Temp` croak and
  `display()`'s escape-set gap went to backlog `ER1Bz0m5jWCCC0ZgkHLafw`.
- **Impact**: none on the SCs; 23 files, +791/-92.

### Quality Metrics
- **Test Coverage**: every e- TC maps to a passing test; `prove -rQ t/` green.
- **Defect Rate**: 17 review findings in f- (12, 4, 1+backlog), none in g-. No test failures.
- **Performance**: n/a.

## Code Review That Did Not Happen
- **b-, c-, d- AGENT-CLOSED** at the round limit with 6, 2 and 1 fixes unreviewed in-phase
  (b- and c- each include security-1). Each later reviewed phase re-read the design those
  fixes produced, and the f- code rounds reviewed what was built from them.
- **c- RE-REVIEW** of round `da15668e2ee1-1795351740` (owner's choice); that round is
  `partial`, and the next round `241e5eff00b0-1795352273` is terminal.
- **f- WAIVED** round `4cc449b90516-1795357856`, reason: "Round-limit fixes (security-1
  strict escape, best-practice-1 null block, a citation path) are reviewed at g-; suite
  green, validate OK." It held: g- round `19d4db8c46b3-1795361307` reviewed those fixes
  and found nothing.
- **g-** closed after one round with no findings; nothing is unreviewed.
- Three phases hitting the round limit is the finding: the plan phases converge slowly.

## What Went Well
- The audit table (f- FR6) made the caller set explicit and closed the `eval` swallowing.
- Reviewers caught a real escape gap twice (`display()` misses U+061C and zero-width
  characters); the fix and a planted-byte test landed in-task.

## What Could Be Improved
- The hook warn handler's escape went inline → `display` → inline over three rounds.
  Checking `display()`'s escape set against the threat before adopting it would have
  saved a round.
- Plan phases b–d each ran to the round limit.

## Key Learnings
### Technical Insights
- A reader that dies on a key unrelated to the caller's need turns every `eval` caller
  into a silent default. Callers should read only the keys they own (`project_config`).
- `CWF::IO::display` is not a complete escape for invisible characters; use a strict
  printable-ASCII allowlist where a spoofed line matters.

### Process Learnings
- Estimates were ~2.6× high; the cost sat in f- review rounds, not g-.

### Risk Mitigation Strategies
- The owner waiver at f- was safe because g- reviews the changeset since the last round.

## Recommendations
### Process Improvements
- When a fix adopts a shared helper for a security property, check that helper's
  coverage in the same round.

### Tool and Technique Recommendations
- Keep the FR6-style audit table for any "audit every caller" ask.

### Future Work
- "Converge the multi-path config readers (load_config, alignment-resolve) on
  project_config" (backlog).
- "versioning.last_released and CWF::Common::parse_semver accept a trailing newline and
  non-ASCII digits" (backlog).
- `ER1Bz0m5jWCCC0ZgkHLafw`: `File::Temp` croak in `write_bytes`, and `display()`'s
  escape-set gap (backlog).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-22
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files in this directory; review rounds under `changeset-reviews/` and
  `plan-reviews/`.
- Checkpoint commits on `bugfix/311-missing-versioning-majorminor-is-silent-checkpoints`.
