<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 320
     Window start: 0933243614943e89013b4be769a0415a4deccfc9   Run key: 093324361494-1796805733
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — FR6 now relies on the existing Author Response channel and writes into the plan only for another lens or a later phase (Simple)
- improvements-2: applied — the under-graded clause moved to FR4; FR5's identifier is left to design with no-new-grammar as an option, though the owner's false-negative ask keeps FR5 (Simple)
- improvements-3: applied — FR8 merged into NFR3 (Simple)
- improvements-4: applied — NFR1 puts the weighing inside today's one Author Response line (Efficient)
- improvements-5: applied — FR7 extends the existing flag-helper check; refuse-or-warn is left to design and recorded against a-'s open decision (Simple)

**Inputs.** I read `b-requirements-plan.md` and `a-task-plan.md` (the only earlier plan file, marked written) in full. There was no previous round to read. I read the changeset's context header and the start of its diff: the window holds only this task's plan files (a- and b-, with the other eight excluded as derived stubs), so there was no code to review. I did not read the `phases.md` source history. The plan cites `phases.md` only for its status-values pointer, which none of my findings depend on. I checked the plan against the current rule in `./.cwf/docs/skills/plan-review.md`: § "Weighing a finding" (lines 884-929) and § "The header, and the Author Response block" (lines 841-882).

**Overall.** FR1-FR4 are the core of the request and are sound. FR2 is a real rule change, so it is necessary. Three requirements ask for things the current rule or tooling already does, and two add more record or grammar than the goal needs.

## Findings

1. **FR6 mostly asks for something that already happens.** The Author Response block is stored in each lens's kept report file. That file is what step 0f hands to the same lens in the next round (as `prior_round_lens_review`), so a decline and its reason already reach that reviewer. The only gap is a different lens raising the same point. Simpler: drop FR6 as a separate mechanism and add to FR3's acceptance criterion that a finding declined on live-session evidence states that evidence in its Author Response line. Only ask for the evidence to be written into the plan when a different lens would otherwise raise the point again. Trade-off: this saves a write step on every decline but leaves that cross-lens case to the author's judgement.
   Grade: Simple, minor

2. **FR5 overlaps FR4, and "resolved like any other finding" means new label grammar.** "One they graded lower than the session's context warrants" is FR4's weight check again. A finding the author raises does not fit the `<lens>-<n>` labels, so "resolved like any other finding" would mean a new label set across `cwf-record-finding-resolution`, the closure gate and every parser that reads them. Simpler: cut the under-graded clause and leave it to FR4. Record a missed issue as a line in the round's Author Response block and fix it in the plan. That line is not silent, and the next round's changeset window shows the edit to every reviewer, so the fix still gets reviewed. Trade-off: the author's own finding is not flag-gated, but it is visible and reviewed, and no parser changes.
   Grade: Simple, important

3. **FR8 states the current position and repeats NFR3.** § "Weighing a finding" in `plan-review.md` already says it is "the one home" of the rule. The five phase skills and the glossary already link to it. A grep finds the blanket `Correct`-not-declined rule nowhere outside `plan-review.md`. NFR3 already says "FR8's single home". Simpler: merge FR8 into NFR3 as a constraint ("the rule keeps its single home; edited citations stay consistent"), and fold AC5 into the review of the files the change touches.
   Grade: Simple, minor

4. **NFR1 doubles the record for every finding.** "About one line per finding beyond today's Author Response line" adds a second line to every resolution. Over Task 318's 59 findings, that is 59 extra lines per round set. Today's line already carries a reason and names an objective (`applied — <why> (<objective>)`, `declined — <reason naming …>`). Simpler: put the weighed comparison (weight, the fix's gain and cost by objective, doing nothing) inside that existing line. Trade-off: the line gets longer, but there is half as much to read, and the flag helper's existing objective check still applies.
   Grade: Efficient, minor

5. **FR7 settles an open question from a- without saying so, and adds a second reporting mode.** a- lists "enforced by the flag helper, or left as prose?" as an open decision, and FR7 answers it. The flag helper already refuses a `declined` line that names no objective, which is the part a format check can verify. A wider check can only confirm that certain words appear, not that a weighing happened. NFR5's "reported, not blocking" mode is new behaviour for a helper that today only refuses. Simpler: state FR7 as an extension of the existing flag-helper check (for example, the line must also carry the judged weight). Keep leniency by what that check accepts, not by adding a warning mode. Record the choice against the a- open decision. Trade-off: a little less coverage than a dedicated detector, but no new output path to maintain.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 5
summary: three requirements repeat what the current rule already does (next-round visibility, one home for the rule, the weight check), the false-negative record needs new label grammar, and the weighing should go inside today's Author Response line rather than add a second line
```