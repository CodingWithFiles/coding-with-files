<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 344
     Window start: 31edeece6419d6fb8f64a495c32c6aa8bfb92c3a   Run key: 31edeece6419-1798292730
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — five of the seven findings come from the last round's fixes, which judged a sibling, a planned subtask and the next step by three different tests; the plan now has one test, "settled" (in this checkout and ended), used by all three; reversal: none
- robustness-1: applied — important; a sibling that is not settled makes the new subtask out of order, so one that ended but is not merged now warns and says to merge it, and FR1's order says to merge each before the next. Corner case: one test for every use removes it (Correct)
- robustness-2: applied — minor; the task stack's refusal comes first and asks for no reason. Corner case: none removes it, as the stack's rule does not change (Correct)
- robustness-3: applied — minor; a record that is recognisable but damaged refuses, and a record removed whole is a stated limit, which the committed diff shows. Corner case: only a new format version would remove it, which costs more than the defect (Correct)
- robustness-4: applied — minor; a change of the record alone leaves the planning finished, with a case in AC7 (Correct)
- robustness-5: applied — minor; the parent's exec is named only when the gate would let the parent in. Corner case: using the gate's own answer removes the second judgement (Correct, Simple)

I read the plan, the changeset, last round's report, `SubtaskGate.pm`, `control`, the `/cwf-new-subtask` skill, and the relevant parts of `TaskStack.pm`, `Seal.pm` and `checkpoints-branch-manager`. I did not open the supplied `phases.md` history, because no finding turns on it. Conclusions about the code come from reading it; I ran no experiment.

Last round's six findings are all addressed in the current text. FR3's failure states, FR4's failure case and the added criteria are testable. The five findings below are mostly about the new "out-of-order" definition and its edges.

## Findings

1. **A sibling that has ended but is not merged counts as in order**

   Where: Terms, "out-of-order subtask"; FR5; AC6.

   The definition covers only a sibling that "has not ended". Suppose 344.1 is Finished on its own branch but not yet merged, and someone checks out the parent's branch and creates 344.2. No warning is given. 344.2 then lacks 344.1's work, and the two branches have diverged from the parent. The fast-forward merge back, which `/cwf-new-subtask` step 4 relies on, works for only one of them. The merge is a human step after `j-`, so this state is likely in a serial flow. FR3 would report the missing merge only at the parent's exec.

   Fix: count a sibling that is on its own branch and not in this checkout as out of order, whether or not it has ended, and have the warning say to merge it first. FR1's order should also say "end and merge each subtask before creating the next". This is simpler as well, since creation no longer has to judge a status read from another branch. The cost is that an abandoned branch also asks for a reason. Add the case to AC6.
   Grade: Correct, important

2. **FR5 promises creation where the stack still refuses**

   Where: FR5, "With one, whatever its merit, the subtask is created"; Constraints, second bullet.

   On an unfinished sibling's own branch, that sibling is the top of the stack. `create_allowed` then refuses the new subtask, and the plan keeps that rule. So FR5 is false there. A user could be asked for a reason, give it, and still be refused.

   Fix: say that FR5 applies only where the stack permits creation, and that the stack's refusal comes first, without asking for a reason. Have AC6 say that its cases run from the parent's branch.
   Grade: Correct, minor

3. **A new plan whose record is removed or has a damaged heading passes as an old plan**

   Where: FR3, "A plan with no record at all ... behaves as today"; AC3.

   An unfilled or unreadable record refuses, but a missing one passes. If an agent deletes the section or rewords its heading, FR3 is switched off with no message. That reopens the gap FR3 exists to close. AC3 leaves the damaged forms to the design, so nothing requires this one to be considered.

   Fix: require that a record that is recognisable but whose heading or marker is damaged is treated as unreadable. For a record removed entirely, either accept the limit in the constraints (the committed diff is the remaining control, as `SubtaskGate.pm` already says of a deleted `b-`), or print a notice when a plan has no record. A notice on every old task would be noise, so stating the limit is probably enough.
   Grade: Correct, minor

4. **FR6 does not say whether changing the record reopens the planning**

   Where: FR6, AC7, and the "finished" term.

   In `phase_close_state`, an edit alone leaves a phase closed, but a later review or waiver seal of that phase reopens it. If a record change goes through a review round, the parent's planning becomes unfinished again. FR5 would then warn on the next, correctly ordered subtask, and FR4 would no longer name it.

   Fix: state the intended result, for example that a change of the record alone needs no new round and leaves the planning finished. Add to AC7 that after such a change the next planned subtask is still named and is created without a warning.
   Grade: Correct, minor

5. **FR4 can name the parent's exec while an unplanned subtask still holds it**

   Where: FR4, "the parent's exec only when none is left".

   "None" refers to planned subtasks. FR6 allows a subtask to be added by creating it without recording it, and that one holds the parent under the present rule. With every planned subtask ended and an unrecorded one unfinished, FR4 as written names the parent's exec, and FR3 then refuses it.

   Fix: name the parent's exec only when the gate would let the parent through; otherwise name the subtask that holds it. Using the gate's own answer also avoids a second judgement. Add the case to AC5.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: Creating a subtask while a finished sibling is still unmerged gets no warning, so branches diverge and the later fast-forward merge fails; smaller gaps are a promised creation the task stack still refuses, a removed plan record passing silently, and unclear effects of changing the planned set or adding an unrecorded subtask.
```