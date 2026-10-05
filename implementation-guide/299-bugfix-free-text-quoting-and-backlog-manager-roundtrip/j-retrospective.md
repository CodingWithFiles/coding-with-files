# free text quoting and backlog manager roundtrip - Retrospective
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-05
- **Review Anchor**: d75f049198fdd98f357dec3746c0cf5244e24821

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: both defects fixed as requested, in one task. No scope added or removed.
- **Outcome**: success.
  - Free text reaches the helpers and commit templates through a one-shot file in the
    task's scratch leaf: `--description-file`, `--message-file`, backlog-manager's
    `--<key>-file` forms, and `git commit -F`.
  - `backlog-manager` `validate`, `add` and `normalise` agree on one canonical form,
    the one the round-trip test asserts. The live files already satisfy it and are
    unchanged.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 299` on 2026-10-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.1 | −0.4 |
| c Design | 1.0 | 0.1 | −0.9 |
| d Implementation plan | 0.5 | 0.1 | −0.4 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 2.5 | 0.4 | −2.1 |
| g Testing | 0.5 | 0.3 | −0.2 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 6.1 | 1.1 | −5.0 |

- **Variance**: the estimate was in wall-clock-style hours; active hours count only
  attended turns, and much of the work ran inside review subagents.

### Scope Changes
- **Additions**: none to the requested scope. Review-driven hardening (task-leaf bound,
  exit-code classifier) sits inside FR-stated behaviour.
- **Removals**: none.
- **Impact**: none on timeline.

### Quality Metrics
- **Test Coverage**: every refusal branch of `read_free_text_file` and every FR
  acceptance criterion has an asserting test. `prove -r t/`: 156 files, 3187 tests.
- **Defect Rate**: reviewers found real defects in both exec rounds (f: scratch-parent
  read/delete, quoted `path:` flipping exit codes; g: fixture could delete the live
  scratch parent, path text flipping the content/location class). All fixed.
- **Performance**: `backlog-manager validate` 0.12 s on the live files (NFR1 < 1 s).

## Code Review Coverage
No phase carries a waiver, deferral or halt. One gap is recorded:
- **The post-g fixes were not reviewed.** The g- round's findings were applied after
  its reviewers finished: the `scratch_leaf` repo guard, the
  `free_text_refusal_is_content` classifier, the checked `mkdir`s in TC-R15, and the
  shared `$SCRATCH_TASK_NUM` pattern. They are small, tested, and committed in the g-
  checkpoint, but no reviewer has read them.

## What Went Well
- Measuring the normalise/serialize disagreement before choosing avoided reflowing 336
  live entries; the fault was normalise touching non-legacy entries.
- Deferring f- fixes to the start of g- put them in front of g-'s reviewers, who found
  two further defects in them.
- `cwf-checkpoint-commit --message-file` was used live for both exec checkpoints.

## What Could Be Improved
- The first cut bound free-text reads to the scratch parent, which would have let the
  reader commit and delete CwF's own review records. Caught by review, not design.
- Exit-code classification by unanchored message match was introduced and then fixed
  twice, once per review round.
- Existing "valid" fixtures were non-canonical; nobody had checked them against the
  rule the round-trip test already asserted.

## Key Learnings
### Technical Insights
- A reader that deletes what it reads must be bound to the narrowest directory its
  producer writes.
- Never classify an error by matching text that embeds caller-supplied data; put the
  reason before any path and anchor on it.
- One line producer (`split /^/`) for the parser, the fence check and the canonical
  check removed a class of off-by-one disagreement.

### Process Learnings
- A new validity rule should be run against the existing fixtures before its own
  tests are written.
- Fixes applied after the last review round have no reviewer; small is not the same
  as reviewed.

### Risk Mitigation Strategies
- "Measure before choosing the canonical form" (a- risk 1) worked as intended.

## Recommendations
### Process Improvements
- Plan per-branch exit-code tests whenever a helper maps refusal classes to codes.

### Tool and Technique Recommendations
- Prefer the free-text file forms in every new helper that takes prose.

### Future Work
- The owner's next task (release docs/backlog/README pass) covers the stale BACKLOG
  mentions of `validate_read_path_allowlist` (Task 140 history; overridable
  allowlists entry).
- New BACKLOG item: "backlog-manager silently accepts options its subcommand does not
  take". Found here: `retire … --dry-run` retired the entry, because `--dry-run`
  belongs to `normalise` and `retire` ignores unknown keys. Pre-existing, not this
  task's change.
- Retired with this task, beyond the four source entries: "t/backlog-roundtrip-live.t
  CHANGELOG round-trip fails". Its open half (state the constraint where an author
  meets it) is now `validate`'s GLOBAL-003 report.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-05
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Task files: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/`
- Review reports: `changeset-reviews/` in the task directory
- Per-phase checkpoints: the task's checkpoints branch
