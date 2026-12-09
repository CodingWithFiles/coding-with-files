<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 320
     Window start: 469f707f29676f3c2a83a294715d1bfadfe32ab6   Run key: 469f707f2967-1796806574
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — D4's security route is a plain owner question with stop-and-wait; Putting an owner choice is used only for the round's re-review or waive, with the issue in `--reason` (Correct)
- misalignment-2: applied — the supersession also covers FR5's `is_security_finding` clause, and D5 adds one sentence to the glossary `security finding` entry (Correct)
- misalignment-3: applied — D1 says a transcript-verified record exists only for waive, re-review or defer; anything else is the author's account (Correct)
- misalignment-4: declined — minor; not real: Step 8a in every phase skill already says "the why goes in the report's Author Response block" for every flag, so `applied` lines are prompted and D6's warning is not noise; D6 now says so (Useful)
- misalignment-5: applied — superseded by improvements-1: one home, the phase file, so the author line no longer needs a second placement rule (Simple)

## Misalignment review: `c-design-plan.md` (design), Task 320, round 1

**What I checked**
- **Alignment set:** 18 entries, 0 dropped, 1 defect. The defect is a truncated `applies-when` on `central-template-pool`, which does not apply here. Four entries apply: `.cwf/docs/glossary.md`, `.cwf/docs/conventions/standing-requirements.md`, `docs/conventions/design-alignment.md` and `.cwf/docs/conventions/hash-updates.md`. The plan's Tests bullet covers hash refreshes.
- **Changeset:** it holds only `b-` and `c-` plan text, so there is no code for the changeset rubric.
- **Prior lens review (requirements, misalignment-1):** it was applied in `b-` (FR5 line ~101: "recognised by the existing `is_security_finding` test"). This design's owner decision then supersedes part of FR5. See finding 2.
- **Reuse that is sound:**
  - D6 extends the existing `author_response_line` call in `cwf-record-finding-resolution` (lines 225–238). It adds no parallel parser.
  - D3 keeps the existing `- <label>: <verb> — <reason>` grammar, which the parser at `.cwf/lib/CWF/ReportPreserve.pm:1173` accepts unchanged.
  - D4's non-finding `author-<n>` line follows the existing `step-back` precedent in the same block.
  - D5 edits the glossary entries (`flag`, `important finding`) whose text it contradicts.
  - D1 keeps the step-back question unchanged.
- **Dead-code plan-time heuristics:** no new module, knob or export, so none fires.

## Findings

1. **D4 routes an author-found security issue to a procedure that cannot carry it.**
   D4 sends the issue at the limit or in `g-` to `security-review.md` § "Putting an owner choice". That procedure covers only "waive or re-review a round, waive or defer an over-cap window". `--question` and `--dialog` take `--round` or `--window` and offer fixed options (`Waive round`/`Re-review`, `Waive`/`Defer`). None of them puts an issue to the owner, and nothing records the owner's answer about one.
   Fix: name the actual route. Either map it to an existing decision (for example, `Re-review` of the round that carries the fix, with the issue in `--reason`, once you have checked that `--question` accepts that round's state), or use a plain owner question with stop-and-wait, as `.claude/rules/cwf-owner-questions.md` requires. Drop the "Putting an owner choice" link unless the first option is chosen.
   Grade: Correct, important

2. **The owner decision supersedes only part of b- FR5, leaving a clause no design meets.**
   The design supersedes FR5's "gets a security designation". But FR5 still says the issue "is recognised by the existing security-finding test (`is_security_finding`)". That clause was added in response to the previous round's misalignment-1. Under D4, `author-<n>` is never flagged, so `is_security_finding` never sees it. The glossary's `security finding` ("the one test") and D4's routing then give two statements of how a security issue is protected.
   Fix: list the `is_security_finding` clause in the supersession too. In D5, add a sentence to the glossary `security finding` entry saying that an author-found issue is protected by routing (D4), not by that test.
   Grade: Correct, minor

3. **D1 cites Task 319's transcript-verified record as evidence for owner decisions it does not record.**
   Task 319 (`security-review.md` § "Putting an owner choice") verifies only round and window dispositions. The owner decisions and corrections D1 weighs, such as a scope choice made in the session, have no such record. As written, an author may hunt for a record that cannot exist, or treat its absence as a weakness.
   Fix: scope the sentence. A transcript-verified record exists only for a waive, re-review or defer; anything else is the author's claim, weighed as such.
   Grade: Correct, minor

4. **"Phase skills stay" is justified only for `declined`, but D6 also checks `applied`.**
   The skills tell the author to "write its Author Response line first" only for `declined`. Their `applied` instruction ("fix it, and the next round reviews it") asks for no line, yet D6 warns when an `applied` line is missing or lacks a weight. Authors following the skill will trip D6 on every applied flag, so the warning becomes noise and gets ignored, which is the very cost the D6 trade-off weighs.
   Fix: either restrict D6 to `declined`, or record the skill-text change as an owner step (`.claude/skills/` is not writable from the sandbox) rather than "stays". Name which in Existing code.
   Grade: Useful, minor

5. **D4's placement rule diverges from the step-back rule it parallels.**
   The step-back line goes in "one `findings` report of the round". D4 instead says "the round's findings report it is closest to", which is a new and vaguer rule for the same kind of once-per-round line.
   Fix: reuse the step-back wording, or say "the same report as the round's step-back line", so there is one placement rule.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 5
security: 1
summary: an author-found security issue at the round limit is routed to the owner-choice procedure, which only offers round or window waive/re-review/defer options, so the issue has no working route to the owner; also a stale FR5 test clause, a misapplied Task 319 citation, an applied-line warning skills never prompt, and a second placement rule
```