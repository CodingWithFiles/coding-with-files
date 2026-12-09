# Verify owner review decisions from transcript - Maintenance
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: b88af24f71e0579c8fc19814fdee07b1ec31a274

## Goal
Define ongoing maintenance, monitoring, and support requirements for Verify owner review decisions from transcript.

## Monitoring
- **`--dialog` refusals.** Each names one kind on stderr. `shape` or `unrecognised`
  on an ordinary answer means the harness changed the transcript format: the check
  fails closed, and the owner route covers decisions until it is fixed.
- **`not-adjacent` and `no-question` (exit 6).** Expected occasionally (a stray call
  between the answer and `--dialog`, a rewind, `/compact`). A run of them in normal
  use means the procedure or the agent's habits need attention, not the code.
- **Owner-route records** (`path owner-route`) where a dialog was possible: a sign the
  dialog route is being bypassed or is failing quietly.

## Maintenance Tasks
- **On each Claude Code update that touches the transcript**, run a decision through
  the dialog once. The relied-on fields are listed in `CWF::OwnerDialog::_summary`
  and pinned by `t/owner-dialog.t`; update both together.
- **After any change to the deny lists** (`@TRANSCRIPT_DENIES`, `@OWNER_SCRIPT_DENIES`
  in `CWF::Privacy`), run `cwf-claude-settings-merge` and start a new session; the
  check reads the settings files, not the running session.
- **`$MAX_TAIL` (1000)** bounds the decode after the latest question. Raise it only if
  real adjacent answers ever need more records between answer and call.
- **Decoder**: Cpanel::JSON::XS or JSON::XS when installed, else JSON::PP. Both paths
  are tested; a new XS version whose booleans `JSON::PP::is_bool` rejects fails closed
  (`shape`).

## Common Issues
| Symptom | Cause | Fix |
|---|---|---|
| exit 5, `control absent (deny-missing)` or `(sandbox-off)` | settings not merged, or merged in a running session | `! .cwf/scripts/command-helpers/cwf-claude-settings-merge`, then a new session |
| exit 5, `hook-unregistered` | the Bash tool-check hook is not registered for Bash | same as above |
| exit 6, `not-adjacent` | a tool call ran between the answer and `--dialog` | ask again, then run `--dialog` as the next call |
| exit 6 twice | the dialog cannot be proved here | relay the owner route it prints; the owner runs it with `!` |
| exit 5, `not-answered` | free text, a timeout or a decline | the owner answers again with an option, or uses the owner route |
| exit 1 after a verified answer | the write refused (stale artefact, unusable round record, rejected reason) | report the stderr line to the owner and stop |
| a Bash command is denied naming the owner route or a transcript | the TrustFiles rule | reword text; for a commit message use `git commit -F <file>` |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Monitoring signals, maintenance triggers and the common refusals with their fixes are
recorded above. Nothing needs scheduled work; the trigger for upkeep is a harness update
that changes the transcript format.

## Lessons Learned
None.
