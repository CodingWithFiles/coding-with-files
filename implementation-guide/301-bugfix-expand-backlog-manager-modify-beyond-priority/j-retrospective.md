# Expand backlog-manager modify beyond --priority - Retrospective
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.1
- **Retrospective Date**: 2026-10-06
- **Review Anchor**: 630a313469c68f7c9049e6249babe52e58b5cd49

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the BACKLOG entry in full (every `modify` field and the body, stable UIDs,
  carry-on-retire), plus the owner-added `changelog` subcommand, CHANGELOG-010 and the
  Task 243 merge. Retires "Extend backlog-manager modify to amend entry bodies".
- **Outcome**: delivered. Suite 157 files / 3219 tests PASS; live files backfilled with
  491 UIDs and `validate --all --strict` clean. This retrospective's own CHANGELOG entry
  and both retirements were written by the new subcommands, carrying both UIDs.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 301` on 2026-10-06 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.1 | -0.4 |
| b Requirements | 1.5 | 0.2 | -1.3 |
| c Design | 2 | 0.2 | -1.8 |
| d Implementation plan | 1.5 | 0.2 | -1.3 |
| e Testing plan | 1 | 0.0 | -1.0 |
| f Implementation | 6 | 0.8 | -5.2 |
| g Testing | 2 | 0.3 | -1.7 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 1 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 15.5 | 1.8 | -13.7 |

- **Variance**: measured hours are about an eighth of the estimate. The work spanned
  several sessions and compactions with long subagent runs (reviews, the 5-minute
  suite); the measure is advisory and these figures look low against wall-clock.
  Don't recalibrate estimates on this one sample.

### Scope Changes
- **Additions** (all owner decisions, recorded in b/c):
  - `changelog` subcommand, so retrospective Step 8.1 stops hand-editing CHANGELOG.
  - CHANGELOG-010: a duplicated task entry is an error that calls for a human merge.
  - The live Task 243 duplicate merged in-task (`a8a3a0bb`).
  - `retire --allow-duplicate-title` (amends D8).
- **Removals**: none. The live `-2` suffix expectation was dropped because the 243
  merge removed its only case.
- **Impact**: two design rounds and a second plan round; larger changeset (over the
  2000-line review cap in f).

### Quality Metrics
- **Test Coverage**: by acceptance criterion; AC1–AC10 covered (AC9's retirements done here).
- **Defect Rate**: no test failures. Reviews found real defects, all fixed before close:
  unvalidated UID echo (twice — the second in the ambiguous-match list), doc-test
  containment `..`, plus doc/record inaccuracies.
- **Performance**: NFR1 all under 0.3 s on live files (target 2 s).

## What Went Well
- Pinned mint vectors and canonical-form round-trips made the backfill reproducible;
  the live run added exactly 491 UID lines and nothing else, and a second run was a no-op.
- Dog-fooding at close-out: `changelog` and `retire --uid` wrote this task's own record.
- Security review caught the injection-by-echo class, and the re-review found a second
  instance the first fix missed.

## What Could Be Improved
- **Review fixes applied after a round are outside every later round.** f's fixes went
  into the f checkpoint, which became g's anchor, so no reviewer saw them; the f file
  even claimed g covered them. Recovered by an owner-directed re-review plus g Pass 2,
  at the cost of an over-cap halt.
- f's Pass 2 "not independently reviewed" list was incomplete (omitted the SKILL.md and
  glossary doc fixes). The glossary-link edit has never been reviewed. Recorded here,
  not corrected in f.
- A g claim ("doc text never reaches a shell") was false; corrected in g Pass 2.

## Key Learnings
### Technical Insights
- Any path that prints a value read from a file as a paste-ready command must print
  only a value that passed its grammar check — `printable` escaping is not enough for
  `$(…)`. Grep for every echo site, not just the one a reviewer named.
- Mint-once identifiers need refuse-before-write on every ambiguity (duplicate title,
  duplicate UID, duplicated task) — the safe default is to stop and ask for a human merge.

### Process Learnings
- When applying review fixes in an exec phase, commit them as a separate checkpoint
  (or re-run the round) so the next phase's anchor includes them.
- A record claiming review coverage should be checked against the anchors, not written
  from memory.

### Risk Mitigation Strategies
- Pre-scan for UID-shaped lines before the live backfill, with evidence files, made the
  data migration auditable.

## Recommendations
### Process Improvements
- Exec skills: after applying review fixes, either re-run the round or say explicitly
  that the fixes are unreviewed — never claim a later phase covers them.

### Tool and Technique Recommendations
- None beyond the above.

### Future Work
- None added to BACKLOG: the review-fix gap is a process note above, and the open
  glossary edit is a one-line link.

## Code review that did not happen
- **f — DISCHARGED** `[window 3e96ab165d94 phase f production 2046 cap 2000 files 42]`.
  The halt was discharged by the Review route: an owner-directed security review of the
  source and test slice (`3e96ab165d94..495f7617`). f's `## Security Review` shows that
  round (`findings`, both applied). Docs, data and wf files in the window were not in
  that slice; the SKILL.md doc delta was later read by g Pass 2's security reviewer,
  the glossary-link edit by no one.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-06
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `changeset-reviews/`.
- Evidence: `evidence/` (Task 243 merge diff, pre-scan, backfill diff and checks).
- Checkpoints branch for per-phase commits.
