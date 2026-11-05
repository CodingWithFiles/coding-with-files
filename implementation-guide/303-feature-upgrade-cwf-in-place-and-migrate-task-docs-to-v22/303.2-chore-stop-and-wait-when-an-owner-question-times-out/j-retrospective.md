# Stop and wait when an owner question times out - Retrospective
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-20
- **Review Anchor**: 0e09cdc2b4b3f4dc7770dd9e72e4bd48079a58a0

## Executive Summary
- **Duration**: 1.6 active hours against 3.9 estimated
- **Scope**: as asked, plus a hook. The rule is stated once in an always-loaded rule file
  (`.claude/rules/cwf-owner-questions.md`) and cited by a one-sentence short form at 17
  ask sites; a test catches a site or rule that drifts. The hook was added because the
  probe showed it could see a timeout.
- **Outcome**: all success criteria met. In a live session, a timed-out question stopped
  the session (TC-15).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.2` on 2026-10-20 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.1 | −0.2 |
| b Requirements | 0.5 | 0.3 | −0.2 |
| c Design | n/a | – | – |
| d Implementation plan | 0.5 | 0.1 | −0.4 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 1.5 | 0.8 | −0.7 |
| g Testing | 0.5 | 0.2 | −0.3 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 3.9 | 1.6 | −2.3 |

- **Variance**: under in every phase. The figures count agent activity only. Most of
  the elapsed time was owner-side and is not counted: the probe, the settings merge, and
  three restarts for TC-15 (one attempt hung for hours).

### Scope Changes
- **Additions**:
  - A `PostToolUse` hook, `posttooluse-owner-question-stop`, that stops the session on
    an unanswered question. It was the 5a path, chosen after the probe showed the
    payload carries `afkTimeoutMs` and empty `answers`.
  - `cwf-claude-settings-merge` warns when the question timeout is set without the
    stop hook registered.
- **Removals**: none. TC-16 (`PostToolUseFailure`) and TC-17 (5b) were not needed.
- **Impact**: the hook adds a deterministic stop alongside the advisory rule.

### Quality Metrics
- **Test Coverage**: every b- AC has a case; 5 test files, 115 tests pass.
- **Defect Rate**: none found in g-. Eight f- review findings were all applied, and
  the fix round came back clean.
- **Performance**: the hook's fastest run was 21.6 ms against a target of under 100 ms.

## What Went Well
- Running the probe before committing to a hook settled 5a vs 5b from evidence rather
  than documentation.
- The rule file plus short form kept each ask site at one added line (TC-12: 17 added,
  0 removed).
- The tamper test (TC-11) confirmed that `validate` catches an unregistered edit to the
  rule.

## What Could Be Improved
- Two TC-15 attempts were spent before the Remote Control dependency was found. A
  timeout was assumed to always fire.
- Phases b and d each reached a third review round and were closed by owner waiver.

## Key Learnings
### Technical Insights
- Claude Code 2.1.302 arms the question timer only when no Remote Control bridge is
  attached. With Remote Control on, a question never times out. The passing run was a
  fresh start with Remote Control off for all sessions in `/config` plus
  `/remote-control off`. It is not established whether turning Remote Control off
  mid-session is enough on its own.
- On a timeout, `PostToolUse` fires (not `PostToolUseFailure`), with
  `tool_response.afkTimeoutMs` set and `answers` empty.

### Process Learnings
- A live owner test that depends on harness behaviour needs its preconditions (here,
  Remote Control) written into the test case.

### Risk Mitigation Strategies
- "A site is missed": mitigated by the drift test's site list (FR4).

## Code review that did not happen
- **b- WAIVED**, round `1a660c73d5b0-1792340036`, owner's reason: "Round 3 fixes are small and in scope: a
  marked short-form spot in the rule file, and an end-to-end update test assertion in
  place of a live upgrade". The f- and g- reviews covered the resulting code, so the
  judgement still holds.
- **d- WAIVED**, round `9890a45a6771-1792340662`, owner's reason: "Round 3 had one
  in-scope fix to a conditional step: the optional hook fails closed on its own crash,
  with a test; four of five lenses were clean". The fail-closed behaviour shipped and
  is tested in TC-14, so the judgement still holds.

## Recommendations
### Process Improvements
- Name the harness preconditions in any test case that depends on harness behaviour.

### Tool and Technique Recommendations
- Probe harness payloads before designing a hook around them.

### Future Work
- None.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-20
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Checkpoints: `chore/303.2-stop-and-wait-when-an-owner-question-times-out-checkpoints`
- Reviews: `changeset-reviews/`, `plan-reviews/` in this directory
