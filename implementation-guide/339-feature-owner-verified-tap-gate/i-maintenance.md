# Owner verified tap gate - Maintenance
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for Owner verified tap gate.

## Monitoring Requirements
Nothing runs between questions, so there is nothing to alert on. Every waiver given by a tap says so in its commit message
(`Given by the owner's tap on a question.`), so `git log` lists them.

The gate rests on two things that Claude Code does and CwF cannot check: it passes on an answer the agent filled in, where
the check before the question sees it, and it honours the refusal. When a Claude Code update changes the question tool,
send one question with its answer filled in (TC-12). If the owner sees it, or an answer comes back, stop using taps.

## Maintenance Tasks
None on a schedule. To add a command to the list:

1. Add its exact pattern to `@RUNS` in `OwnerTap.pm`
2. Deny the agent its direct form in `TrustFiles.pm`
3. Add a sample to `t/owner-tap.t`, which fails without steps 2 and 3
4. If it can hold a space inside a word, change how the command is split

## Incident Response
### Common Issues
- **Yes, but nothing ran**: the agent is told why. If it is told nothing, the hooks are not loaded: run the settings merge
  and start a new session
- **The output says that `HEAD` moved**: something was committed after the question. The agent gets a fresh line and asks again
- **The run stopped at its time limit**: the signing key waited for a passphrase or a touch. Type the command instead
- **The agent is told that the command may or may not have run**: the hook itself failed. `workflow-manager control` shows
  where the task stands
- **A tap question is refused again and again**: the refusal names the rule. The form is in `security-review.md`,
  "Putting an owner choice"

## Success Criteria
- [x] What the gate rests on can be checked again
- [x] Likely problems have an answer

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The check and the answers are described above.

## Lessons Learned
None.
