<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 320
     Window start: 8733271e6a5151c6497b39ef5df2000eb7c2924f   Run key: 8733271e6a51-1796808938
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- step-back: no — both findings are the wording and width of last round's one-branch fix, not a recurring class; reversal: none
- robustness-1: applied — minor; a misleading opener invites ignoring a warn-only check, for a one-string change (Useful)

## Robustness review: implementation-exec, Task 320 (round 2)

The prior-round input is the robustness report for run `059e8fe9cb87-1796808545`, and its marker names this lens. Its one finding was that an `applied` flag was accepted silently when the response line named another verb. That is fixed in this changeset, and a test case covers it.

**What I checked**

- **The response line is now read once** (`.cwf/scripts/command-helpers/cwf-record-finding-resolution`, changeset lines 154–160). It is read for both `applied` and `declined`, before every refusal that uses it.
  - That read cannot die. `preserved_report_path` returns undef for a bad lens or path (`.cwf/lib/CWF/Common.pm:809`). `read_bytes` returns undef. `author_response_line` returns a cause for undef octets or bad UTF-8 (`.cwf/lib/CWF/ReportPreserve.pm:1163`).
  - Hoisting the read changed no refusal. The `declined` refusals still check `$line` and its verb, reason and objective, in the same order. The security refusal still fires before the line is looked at.
  - A `privacy` `applied` flag now also reads the report even though the weight check skips privacy. That read is harmless and cannot fail, so it is not a finding.
- **The new verb branch** (changeset lines 177–180). The ternary is guarded by `!$line` first, so `$line->{verb}` is never dereferenced on undef. The branch only matters for `applied`, because a `declined` line with another verb is refused earlier. It is shared code, though, so it is not a guard that can never fire. It sets `$weight_why` only. The warning still prints after the record is written and staged, so the flag is warned about and never refused.
- **The test** (`t/limit-decision-agreement.t:893–895`). It writes a `declined — minor; …` line, then flags `applied`. Without the verb branch, a weight word is present and no warning would fire, so the case really tests the new branch. It checks only the generic warning pattern, not the cause text, which is fine.
- **The doc move.** `##### Author findings` produces the `#author-findings` slug. The two links to it (`.cwf/docs/glossary.md:1543` and `plan-review.md:938`, "below") both resolve, and the link from question 7 back to it fits the text.

## Findings

1. **The verb-mismatch warning says the line has no judged weight when it does have one.**
   The warning text at changeset lines 317–319 of the helper (unchanged) always opens with `<finding> has no judged weight (<cause>)`. The new cause from changeset line 178 fires when the line *does* carry a weight but names another verb. In the tested case the author gets "robustness-1 has no judged weight (the line says 'declined', not applied)" about a line that begins `minor;`. The suggested fix in the same warning (rewrite the line with `applied`) is right, so no wrong action follows. But the first clause misstates the problem, and an author who checks the line and sees `minor` may conclude the warning is spurious and ignore it, which this warn-only check depends on not happening. Possible fixes: a neutral opener such as `<finding>'s Author Response line is incomplete (<cause>)`, or a separate message for the verb case. Either is a one-string change and the existing test pattern would need the same edit.
   Grade: Useful, minor

```cwf-review
state: findings
findings: 1
summary: the verb-mismatch fix holds and cannot fail (one read, nil-guarded, warn-only, tested), but its warning opens by saying the finding has no judged weight when the line carries one and only names the wrong verb
```