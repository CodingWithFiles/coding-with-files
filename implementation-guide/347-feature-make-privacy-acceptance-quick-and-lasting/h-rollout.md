# Make privacy acceptance quick and lasting - Rollout
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Define how the new way to answer a privacy finding reaches CwF's users, and how it is undone.

## Deployment Strategy
- **Strategy**: with the next CwF release, by `cwf-manage update`. No setting switches it on.
- **Rationale**: scripts, hooks and docs are read at each use. The two privacy reviewers and changed skills may need
  a new session to be seen.

### What changes for an owner
- In Claude Code a privacy finding comes as a question with `Always fine`, `Just this once` and `No`. The answer is
  the acceptance: nothing is pasted or confirmed again.
- At a terminal, `cwf-privacy-accept` with no options goes through the findings of the last refusal, lists every
  answer, and asks for one confirmation. The options that named a finding or every path are gone.
- `Always fine` covers every file, at any depth, and every commit message.
- One flagged commit message can be let through as it is.
- An accepted line no longer counts as unreviewed work, provided that the owner's ledger holds it.
- The agent can no longer name the accept command in its shell.

### What does not change
- Entries already recorded keep the meaning they had. One recorded with `*` still covers top-level files only: its
  finding is asked once more, and `Always fine` then lasts.

### Pre-Deployment Checklist
- [x] Code review completed: two rounds in f-, two in g-, the last one clean
- [x] All tests passing
- [x] `cwf-manage validate` reports no violation
- [x] The hook answers within its time limit
- [x] The live answer by the owner went through
- [x] Documentation updated

## Rollout Plan
1. The owner fast-forwards `main`. This repository then uses it from its next task on.
2. The next release carries it to other projects.

## Monitoring
None is automatic. Signs to look for: a finding answered `Always fine` that comes back; an answer that the hook says it
did not record; and a review report that states a private fact.

## Rollback Plan
- **Trigger**: an acceptance that hides a finding its owner did not answer, or answers that are not recorded.
- **For one acceptance**: `cwf-privacy-accept --revoke=<id>`, and the owner removes its line from the record.
- **For everyone**: revert the task's one commit on `main`. Entries for files then work as before. An entry for one
  message is read as a path that matches nothing, so its finding is raised again: the safe side.

## Success Criteria
- [x] Deployment path and its effect on owners stated
- [x] Rollback stated, for one acceptance and for everyone

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
This repository already ran the changed commit check, hook and closure gate for its own commits, the live answer
included.

## Lessons Learned
Old entries are left alone, so the one repeated question for a `*` entry has to be announced here.
