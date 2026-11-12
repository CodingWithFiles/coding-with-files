# Apply the FR8 review-round stopping rule - Maintenance
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: 418f961b6f5932f1193c36828507d234e3ace826

## Goal
Define ongoing maintenance, monitoring, and support requirements for Apply the FR8 review-round stopping rule.

## Monitoring Requirements
### Inversion Conditions (FR14)
The rule is revisited if any of these holds. The terms "major", "escape", "E3/E4" and
"rework class" are Task 304's, defined in
`implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/report.md`
and its `analysis/scope.md`. Source: that report, § Recommendations, item 1.

**Next check date: 2026-12-10.** Task 304's report was committed on 2026-11-10, so the
E4 phases it sampled have their full 30-day escape window (`analysis/rubric.md`) by
then.

| # | Condition | Measure | Data source | Threshold | If met |
|---|-----------|---------|-------------|-----------|--------|
| 1 | Later rounds rarely find anything important | Share of round 3+ findings that the owner grades major (valid and worth the fix) | An owner-checked sample of round 3+ findings from the preserved reports (`changeset-reviews/`, `plan-reviews/`), graded with Task 304's rubric | Below 0.20 | Drop the limit to 2 |
| 2 | The model cannot tell important from minor | Share of findings the agent flagged minor (not security, not designated) that the owner agrees are minor | A fresh owner sample of agent-closed phases; the status walk lists them as `AGENT-CLOSED` | Under 80 % | Withdraw the agent close; the limit goes back to an owner question |
| 3 | Extra rounds buy nothing | Escape rate of waived or agent-closed phases against re-reviewed phases | Task 304's escape method, run once escapes are validated and the E3/E4 windows are full | Waived/agent-closed rate at or below the re-reviewed rate | Lower the limit |
| 4 | Later rounds find latent defects | Share of later-round findings with a known rework class that hit old code rather than the previous round's fix | Task 304's `outcomes.tsv` method over new rounds | Over one half | Raise the limit |

### Alerting Rules
- None automated. The BACKLOG entry "Check the Task 305 round-limit inversion
  conditions" carries the check date.
- The retrospective's Step 6a reports every agent close by name, so each task shows its
  own.

## Maintenance Tasks
### Regular Maintenance Schedule
- **On the check date**: run the four measures above and record the results in the
  BACKLOG entry. If none holds, set the next date.
- **Per task**: the owner reads the `AGENT-CLOSED` lines in the retrospective. A dropped
  finding that should have been fixed is a sample for condition 2.

### Preventive Maintenance
- A change to the rule's conditions changes the glossary `round limit` entry and
  `limit_decision` in `.cwf/lib/CWF/TaskState.pm` in the same commit.
  `t/limit-decision-agreement.t` checks that the gate, the status walk, `control` and
  `validate` agree.
- Dead-code audit (see `.cwf/docs/dead-code-audit.md`) — periodic sweep using documented methodology.

## Incident Response
### Common Issues
- **`control` asks the owner at the limit with only minor findings open**: read the
  condition it names. `post-round-change` means content changed after the round, and
  `uncountable` means the rounds could not be counted. Both go to the owner by design.
- **`dropped` is refused**: write the "- lens-n: dropped — reason" Author Response line
  first. Below the limit, `dropped` is always refused.
- **`applied` is refused in g-**: a security or designated finding fixed in g- needs a
  round to review the fix, so it goes to the owner.

### Troubleshooting Guide
- **Symptom**: the status walk and `control` disagree on a phase.
- **Diagnosis**: run `t/limit-decision-agreement.t`; the readers share
  `limit_decision`, so a disagreement is a defect.
- **Resolution**: fix it in a task, and add the case to the agreement test.

## Documentation
### Runbooks
- The rule: `.cwf/docs/glossary.md`, `round limit` and `agent close`.
- Each step's action at the limit: `plan-review.md`, `security-review.md`,
  `checkpoint-commit.md`, `retrospective-extras.md`.

## Success Criteria
- [x] Inversion conditions recorded with measure, source, threshold and check date
- [x] BACKLOG entry carries the check date
- [ ] Check run on 2026-12-10

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- BACKLOG entry "Check the Task 305 round-limit inversion conditions" added
  (`qVjlKAWROY6unzmA43C9Ig`) with the date.
- TC-15, deferred from g-, now PASSes. A scratch check read both files and found:
  - the date;
  - four rows, each with all of its columns;
  - the FR14 thresholds;
  - the BACKLOG entry, which carries the date.

  The check is not committed to `t/`, because a task's own criterion is not a shipped
  gate. Its first run failed on a fixture fault: it expected the heading without
  `Task: `.

## Lessons Learned
A task's own criterion is checked by a scratch script, not a shipped test.
