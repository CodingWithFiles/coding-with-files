<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 344
     Window start: 1247de0dc425340939cfce9d38276f908bc8da72   Run key: 1247de0dc425-1798292898
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — three of the four findings are one class, what can be known about a subtask that is not in this checkout; the plan now says that only the record makes the gate wait for one, and that branches are looked up only to word advice and to judge an out-of-order creation; reversal: none
- robustness-1: applied — minor; an added subtask holds the parent once recorded, or while it is in this checkout, and FR6 says to record it. Corner case: only a gate that searched branches would remove it, which would change the answer for old tasks (Correct, Simple)
- robustness-2: applied — minor; the drop route is offered only where no branch for the subtask exists. Corner case: none removes it, as a subtask's work lives on its branch until merged (Correct)
- robustness-3: applied — minor; a failed branch lookup counts as a sibling that is not settled, and only local branches count. Corner case: it adds no third outcome (Correct)

I read the plan, the changeset, last round's report, `SubtaskGate.pm`, the `create_allowed` part of `TaskStack.pm` and the `/cwf-new-subtask` skill. I did not open the supplied `phases.md` history, because no finding turns on it. Conclusions about the code come from reading it; I ran no experiment.

All five of last round's findings are addressed in the current text. The single "settled" test is sound: a merged subtask whose old branch still exists stays settled, so leftover branches cause no false warnings. The acceptance criteria are testable. Three minor gaps remain, all at the boundary between "in this checkout" and "only on its own branch".

## Findings

1. **An added subtask that is not recorded does not hold the parent until it is merged**

   Where: FR6, "one added holds the parent once it is created or recorded"; AC4, "the parent goes on once it is settled"; AC7, "an added one holds it".

   `nonterminal_children` sees only subtask directories in the current checkout. `/cwf-new-subtask` creates the directory and then switches to the subtask's branch, so the directory is normally first committed there. Back on the parent's branch, an unmerged subtask that is missing from the record is invisible to the gate. FR3 adds only planned subtasks, so the parent's exec passes, and FR4 can name that exec. "Holds once it is created" is therefore false in the ordinary flow. AC4 and AC7 could still pass if tested with the directory in the checkout or with a recorded entry.

   Fix: say that an added subtask holds the parent once it is recorded, or while it is in this checkout, and have FR6 tell the user to record it. This is simpler than making the gate search branches, which could also change the answer for old tasks (AC4). Reword AC4 and AC7 to state which case they test.
   Grade: Correct, minor

2. **The drop route is also offered for a subtask that exists on an unmerged branch**

   Where: FR6, "Only dropping one that was never created needs a route of its own; FR3's refusal names it"; FR3, first bullet.

   FR3 uses one state, "not in this checkout", for a subtask never created and for one created but unmerged. If the refusal names the drop route for both, an agent can take a real subtask with unmerged work out of the record, and the parent's exec opens. FR6 says a created one is cancelled instead, but nothing requires a check, and AC7 tests only the never-created case.

   Fix: have the refusal offer the drop route only when no branch for that subtask exists; FR5 already needs that lookup. Where a branch exists, offer only "merge it", after cancelling it if it is not wanted. Add the case to AC2 or AC7. Refusing the edit itself is not needed, as the committed diff shows it.
   Grade: Correct, minor

3. **No result is stated when the branch lookup fails**

   Where: Terms, "out-of-order subtask"; FR5; AC6.

   The terms say what happens when the parent's planning cannot be determined, but not when the sibling branches cannot be listed or read. If that failure reads as "no siblings", FR5's warning disappears silently. The plan also does not say whether "a branch in this repository" includes remote-tracking branches, so two implementations could answer differently for the same repository.

   Fix: say that a failed lookup counts as a sibling that is not settled, so it asks for a reason and gives the cause. That does not block anyone, because a reason always allows creation. Say that only local branches count. Add the failure to AC6 beside the undeterminable-planning case.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: Three minor gaps for subtasks that exist only on their own branch: an added but unrecorded one does not hold its parent although the plan says it does, the route for dropping a never-created subtask is also offered for one with unmerged work, and a failed branch lookup when creating a subtask has no stated result.
```