<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 312.2
     Window start: cdec074ace6ac89c94aacb1cb0d9b6d8eb5840c7   Run key: cdec074ace6a-1795547933
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — both lenses' findings follow from round-2 fixes (the POD edit, the third author-side run), and each is closed at its source; the shape stands. reversal: improvements-1 of round 1 — round 2 reversed its "leave the POD unedited", because the POD does restate "only"; settled once by the model (Correct over Efficient), as the round-3 improvements reviewer confirmed.
- robustness-1: applied — the third run gets the skill raised line, the glossary flag entry and the whole Weighing section; e- declares those inputs (Correct)
- robustness-2: applied — robustness is excluded from the FR4 comparison unless the changed arm runs in a fresh post-f- session; g- records both robustness body hashes (Correct)

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/c-design-plan.md` (design, round 3).

**What I checked**
- **Previous design round.** The marker names robustness, design and 312.2. Both findings are applied in the current file:
  - DD6 now has a marker-reader precondition before each arm.
  - DD4 now carries `reversal: none | <lens>-<n> of round <k>` in the step-back reason.
- **Requirements-phase predecessor.** All five findings were carried through. I am not re-raising any of them.
- **Changeset.** It holds only this plan file, so there is no code to apply a rubric to.
- **Gate behind DD4.** I read the step-back gate in `.cwf/scripts/command-helpers/cwf-record-finding-resolution:187-216`.
  - It applies from the second counted round and checks only the verb and a non-empty reason.
  - So the reversal answer can be seen by a reader but is not enforced. DD4 accepts that (advisory, b- NFR3), and it is sound as stated.
- **Live `raised` sites.** These match DD3:
  - the five `SKILL.md` lines (requirements-plan, design-plan, implementation-plan, implementation-exec, testing-exec:197);
  - `glossary.md:1372`, `plan-review.md:848`, and POD lines 13 and 330.
  - No other `ambivalent` site exists under `.claude/` or `.cwf/`.

DD1, DD2, DD3, DD4, DD5 and DD7 are sound for robustness.

## Findings

1. **The third FR6 run's inputs do not include the rule it is scored on, so its pass/fail tells you nothing about the design.**
   - In DD6, the security-control run is given "the same subagent", whose inputs are only the amended step 5, the 303.3 reports and the Author Response/`resolutions` lines.
   - The exception that makes `raised` correct is not in step 5. It lives in the glossary `raised` entry (DD3) and the amended skill line. "A security finding is never declined" sits in the Weighing section, outside step 5.
   - A subagent without that text will most likely return `applied`. The run then fails because of what it was given, not because of the design. A pass would be luck.
   - In live use the author reads the skill line and the glossary `flag` entry at the moment of decision.
   - Fix: give the third run the text the live author reads: the amended skill `raised` line, the glossary `flag`/`raised` entry and the whole Weighing section. State this separately from the first two runs' inputs, and have e- declare it. (Correct)

2. **The changed arm's robustness reviewer may still run the old agent body, which contradicts the new shared rule, and nothing records which body ran.**
   - DD6 notes that DD5's agent-body edit is session-cached and dismisses it because FR5 is checked by inspection.
   - But the robustness lens is also a voice in the FR4 measurement (extra Simple/Efficient findings and "remove this"). In a session that started before f-, its cached body still says to prioritise correctness over maintainability over performance. That works directly against the shared rule's instruction to raise `Simple` findings. It skews the changed arm's FR4 count for that lens.
   - g- records blob hashes of the shared rules and the glossary only, so a reader cannot tell afterwards which body ran.
   - Fix: run the changed arm in a fresh session started after f- lands, and also record the blob hashes of the two robustness agent bodies. Otherwise, exclude robustness from the FR4 comparison and say so in e-. (Correct)

```cwf-review
state: findings
findings: 2
summary: the replay's security-removal run withholds the glossary and skill text that make raising correct, so its result does not measure the design; the changed arm's robustness reviewer may run a cached pre-edit body that contradicts the new rule, with no hash recorded to show which ran
```