<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 349
     Window start: a4ff7c8e4fa3f413e8552976257aa57c6cc68a54   Run key: a4ff7c8e4fa3-1798487978
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; every line of a round carries its run key in the label (Correct)
- step-back: no — one slip in round 2's fix, which dropped the key from the label. The source of the rounds and the single form both hold; reversal: none

I read the plan, b-, the alignment set, the changeset, my previous report, `alignment-review.md`, `standing-requirements.md`, the `flag` glossary entry, the relevant parts of `plan-review.md`, and TC-Q. For the reworked producer lines I followed the current code in `security-review-changeset`, `CWF::TaskState` and `CWF::ReportPreserve`. I did not open the three source-history artefacts, because the current code settled the questions. The alignment set has one defect (`central-template-pool`, `applies-when-truncated`). The visible part of its condition is not met by this plan.

**Previous findings**
- misalignment-1 (rounds listed from a different source): fixed. `previous_round` gets its rounds from `_round_count`, whose `runs` holds every sealed review round of the phase, oldest first, with an undefined record where one does not read. That supports each case the plan lists. A waiver does not shorten the list.
- misalignment-2 (format and wording of `classify_report`): the format is now the returned value. The new wording leaves one gap, finding 1 below.

**What aligns**
- One read answers both sets of lines, and the existing classifier is reused, so there is no parallel implementation.
- FR4's procedure and FR5's rule each have one home, and other files point to them. The `flag` entry already claims to be the one statement of when to raise, so FR5 belongs there.
- The two limits that the FR4 exception changes are both in the one `plan-review.md` paragraph the plan names.
- TC-Q's check is reused for AC1 rather than adding a new one.
- Hashes are refreshed in the same commit, as `.cwf/docs/conventions/hash-updates.md` requires.

## Findings

1. **A missing earlier report does not say which round it is missing from**

   Where: "How the reviewer gets the earlier reports", the format block and first bullet, with the `ReportPreserve.pm` item under "Files to Modify".

   - `classify_report` adds `(run key <key>)` only when it returns a path. Its two "not supplied" reasons carry no key.
   - With several rounds listed, a missing report prints as `earlier_round_report[security]: not supplied: no preserved report for this lens at that round`. "That round" refers to nothing on the line, and two rounds missing the same lens print identical lines.
   - FR4 requires the reviewer to name any report that is missing. It could only infer the round from the neighbouring lines. The plan already puts the run key on the line for an unreadable round, so this case is inconsistent with that one.
   - Fix: put the run key in the label the producer prints, for example `earlier_round_report[<run key> <lens>]: <value>`. The producer has the key for every listed round, and "that round" then has something to refer to. The value stays exactly what `classify_report` returns. e- should cover a missing report with two earlier rounds.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: when an earlier round's report is missing, the new line names the reviewer but not the round, because the reused classifier gives a run key only with a path; the reviewer is required to name missing reports, so the printed label should carry the run key
```