<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 338
     Window start: 02f17e878d98aa85e785b5e80eaa9acc6bad1261   Run key: 02f17e878d98-1798094816
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; control asks for the missing flags first. Corner case: one flag per finding as the rule for every round would remove the state, but it would also reopen phases that closed on one flag per reviewer (Correct)
- robustness-2: applied — minor; a missing flag gives a reason only when something was applied. Corner case: this makes the case smaller, and the rest of it is a round with an unreadable count (Correct)
- robustness-3: applied — minor; a grade written later in a line is read too, when an objective follows it. Corner case: no form is listed by its marks, so a new kind of mark needs no change (Correct)

I checked the design as it now stands against these parts of the code:
- `limit_decision`, `owner_question`, `finding_resolution_refusal` and `phase_review_audit` in `TaskState.pm`
- `_closure` in `Seal.pm`
- `control`, the status walk and `validate`
- `agent_closed_note`
- `author_response_line` and `_findings_numbers`

I also searched the kept reports for grades written in odd places.

Last round's three findings are all applied in the text. The core holds up:
- Every failure below the limit falls back to another round.
- The digest check stops a later edit from lowering a grade.
- A damaged record now shows as `undetermined`.
- Excluding `j-` and `g-` below the limit is safe.

What remains is at the edge where today's per-lens rule and the new per-finding rule differ.

## Findings

1. **A half-flagged round is told to run another round, when flagging the rest could close the phase.**
   - Where: D3, and `control`'s fix-round line in Interface Design.
   - Problem: `finding_resolution_refusal` (`./.cwf/lib/CWF/TaskState.pm`, lines 2719-2728) needs only one flag per lens unless the round holds a decline. Suppose a lens has three findings, one flagged `applied` and two unflagged. Below the limit the decision is `not-at-limit`, and today's rule gives route `fix`.
   - Effect: `control` would print "apply the fixes, then re-run Step 8 (fix round): robustness-2 has no flag". An author who follows that makes the fixes, and the closing commit then refuses to close the phase. The missed flag costs the round this task is meant to save. At the limit the same state correctly says to flag first.
   - Fix: when the reason is a missing flag, `control` gives the existing "record a flag for each finding" line, not the fix-round line. For example, `not-at-limit` carries the unflagged labels and `owner_question` tests them before route `fix`. Add the case to the tests for AC5's "still to flag" kind.

   Grade: Correct, important

2. **A phase properly closed with nothing applied can be reported as `undetermined`.**
   - Where: D1 ("unless every finding is settled with nothing applied") and D4, first bullet on changed records.
   - Problem: the same per-lens rule lets a phase close today when each lens has at least one flag and all its flags are `backlog`, even if other findings have none. That round is not "every finding settled", so the decision carries a reason. `agent_closed_note` then prints `note agent-closed undetermined` and tells reviewers to treat every fix in that phase as unreviewed, though no fix was applied. AC6 says closed phases read as before.
   - Fix: carry a reason for a missing flag only when the round also has an `applied` flag. Keep the reason for a raised flag and for a record that cannot be read, since D4 relies on both.

   Grade: Correct, minor

3. **A grade at the end of a paragraph still reads as "never written", and the planned check will find some.**
   - Where: D2, the grade-line bullet and "Checked in the implementation".
   - Problem: only a line that starts with "Grade" counts. Three applied findings in Task 312.2's requirements round end their paragraph with the grade instead: `./implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/e688543bfc84-1795546406/best-practice.md`, lines 28, 30 and 32. So the check cannot "show that none has a grade in a form the reader misses". The design does not say what to do then. A future "… Grade: Correct, important" written this way would let the phase close.
   - These three are early reports with weights such as "moderate". I found no later ones, so the risk is low.
   - Fix: also treat `Grade:` followed by one of the four objective names, anywhere in a line of the finding, as a grade line. A quoted example then costs at most one more round. Otherwise, name this form as an accepted miss and reword the check's claim.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: when a lens has one applied flag and other findings unflagged, the next-step command says to fix and run another round instead of flagging the rest, wasting the round this rule should save; also a false unreviewed-fixes notice where nothing was applied, and grades written at the end of a paragraph are missed
```