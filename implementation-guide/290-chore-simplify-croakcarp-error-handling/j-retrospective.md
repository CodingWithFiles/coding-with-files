# Simplify croak/carp error handling - Retrospective
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-02
- **Review Anchor**: 82ffa190214dee57d5e1c3fd1a6a66c78aab5473

## Executive Summary
- **Duration**: 0.7 active hours against 7 h estimated.
- **Scope**: as planned, except Milestone 3 (the Carp residue), which the owner narrowed.
  The clamp stays with a shorter comment, and the warn-once dedups stay per-module.
- **Outcome**: the unreadable-directory error is typed (`CWF::TaskPath::Unreadable`) and
  recognised by type at every site. The prefix variable, the suffix parser and the
  ordering rule are gone. Operator-visible text and exit codes are unchanged. Net −36 lines.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 290` on 2026-10-02 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 0.5 | 0.1 | −0.4 |
| c Design | n/a | – | – |
| d Implementation plan | 1 | 0.1 | −0.9 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 3 | 0.4 | −2.6 |
| g Testing | 1 | 0.0 | −1.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | −0.5 |
| Unattributed | – | 0.0 | – |
| Total | 7 | 0.7 | −6.3 |

- **Variance**: the plan budgeted for a ~15-site migration done by hand. In practice
  `BrokenTree` gave a pattern to copy exactly, and the pinning tests made the migration
  mechanical. The g- phase had nothing left to do but run tests, because the f- gates had
  already run the full suite.

### Scope Changes
- **Additions**: none.
- **Removals**:
  - Removing the `$Carp::Verbose` clamp (owner decision). Its croaks are caller-misuse
    croaks, not unreadable ones, so this task's change does not remove the need for it.
  - Merging the warn-once dedups into one helper (owner decision). There are only two
    copies, below the Rule of Three.
- **Impact**: none on the success criteria; Milestone 3 was folding, not a criterion.

### Quality Metrics
- **Test Coverage**: TC-1 to TC-9 pass. `prove -r t/` PASS, 147 files and 2967 tests.
- **Defect Rate**: one self-introduced bug was caught before review: in `_list_or_warn`,
  a trap inside the warn-once expression would have skipped the rethrow on a repeat. No
  defects in g-.
- **Reviews**: f- had 4 advisory finding sets. Fixed: `diag_path` moved into `new`, the
  helpers moved beside `is_broken_tree`, the default-`$where` caveat documented, and
  `Scalar::Util` loaded in the test. One finding (the overlapping BACKLOG entry) went to
  the owner and is resolved here. g- had no findings.

## What Went Well
- Copying the `BrokenTree` precedent: an inline package, an overloaded `""`, and a
  `blessed && isa` predicate. The reviewers had nothing to object to in the shape itself.
- The pinning tests (TC-1, TC-2) were written green at baseline, before any source change.
  This turned the refactor into "keep these green".
- `trap_unreadable` rethrows anything that is not an `Unreadable`, a BrokenTree included,
  so it made the ordering rule unnecessary without needing a check at each site.

## What Could Be Improved
- The plan said to place the type "beside `BrokenTree`", which was read as the package
  only. The subs stayed where the old prefix block was until the misalignment review
  caught it.
- The review lens sections were first written as `###` under an umbrella heading. The
  closure gate silently read them as unreviewed.
- TC-7's location regex accepts any line in the test file, so it cannot detect a wrong
  default `$where`.

## Key Learnings
### Technical Insights
- `Carp::shortmess` skips frames in the calling package. A raiser's default location is
  therefore right only for raises inside that package: an exported raiser used elsewhere
  must take the location from its caller.
- `shortmess` localises `$!`, so an uncaught typed exception still exits with the errno.
- Since Perl 5.14, `$@` is set after unwinding. A `$@`-tested eval is sound when the
  exceptions stringify non-empty, so `eval { …; 1 } or` is a style choice, not a fix.

### Process Learnings
- The estimate was 10× over. Refactors that copy an in-repo precedent and are protected
  by pinning tests were estimated as if they were new design.

### Risk Mitigation Strategies
- Deleting `$UNREADABLE_PREFIX` outright made any missed trap fail loudly under `strict`.
  The AC1 grep confirmed that only the renderer still holds the prefix text.

## Recommendations
### Process Improvements
- When a plan says "beside X", name every symbol that has to move.

### Tool and Technique Recommendations
- For behaviour-preserving refactors, write the pinning tests green at baseline as the
  first step.

### Future Work
- None. Both BACKLOG entries this task delivered are retired. The `$@`-tested trap style
  is not worth converting (owner decision).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-02
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-task-plan.md`, `b-requirements-plan.md`, `d-implementation-plan.md`, `e-testing-plan.md`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Review reports: `changeset-reviews/implementation-exec/1cdc30012819-1790969739/`
- Checkpoints branch: created at squash (Step 10)
