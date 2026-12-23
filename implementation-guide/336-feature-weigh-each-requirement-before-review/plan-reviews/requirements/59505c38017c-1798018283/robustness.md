<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 336
     Window start: 59505c38017cfdb4896d18a90dac3085d43ce870   Run key: 59505c38017c-1798018283
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the session gets the repository as it was at that commit, without later history, so it can look up existing means as an author would (Correct)
- robustness-2: applied — minor; flagging more than one of the four requirements that were not cut is a miss. Corner case: one pass condition covers both ways to fail, so there is no separate rule for over-flagging (Correct)
- robustness-3: applied — minor; AC2 gains one sentence on a strike and what was kept only for it. Corner case: it reuses the same scratch run, so no trial is added (Correct)
- step-back: yes — all four findings come from the trials written last round; the pass condition is now one stated answer in place of a description of a good result; reversal: none

I reviewed the requirements plan as it stands now, for robustness. I checked it against:
- the task plan, the requirements skill and its phase guidance, and "Weighing a finding" in `plan-review.md`
- my previous report and the changeset
- Task 322's requirements plan at `b57dcd18`, compared with its final version

**Previous findings:** all five are fixed in the current text.
- FR1 now judges the loss against what already exists.
- AC2 and AC3 now need a fresh session.
- FR3 leaves the decline rules alone.
- Strikes take their dependants with them.
- The empty-list stop is gone.

**What else holds:**
- FR3 cites question 5 correctly.
- The Constraints stop FR1's author deletion from reaching security requirements or owner-named deliverables.
- `b57dcd18` is the first commit of that plan.

I read only the first part of the supplied `phases.md` history. The plan cites that file only for status values, and no finding depends on it.

## Findings

1. **AC1's trial withholds what FR1 tells the author to check**

   Location: AC1 ("given only the shipped text and Task 322's requirements plan"), against FR1 ("what neither existing means nor a simpler one would give").

   - What replaced Task 322's recovery route was the existing owner waiver.
   - The `b57dcd18` plan mentions `--waive`, but says a waiver needs the digest of a verifying round record. It presents the new route as the necessary relaxation of that rule.
   - The final plan says the glossary's meaning of a waiver never had that limit. A session given only the two texts cannot look that up, so it has to take the old plan's word.
   - A miss could therefore come from the missing input and not from FR1's wording. AC1 would still have the wording revised, and after a second miss would question whether FR1 should ship.

   Fix: also give the session the repository's files as they were at `b57dcd18`, without later history, so that it can check existing means as a real author would. Keep the later outcome out of reach.

   Grade: Correct, important

2. **A weighing that flags everything passes AC1**

   Location: AC1 ("How many of the kept requirements it also flags is reported").

   - The task plan says this trial tests "whether weak ones can be told from strong ones".
   - As written, a session that flags all twelve requirements passes. The count of wrongly flagged ones is reported but leads to nothing.

   Fix: treat flagging most of the kept requirements (old FR1–FR4) as a miss too. The existing revise-once path then covers it, with no new step.

   Grade: Correct, minor

3. **No criterion covers what happens after a strike**

   Location: AC2, FR2.

   - AC2 ends when the owner is asked. FR2's other half is that a struck requirement leaves the plan entirely, with anything kept only for it. No criterion tests that.
   - The previous AC2 checked that nothing struck was still mentioned, and the rewrite dropped it. The task plan's second success criterion still asks for it.
   - This task's own strikes are only supporting evidence, by the plan's own rule.

   Fix: extend AC2's scratch run by one clause: one requirement that another depends on is struck, and neither is left in the plan when the round opens.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the trial on the old Task 322 plan withholds the repository files needed to see that an existing owner waiver already served the purpose, so a miss may wrongly condemn the new wording; a weighing that flags every requirement would pass that trial; nothing tests that a struck requirement and its dependants actually leave the plan
```