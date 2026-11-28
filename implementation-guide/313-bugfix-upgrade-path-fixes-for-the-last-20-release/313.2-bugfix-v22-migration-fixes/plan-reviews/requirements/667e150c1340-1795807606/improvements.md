<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 313.2
     Window start: 667e150c134092c99562c75af79f87671317d496   Run key: 667e150c1340-1795807606
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — NFR5 removed (AC3 cites FR3), NFR4 cut to the grants-nothing sentence, NFR2 cut to the continuation and one-path-per-line rule (Simple)

Improvements review: 313.2 b-requirements-plan.md (requirements), round 2

**Prior context:**
- I read the 313.2 a-task-plan.md in full. No parent-task entries were supplied.
- I read the prior-round improvements report (`.../plan-reviews/requirements/687cfb1755ff-1795791199/improvements.md`) whole. Its marker names the improvements lens.
- The changeset has one diff, and it is to this plan file only. There is no code in it, so no code rubric applies.
- I did not read the source-history artefact for `.cwf/docs/workflow/phases.md`. The plan cites that file only for status values, which is outside this lens.

**Last round's findings, checked against the plan as it stands:**
- improvements-1 is applied. FR1 now states the outcome ("whatever stdout is"). The Trade-offs line weighs the controlling-terminal read against the stderr-prompt alternative, and the owner has decided it.
- improvements-2 is applied. The duplicate FR1 and FR2 sub-bullets are gone.

**Code checks:**
- `owner_confirms` still tests `-t STDIN && -t STDOUT` (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2:232-235`).
- Report mode calls `write_record(..., 'report')` (line 177).
- `CWF::IO::read_stdin_line` exists (`.cwf/lib/CWF/IO.pm:325`), so NFR3's named home is real.
- Nothing under `.cwf/scripts` or `.cwf/lib` opens `/dev/tty` yet.

FR1–FR4 are each the smallest requirement that closes its defect, and each matches a recorded owner decision. FR3's extra branches (no record at HEAD, HEAD's record unreadable, planned items differ) each have their own case in AC3, so none is surplus. One minor finding.

## Findings

1. **Three NFR bullets restate an FR**
   - **NFR5** ("Report-then-write after a judgement commit succeeds end to end with no restore step") repeats what FR3 already requires, the second user story, and AC3's clause "a `--write` then writes the tree with no restore step". AC3 already cites both FR3 and NFR5.
   - **NFR4, second bullet, first sentence** ("No conversion drops a check the v2.1 record carried (FR4)") repeats FR4. Only the second sentence, the fails-verification-grants-nothing case that AC5 tests, is new.
   - **NFR2, first sentence** ("names a remedy that works when followed literally") repeats the remedy clauses in FR1 ("names the condition that failed and how to run so that it passes") and FR2 ("Following it literally keeps..."). The new content in NFR2 is the no-`\`-continuation rule that AC6 tests.
   - **What to do:**
     - Delete NFR5, and cite FR3 alone in AC3.
     - Cut NFR4's second bullet to its "grants nothing" sentence.
     - Cut NFR2 to the `\`-continuation and one-path-per-line rule.
   - **Trade-off:** nothing is lost, because every clause removed still lives in an FR or an AC. Each restatement is one more place to keep in step when c- rewords the behaviour. Keeping them would make the NFR section read as a full checklist, but at the cost of duplicate facts.
   - Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: NFR5, NFR4's first clause and NFR2's first sentence restate FR3, FR4 and FR1/FR2; the FRs themselves are minimal and match owner decisions
```