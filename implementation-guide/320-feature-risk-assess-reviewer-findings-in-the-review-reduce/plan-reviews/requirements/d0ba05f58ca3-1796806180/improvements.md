<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 320
     Window start: d0ba05f58ca359debb1c12022c67d7096465858c   Run key: d0ba05f58ca3-1796806180
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — FR7 warns rather than refuses, per a-'s lenient-first constraint; the discriminator, NFR5's old-records bullet and the f-/g- constraint are gone (Simple)

**Inputs.** I read all of `b-requirements-plan.md` and `a-task-plan.md`, the one earlier plan file, marked written. I read my previous-round report (`plan-reviews/requirements/c496e6143eb1-1796805924/improvements.md`), and its marker names the improvements lens. From the changeset I read the whole file. It touches only `b-requirements-plan.md`, so there is no code to apply the changeset rubric to. I did not read the two `plan_source_history` artefacts because none of my findings depend on those files' history. The plan_source_history entry "the five round-2 report paths" is not supplied (the path is not tracked at HEAD), and I did not need it. I checked the plan against the current text and code:
- `.cwf/docs/skills/plan-review.md` § "Weighing a finding" (lines 884–935)
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` (lines 190–258)
- every caller of `author_response_line`, found by grep (`.cwf/lib/CWF/ReportPreserve.pm` and three tests)

**Last round's findings.** Both are in the current file. FR1 now names only the objectives the fix moves, by the owner's decision. AC1 is cut to "FR1–FR6 hold in the rule's text". FR2 still restates weighing step 4 ("names what it could break"), but the added "a generic risk is not a reason" gives it new content, so I don't raise it again.

**Overall.** FR1–FR6 are about as small as the owner's explicit asks allow. One finding remains: FR7, NFR5 and AC3 ask for backward compatibility that no code path needs.

## Findings

1. **FR7, NFR5 and AC3 protect old records from a check that never re-reads them.** FR7 requires that "records written before this task ... are still accepted; the design names how they are told apart or tolerates both forms", and adds a clause on which form this task's own `f-`/`g-` rounds use. NFR5 requires that old records "in every format still read, validate unchanged". AC3 asks for tests showing "every existing task's records still accepted".
   In the code, the Author Response line is read only by `cwf-record-finding-resolution`, at the moment a finding is flagged. That covers the `declined` check (lines 222–239) and the step-back check (lines 192–219). The only other caller of `author_response_line` is `CWF::ReportPreserve` (the privacy fix region). No validator or closure gate re-parses Author Response lines that are already committed. A record already flagged therefore never meets the new check, so there is nothing to tell apart. The only exposure is a round that is open when the helper changes, where findings are not yet flagged.
   - Simpler: a- already names an alternative in its constraint "Guide, don't hamstring: detection starts lenient". Make FR7's new check a warning, not a refusal. A warning cannot block an in-flight round, so the old-versus-new discriminator, the clause on this task's own `f-`/`g-` form, and the "Constraints" line tied to it all go. AC3 becomes: a test shows an incomplete line warned and a well-formed line accepted. NFR5 is cut to its second bullet (integrity and security refusals unaffected).
   - Trade-off: an author can ignore a warning, so the check proves less. But a format check only proves that the part is present, not that the weighing is good. The owner can still see every line, and a- asked for lenient detection first. This trades a little `Correct` (enforcement strength) for `Simple`/`Efficient`: no grammar version, no discriminator, no test over all tasks' records. If design still wants a refusal, the requirement should at least narrow to "rounds open when the helper changes", not "records written before this task".
   Grade: Efficient, minor

```cwf-review
state: findings
findings: 1
summary: the new completeness check must tolerate old records, but nothing re-reads committed resolution lines after flagging; a warning-only check per the task plan's lenient-first constraint drops the old/new form discriminator and its tests
```