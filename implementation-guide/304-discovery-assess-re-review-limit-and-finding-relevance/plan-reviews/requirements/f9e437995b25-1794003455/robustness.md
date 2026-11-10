<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 304
     Window start: f9e437995b2587af82f2fb8915242de719d125b8   Run key: f9e437995b25-1794003455
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: 1–3 new-code; 4–7 old-code (round-1 text the round-1 fix did not touch, or extended).

- robustness-1: applied — cross-references corrected.
- robustness-2: applied — FR3: a rule added after the set is fixed draws its cut rounds into the stratum, classified before scoring, recorded.
- robustness-3: applied — FR6 requires a derivation table covering every disposition, with precedence and threshold, plus `underivable`.
- robustness-4: applied — FR11 lists every judgement input as committed data; FR12 samples all of them, rework classes included.
- robustness-5: applied — AC10 compares ref snapshots from start and end of exec.
- robustness-6: applied — FR2 requires an assignment rule for straddling phases and their count.
- robustness-7: applied — FR5 agreement rate excludes `not found`, count reported beside it.

I reviewed the robustness of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/b-requirements-plan.md` (requirements, fix round). The only file the changeset changes is the plan itself and it holds no code, so the FR4(a–e) rubric had nothing to apply to. I checked that the readers the plan names exist: `.cwf/lib/CWF/{TaskState,Backlog,ActiveHours}.pm` and `.cwf/scripts/command-helpers/security-review-classify` are all there.

All eight round-1 robustness findings are in the current text: the censored-phase handling in FR7, the `undeterminable` outcomes in FR5 and FR4, the scope rule in FR3, reproducibility in FR11, the spot-check rules in FR12, the rubric-commit order in AC4, and the escape attribution and exposure window in FR9. The remaining problems:

1. **Cross-references inside the requirements point to the wrong requirement.** They are one number off, apparently because FR3 was inserted and the rest renumbered:
   - FR3 says the judgement fields are "FR3 rework class, FR5". They are the FR4 rework class and the FR6 fields.
   - FR3 says "a round some candidate FR6 rule would cut". The stopping rules are in FR7.
   - FR6 says "FR8's escape lookup". The escape lookup is in FR9.

   This matters because FR3 controls which findings get classified, so someone checking AC2 cannot tell which set is meant. Fix: correct all three references.

2. **The classification set depends on a rule list that is not fixed in time.** FR3 includes in full every finding in a round some candidate stopping rule would cut, and AC2 requires the set to be committed before extraction. But FR7 adds "any rule the evidence suggests" after the data is in. A rule found that way may cut findings that were never classified. Its "findings missed, weighted by FR6" then has no weights, and the risk-threshold rule cannot be replayed at all. Fix: require that a stopping rule added after the set is fixed extends the set. The added findings are classified under the committed rubric before that rule is scored, and the addition is recorded.

3. **FR6's outcome cannot be derived reliably as written.**
   - It defines no outcome for `deferred`.
   - The outcomes overlap: a fixed finding with removability "yes" is both a needed fix or gold-plating, and moot-by-removal available. No precedence is given.
   - Gold-plating means "importance × likelihood did not warrant it", but no threshold is required.

   Fix: require the rubric to include a complete derivation table with a precedence order and the threshold. Add an `underivable (<reason>)` outcome so NFR5's "never dropped" has a slot here.

4. **NFR1 lists only two judgement inputs, but the method has more.** Three others exist:
   - extracting the model's recommendation (FR5);
   - deciding "which side the later rounds bore out" (FR5);
   - attributing an escape to a reviewed phase (FR9).

   As written, NFR1 either fails or forces these to be done by fake-deterministic rules. FR12's spot-check also covers only FR5 and FR6. It does not cover the FR4 rework classes, which feed the new-code / oscillation stopping rule and are equally the model judging its own past work. Fix: list every judgement input in NFR1, commit each as data under FR11, and bring the FR4 rework classes into FR12's sample, or record why they are left out.

5. **AC10 cannot detect the ref changes NFR4 forbids.** NFR4 says checkpoints branches and other git refs must not change, but AC10's check is "no diff outside this task directory". That check cannot see a moved or deleted ref. Fix: AC10 should compare the checkpoints and other refs before and after the task.

6. **FR2 does not say how to assign eras to a phase that crosses a boundary.** A phase whose rounds fall on both sides of an era boundary (for example, the v2.2 upgrade during an open task) has no stated era. Fix: require an assignment rule (by first round, or split per round) and a count of the phases that cross.

7. **FR5's agreement rate has no stated denominator.** Some decisions will have the model's recommendation `not found`. Fix: require those to be excluded from the denominator and their count reported beside the rate, as AC3 already does for `undeterminable`.

```cwf-review
state: findings
summary: three internal requirement cross-references are off by one; stopping rules added after the classified sample is fixed would cut findings that were never classified; the finding-outcome derivation is non-exhaustive and overlapping; several model judgements and git-ref changes escape the reproducibility, owner-check and read-only acceptance checks
```