<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 349
     Window start: a4ff7c8e4fa3f413e8552976257aa57c6cc68a54   Run key: a4ff7c8e4fa3-1798487978
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; as misalignment-1 (Correct)

I checked the current plan against `b-requirements-plan.md`, `previous_round` and `_round_count` in `CWF::TaskState`, `classify_report` and `previous_round_disposition` in `CWF::ReportPreserve`, the printing site in `security-review-changeset`, and the tests that pin the wording.

The three findings of the previous round are addressed in the plan as it stands:
- Every launched reviewer gets a line, so clean rounds no longer leave the input empty.
- The values shown are the ones `classify_report` returns.
- The trial copies' paths must name files in the copy, and Step 1 opens each.

The new source of the rounds holds up:
- `_round_count` returns every review seal of the phase, oldest first, and a waiver does not hide earlier ones.
- A damaged round is kept with an undefined record, so the "record does not read" line can be produced with its run key.
- An uncountable phase and an empty one are distinct answers, as the plan needs.
- Both test files that pin the two reworded reasons (`t/v22-rounds.t`, `t/plan-round-resolve.t`) are in the plan's list.

I did not read the `plan_source_history` artefacts, because the finding turns on current code. I ran no trial case.

## Findings

1. **A missing report's line does not say which round it belongs to**
   - Where: "How the reviewer gets the earlier reports", the line form and first bullet; also the `ReportPreserve.pm` entry in "Files to Modify".
   - What is wrong: the line is now `earlier_round_report[<lens>]: <value>`. `classify_report` puts the run key only in the value for a report it found. Its `not supplied` values carry none, and the plan adds the key only to the line for a round whose record does not read. The reworded reasons say "that round", but nothing on the line says which round that is.
   - Effect: from round 3, two rounds can give identical lines for one reviewer. The misalignment reviewer must name each missing report, and could name only the lens. It would have to infer the round from line order, which fails when a whole round has no found report to anchor it.
   - Fix: put the run key on every line that belongs to a round, for example by having the producer append ` (run key <key>)` to a `not supplied` value, as the found form already has. Add a test in `t/v22-rounds.t` with two earlier rounds that each lack a report for the same reviewer.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the new per-reviewer line for an earlier round carries its run key only when the report was found, so from round 3 a missing report cannot be tied to its round, though the reviewer is told to name every missing one
```