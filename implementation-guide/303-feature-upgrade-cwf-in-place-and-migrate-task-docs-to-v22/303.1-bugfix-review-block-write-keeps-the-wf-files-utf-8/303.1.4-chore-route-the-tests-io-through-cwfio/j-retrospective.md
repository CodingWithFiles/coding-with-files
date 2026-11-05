# Route the tests' IO through CWF::IO - Retrospective
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-18
- **Review Anchor**: 3a5f3f213c6068fbbc015ef080ec0c42a4ca55e0

## Executive Summary
- **Duration**: 5.2 active hours against 10.6 estimated.
- **Scope**: as planned. `t/` is walked by `PerlConventions`, every test's IO goes
  through `CWF::IO` or `CWFTest::Fixtures`, and TC-16 (non-executable installer) is a
  `t/` test. Added: a sink-based runner in `CWFTest::Fixtures` (owner's decision in b-)
  and `t/test-suite-io.t`.
- **Outcome**: success. Baseline 1048 `t/` violations → 0; validate output unchanged;
  169 files, 3524 tests (baseline 3504) pass with `PERL5OPT` set and unset.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.1.4` on 2026-10-18 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.4 | 1.0 | +0.6 |
| c Design | n/a | – | – |
| d Implementation plan | 0.8 | 0.5 | −0.3 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 8 | 2.7 | −5.3 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.1 (open) | −0.2 |
| Unattributed | – | 0.6 | – |
| Total | 10.6 | 5.2 | −5.4 |

- **Variance**: f- was estimated per site (~1050 sites); most conversions were
  mechanical once the fixture helpers existed, so the cost sat in the helpers and in the
  six review rounds, not the site count. b- ran over on six review rounds and the
  owner's sink-runner decision.

### Scope Changes
- **Additions**:
  - Sink-based runner (`run_cmd` with per-stream sinks) in `CWFTest::Fixtures`: the
    owner's call on b- improvements-1, so tests stop hand-rolling pipes and shells.
  - The scanner's call-word sigil rule, rewritten across f- rounds 4–6 after reviewers
    found a multiplication skip, an unqualified `&name(` gap, a qualified
    `2*CWF::IO::run_quiet(` gap, and a loop-variable false positive. Each is seeded.
  - TC-18b in `t/cwf-markdown-reader.t`, closing a `decode_text` mutation gap g- found.
- **Removals**: none.
- **Impact**: more scanner work than planned; no schedule effect.

### Quality Metrics
- **Test Coverage**: every AC has a passing case; every conversion pattern has a
  caught mutation (g- TC-8).
- **Defect Rate**: no test failures. Reviewers found four scanner edge cases in f-,
  all fixed with seeds.
- **Performance**: validate equals the baseline output; no budget breach.

## Code Review That Did Not Happen
The status walk reports three waived phases. The code itself was reviewed: f- had six
rounds and the waiver covers only the last one.
- **b- WAIVED, round `49877ac637bf-1792252955`**: "Round 6 fixes pin run_cmd option
  names to capture_cmd, state env pass-through, unbuffered merge check, diag stderr on
  failure; improvements-1 decided by the owner". Superseded: re-review, **waived round
  `2f351e175c48-1792240035`**, re-review, re-review. The earlier waiver was taken and
  then re-opened. Still sound: the f- review read the code those fixes describe.
- **d- WAIVED, round `69b7b675fb75-1792254071`**: "Round 6 fixes harden the sink runner
  spec … f- changeset review covers the code". Superseded: re-review, **waived round
  `3e4008a09309-1792241649`**, re-review, re-review. Same pattern as b-. Still sound,
  for the same reason.
- **f- WAIVED, round `01e5512b37fb-1792324832`**: "Round 6 fixes only narrow a
  fail-closed false positive and are seeded; round 6 security review found nothing."
  Superseded: three re-reviews. Still sound: g- reran the suite, the seeds and
  validate over that fix, and g-'s own security review found nothing.
- All three waivers fell after the sixth round, which makes six rounds the effective
  ceiling in this task. Rounds 4–6 in f- each found a real scanner edge case, so the
  re-reviews paid off.

## What Went Well
- The baseline probe (1048 violations by rule and file) sized the work up front and
  gave a fixed target to reach zero against.
- Mutation testing in a `git archive` scratch tree showed each conversion pattern was
  load-bearing, and it caught a `decode_text` gap no reviewer saw.
- Running the suite with `PERL5OPT` set and unset after every fix round caught nothing
  new, so the TAP-encoding change is stable.

## What Could Be Improved
- The sigil rule in `_is_call_word` changed four times across rounds. Each fix was
  narrow and drew the next finding. Writing the full seed matrix (sigil × qualifier ×
  argument list × operator) once would have settled it in one round.
- The TC-2 criterion ("no `.cwf/` diff line names `t/`") is still not strictly met. A
  comment above `_is_perl` names `t/test-suite-io.t`. It was left in at the
  retrospective, recorded in g-.

## Key Learnings
### Technical Insights
- Token scanners deciding "is this word a call" need the sigil and the following
  argument list together: `$`/`@` never call, while `&`/`*`/`%` call only when a `(`
  follows.
- A test's own encoding can hide double-encoding. `tap_utf8` plus raw-byte assertions
  (`caf\303\251` with `PERL5OPT` unset) make the suite independent of the environment.

### Process Learnings
- Per-site estimates overstate mechanical conversions once a helper exists. Estimate
  the helpers and the review rounds instead.
- Re-reviewing past round 3 found a real defect each time here, all of them in new
  code rather than old code being reworked.

### Risk Mitigation Strategies
- Seeding each scanner fix with both a fail and a pass case stopped regressions
  between rounds.

## Recommendations
### Process Improvements
- When a rule is a classifier, write its seed matrix before the first review round.

### Tool and Technique Recommendations
- Keep scratch-tree mutation runs for checking that test conversions are load-bearing.

### Future Work
- Scanner residual: an unspaced operator before a runner called without parentheses
  (`2*run_quiet 'sh', ...`) still reads as a glob, so it fails open. It predates the
  task and no site has that shape. Recorded in the backlog.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-18
**Sign-off**: Claude Opus 5.5 with the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a, b, d, e, f, g in this directory; review reports under
  `changeset-reviews/` and the plan-review directories.
- Checkpoints branch `chore/303.1.4-route-the-tests-io-through-cwfio-checkpoints`.
