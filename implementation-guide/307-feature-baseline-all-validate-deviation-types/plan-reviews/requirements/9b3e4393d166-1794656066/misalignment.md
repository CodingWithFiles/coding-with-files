<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 307
     Window start: 9b3e4393d166f6b59bb67750134fe4c8845b01ec   Run key: 9b3e4393d166-1794656066
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — Context names CWF::WarningBaseline as the layer whose record shape and parse are widened; AC12 adds its caller-contract comment; AC10 adds t/warning-baseline.t passing on task-keyed records.

Misalignment review (round 3) of /home/matt/repo/coding-with-files/implementation-guide/307-feature-baseline-all-validate-deviation-types/b-requirements-plan.md.

**What I checked.** I read the plan as it stands now and compared it with three files:
- /home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage (`log_msg`, and the validate report lines at 1011–1202 and 1295–1327)
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/PhaseBaseline.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/WarningBaseline.pm

Three alignment-set entries apply: the glossary, standing-requirements and hash-updates. The standing requirements are still verbatim. Both glossary entries the plan names exist ("phase-set approval" at line 1435, "phase baseline" at 1452). The set has 1 defect (central-template-pool's applies-when is truncated), which does not affect this plan. In the changeset, the only file in scope is this plan; the rest are excluded plan-reviews and derived stubs, so there was no code to review.

**Last round's findings, checked against the current file.**
- misalignment-1: FR4 now says the new line replaces Task 287's count line, and AC3 checks that the old line is gone. FR4 keeps the `[CWF]` prefix, and that is correct. `log_msg` (cwf-manage line 46) prints `[CWF] ` before every stdout report line, so `[CWF] validate: BASELINE - …` is the printed form. My last round was wrong to call it the stderr prefix. The new `BASELINE` section token is reasonable, since the line covers every kind.
- misalignment-2: done. FR11 is now an outcome and points to the changeset helper's `note` records.

## Findings

1. **The plan never names CWF::WarningBaseline, the generic layer it widens. That module's own contract forbids approvals kinds, and AC12 does not list it for update.**
   - Where: FR2, OD1, NFR3, AC12.
   - What's wrong: Task 287 split the baseline into two layers. PhaseBaseline.pm holds what is specific to validate. WarningBaseline.pm (lines 3–18) holds the matching and the record shape: `{ kind, task, item }`, where `task` is a full task-path and `item` is one scalar, and `parse` rejects a "bad task". FR2 needs two things that shape lacks:
     - a subject that can be a repository file;
     - items with several parts (approved set plus type; file, key and new-key-set; file plus reason).

     Both are changes to that shared record shape, but the plan cites only PhaseBaseline.pm. Also, WarningBaseline.pm lines 12–15 say: "THE CONTRACT A CALLER SIGNS: never declare an integrity, security or approvals kind baselinable". OD1 breaks that contract. AC12 lists the NEVER-add comment in PhaseBaseline.pm for update, but not this one. Left as is, the shipped module would contradict what it does. A designer could also add a second record type alongside it rather than extend it.
   - What to do: in Context, name CWF::WarningBaseline as the layer being extended (record shape and parse), so design widens it rather than building a parallel one. Add its caller-contract comment to AC12's list, reworded to OD1's form (approvals that are not integrity lines may be declared). Have FR9/AC10 also cover /home/matt/repo/coding-with-files/t/warning-baseline.t still passing on task-keyed records.

```cwf-review
state: findings
findings: 1
summary: plan never names the generic warning-baseline module whose task-only record shape it widens, and that module's stated contract forbidding approvals kinds is missing from the list of texts to update
```