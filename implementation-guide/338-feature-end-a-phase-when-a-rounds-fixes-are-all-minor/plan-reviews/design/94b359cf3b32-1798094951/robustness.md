<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 338
     Window start: 94b359cf3b32e6002981523a1fa8559961c3a6d8   Run key: 94b359cf3b32-1798094951
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; a reviewer with findings and no flag gives a reason too. Corner case: the lost record then falls under the missing-flag case, with no new check for a deletion (Correct)

I checked the design as it now stands against:
- `limit_decision`, `_limit_decision`, `owner_question`, `finding_resolution_refusal`, `_round_count` and `phase_review_audit` in `TaskState.pm`
- `_closure` in `Seal.pm`
- `control`, the status walk and `agent_closed_note`
- `_findings_numbers` and `author_response_region`
- the phase set of every task type

Last round's three findings are all applied in the text, and the fixes hold:
- **Missing flag:** it now routes to flagging and not to a fix round. A raised or invalid flag is still found first, because the existing checks run in that order.
- **Phase with nothing applied:** it no longer gets a false notice.
- **Grade late in a line:** it is now read. A quoted example costs at most one more round.

Other edges that are sound:
- After a waiver there are no counted rounds, so a waived phase gives no reason and no notice.
- Every task type has `g-` after `f-`, so a reviewed phase always follows a close under this rule.
- If the newest review seal does not pass, `_closure` still falls back to today's rule.
- The count check already guarantees that each finding's heading is found, so dropping the "cannot be found" answer loses nothing.

One gap remains, in how a changed record is reported after the close.

I did not read the supplied history of `phases.md`. The plan cites that file only for its status values, and nothing here turned on it.

## Findings

1. **If the flags record is lost after a close below the limit, the reviewers get no notice.**
   - Where: D1 ("It carries none when nothing was applied") against D4 ("When a record changes after the close, by damage …").
   - Problem: a deleted `resolutions` file is not "a record that cannot be read". `resolutions_read` answers `resolutions-absent`, and `_limit_decision` treats that as no flags. The check that tells a deletion from "never written" (`known_to_git`) is skipped under `records_only`, which is how `agent_closed_note` calls the decision. With no flags, nothing reads as applied, so D1 gives `not-at-limit` with no reason and D4 prints nothing. Losing every `applied` flag, with a reviewer's findings left unflagged, ends the same way.
   - Effect: a phase that closed with unreviewed fixes sends no note at all to the next reviewers, where D4 promises `undetermined`. At the limit the same loss gives `flags-pending`, so the note is printed there. D4 itself says that no changeset shows such an edit.
   - Fix: narrow D1's exception. The answer carries no reason only when nothing was applied and every reviewer with findings has at least one flag. A finished phase that closed by today's rule meets that, since `finding_resolution_refusal` refuses a reviewer with no flag, so last round's false notice does not come back. For an open phase the reason is a missing flag, and `control` gives the same "record a flag" line as today. Add a test that removes the flags record of a phase closed below the limit and expects `note agent-closed undetermined`.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: if the file of finding flags is deleted after a phase closes below the round limit, the decision reads it as nothing applied, so the next reviewers get no notice that the phase's fixes are unreviewed; a reason is needed whenever a reviewer with findings has no flag
```