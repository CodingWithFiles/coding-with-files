# Make privacy acceptance quick and lasting - Maintenance
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2

## Goal
Say what must be kept in step with the owner's answers to privacy findings, and how to find the cause when an answer
does not take effect.

## Monitoring Requirements
Nothing runs by itself. The hook's own result says what was recorded, or why nothing was. Running
`cwf-privacy-accept` at a terminal names a fault in the ledger, even with nothing to answer.

## Maintenance Tasks
No scheduled task. When one of these changes, look at the other:
- **The wording of a question**: `CWF::Privacy::note_wording` is the one home. The question check, the hook and the
  terminal form all compare with it. The names of the choices are repeated in `CWF::ToolCheck::Plugin::OwnerTap`, and a
  test compares the two.
- **The scope for one message**: several places match its form, and the tests of a message's answer fail if one is
  missed.
- **The parts of a commit message that git drops**: the message's hash leaves out what git leaves out. A change there
  makes answers for one message stop matching, so the finding is asked again.
- **A new place that asks about findings**: go through `CWF::Privacy::ask_lines`, which leaves the note that an answer
  needs.
- **A new caller that lets an accepted line past review**: pass `whole => 1` to `acceptance_vouch`, so that a reason
  nobody read is not let through.
- **The harness's form of a question or its answer**: the hook records nothing for a form it does not know. Only a live
  answer shows the real one.

## Incident Response
### Common Issues
- **"No privacy finding is waiting".** The note is missing, or another refusal replaced it. Run the stopped step again.
  In a linked work tree the owner answers at the terminal.
- **The question is refused before it is shown.** The text from "Privacy finding" on was not copied whole, or the
  reason is over 500 bytes.
- **The finding comes back after `Just this once`.** The message was changed, or the text is now in another file.
- **The acceptance ledger is not trusted.** The owner enables the sandbox and runs `cwf-claude-settings-merge`.
- **A closure or squash refuses an accepted line.** The ledger lacks that exact line. The owner removes it from the
  record and answers the finding again.

## Known Limits
- An answer for a message covers that message exactly. A history rewrite that changes the message needs a new answer.
- The ledger is per computer: another clone's acceptances are not vouched for there. A shared key for the project is a
  separate backlog entry.

## Success Criteria
- [x] The diagnostic is named
- [x] What to look at when related code changes is stated
- [x] Common issues have a way to a cause

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Nothing further to maintain. No follow-up entry comes from this phase.

## Lessons Learned
The question's text is read by three programs and one person, so its single home matters more than its wording.
