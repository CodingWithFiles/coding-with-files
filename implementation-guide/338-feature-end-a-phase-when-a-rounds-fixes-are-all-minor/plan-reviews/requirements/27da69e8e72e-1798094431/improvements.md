<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 338
     Window start: 27da69e8e72e0bf6bde225d2eb16e733d5128969   Run key: 27da69e8e72e-1798094431
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; Simple: the author's weight is important when the reason starts with that word, and otherwise does not count; only the reviewer's grade line can be there and unreadable
- step-back: no — the change removes one state and one sentence from FR2 and leaves its shape; reversal: robustness-2 of round 2

## Scope read

I read these in full:
- the plan under review
- `a-task-plan.md`, the only written prior plan
- the changeset
- my lens's previous report

Prior lens review: absent, no previous reviewed phase. I did not open the `phases.md` history: the plan cites that file only for status values.

Code and docs checked:
- `owner_question`, `_at_limit` and `limit_decision` in `.cwf/lib/CWF/TaskState.pm`
- `workflow-manager.d/control`
- the judged-weight check in `cwf-record-finding-resolution`
- `author_response_line` in `.cwf/lib/CWF/ReportPreserve.pm`
- "Weighing a finding" and "Author findings" in `plan-review.md`
- the glossary entries from round limit to security finding
- the `note agent-closed` text in `security-review.md`

## Last round's finding

It is met: FR2 now says no grade is read from a privacy report, and AC3 tests a stray one.

## Premise and size

The task should be built, and FR1 to FR3 remain close to the smallest set.
- **FR1** is a new way to reach the existing `agent-close` answer, which `owner_question` already turns into "commit, then fix".
- **FR3** is mostly met already. The `note agent-closed` line carries the phase and the run directory, so AC4's "sends them to that round's applied findings" needs wording, not a new field.

I weighed one simpler option: make the exemption purely a written rule, with no code. It loses, because the closure gate would still refuse the commit.

## Findings

1. **"Never written" and "there but unreadable" cannot be told apart for the author's own weight**

   Where: FR2, first sub-point ("a weight that is there but cannot be read… When it is the author's own weight, writing it properly is enough"), and AC3 ("when either weight is there but is neither important nor minor", against "when neither was" written).

   The author's weight has no field of its own. It is the first word of the free-text reason in the Author Response line (glossary, "important finding"). A line such as "applied — FR2 requires…" has a first word that is neither `important` nor `minor`. That is an unwritten weight, but a reader sees exactly what it would see for a malformed one. `cwf-record-finding-resolution` line 265 has one test for both cases (`!~ /\A(?:important|minor)\b/a`). AC3 asks for opposite answers to them: close for one, another round for the other. The design would have to invent a third state and a way to detect it.

   The case is real but uncommon. In the files of Tasks 320 to 338, 1548 of 1608 `applied` lines start with one of the two words. The other 60 do not; the 50 I looked at are all ordinary prose with no weight, not misspelt weights.

   What to do: give the author's weight two readings. It is important when the reason starts with that word in any letter case; otherwise it does not count against the finding. Then:
   - Limit "there but cannot be read" to the reviewer's grade, which has its own `Grade:` line, so absent and malformed do differ there.
   - Drop the "writing it properly is enough" sentence.
   - Change AC3's "either weight" to "the reviewer's grade".

   This follows the owner's words (minor unless there is a conflict), and the flag helper already warns when the word is missing.

   What is lost: a misspelt "important" from the author would not hold the phase open by itself. The reviewer's grade still would, and the helper's warning still shows. This narrows text added after the last round, so the author should name that finding when settling this one.

   The alternative is to treat any missing author weight as unreadable until it is written. It is equally simple and stricter, but it contradicts "a weight that was never written does not count" and AC3's "when neither was".

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the author's weight is just the first word of a free-text reason, so a missing weight and a malformed one look the same, yet the requirements ask for opposite outcomes; only the reviewer's grade line can support that distinction
```