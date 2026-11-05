# Retire the PERL5OPT rule, enforce the IO boundary - Retrospective
**Task**: 303.1.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-17
- **Review Anchor**: da181a10463d302a917dcfcab220e1c4dbd6648c

## Executive Summary
- **Duration**: 3.8 h active against 4.5 h estimated.
- **Scope**: as planned: the `PERL5OPT` check and row 7 retired, `no_shell_spawn` and
  `io_boundary` enforced by `CWF::Validate::PerlConventions`, perl.md restated. The
  scanner's lexer grew well past the plan under review.
- **Outcome**: done; TC-1–TC-16 pass, 3504 tests green, validate +6.1% (≤ 10%).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.1.3` on 2026-10-17 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | −0.1 |
| b Requirements | 0.2 | 0.4 | +0.2 |
| c Design | n/a | – | – |
| d Implementation plan | 0.5 | 0.7 | +0.2 |
| e Testing plan | 0.2 | 0.0 | −0.2 |
| f Implementation | 3 | 2.3 | −0.7 |
| g Testing | 0.3 | 0.4 | +0.1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.5 | 3.8 (j open) | −0.7 |

- **Variance**: under overall. a- and e- read 0.0 because their time was attributed to
  neighbouring phases. The review rounds' wall-clock (f- five, g- three) is mostly agent
  time, not active hours.

### Scope Changes
- **Additions**: review rounds drove lexer work not in the plan: `IO::File`/`FileHandle`
  anchored on `->new`/`->open`, `POSIX::system`, method-form `open`, `qx` with a word or
  comment delimiter, `<<~` as `unparsed`, control-word/`do`/`eval` look-aheads with a
  comment-aware `$GAP`, `foreach` declarators without a space, and the hook-trap check
  confined to column 0 outside subs.
- **Removals**: none. TC-16's non-executable case stayed a scratch probe; `t/` changes are
  303.1.4's.
- **Impact**: f- took five rounds and g- three; each round found a new Perl form the
  lexer misread.

### Quality Metrics
- **Test Coverage**: every new field has a fail and a pass case; subtest 53 checks the
  emitted fields against the known set.
- **Defect Rate**: no test failures; review findings were all applied.
- **Performance**: validate median 7885 ms vs 7430 ms baseline, +6.1%.

## Code review not completed
Every phase with rounds ended in an owner waiver of its last round, after earlier
owner re-reviews:
- **b- WAIVED** round `563b3a8a1b16-1792139268`; superseded: one re-review.
- **d- WAIVED** round `09866256b6f8-1792142720`; superseded: one re-review.
- **f- WAIVED** round `2df4cba48e14-1792171639`; superseded: three re-reviews. The
  round-5 fixes (`ec3e370c`) were reviewed only by g-'s rounds, which covered them.
- **g- WAIVED** round `28bd5646fa5e-1792176046`: security clean, the one alignment
  finding applied in `ebf57922`, which no round has re-read. It is one column of
  whitespace; the judgement holds.

The rate is the finding: a hand-written Perl lexer keeps yielding a new misread per
round, so the round limit, not convergence, ended each phase.

## What Went Well
- Fail-closed design: anything the lexer cannot read is `unparsed`, never a pass, so each
  reviewer gap was a narrowing rather than a hole.
- The list-context `/gc` slowdown (+25%) was caught by the NFR1 measurement.
- Seeds for every finding went into `t/validate-perl-conventions.t` as it was fixed.

## What Could Be Improved
- The lexer is a growing set of `$prev` states; each fix risked another (round 3's
  label regression). A table of Perl forms written up front would have caught more in d-.
- Test expectations for multi-line seeds used wrong line numbers twice.

## Key Learnings
### Technical Insights
- A scalar-context `\G…/gc` look-ahead with `pos` restore is required; list-context `/g`
  scans the whole file.
- Comments are whitespace to Perl: every look-ahead needs the same `$GAP`.

### Process Learnings
- For a parser, reviewers find new syntax faster than rounds can close it; waiving at
  the round limit with fail-closed behaviour is the reasonable stop.

### Risk Mitigation Strategies
- `unparsed` as the fallback turned unknown syntax into a reported violation.

## Recommendations
### Process Improvements
- For scanner work, enumerate the syntax forms in d- and seed them in e- before f-.

### Tool and Technique Recommendations
- Keep `_ahead`/`$GAP` as the only look-ahead route in the scanner.

### Future Work
- 303.1.4: `t/` changes, including TC-16's non-executable-installer case.
- 303.2 (chore, not created): the AskUserQuestion timeout rule in skills.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-17
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `changeset-reviews/` and
  `plan-reviews/`.
- Checkpoints branch: `chore/303.1.3-retire-the-perl5opt-rule-enforce-the-io-boundary-checkpoints`.
