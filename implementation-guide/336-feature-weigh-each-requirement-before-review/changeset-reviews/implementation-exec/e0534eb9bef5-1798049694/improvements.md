<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 336
     Window start: e0534eb9bef5814e668fe53287266c9073d1cfd7   Run key: e0534eb9bef5-1798049694
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the control lines are now notes that report the run already made in f-, so g- runs none (Efficient)

## What I checked

I read the whole changeset, then the current requirements skill, `phases/requirements.md`, and this task's b-, e- and f- files. I also grepped the skills, agents, rules, `.cwf`, `docs` and `t` for existing wording the new text might repeat. No previous-round report was supplied for this lens.

- **Shipped wording** (`./.claude/skills/cwf-requirements-plan/SKILL.md` line 46, `./.cwf/docs/workflow/phases/requirements.md` line 34): two short phrases added in place.
  - "Weakest purpose first" gives an order to choices that had none. My grep found no other text stating it.
  - "To build or keep it" matches FR1's own wording and clarifies the existing sentence.
  - Neither duplicates a helper or convention, and I see no smaller edit with the same effect.
- **Hash manifest**: one entry refreshed for the one tracked file that changed. This is needed.
- **Pass mark in b- and e-**: AC1 and TC-2 both state it, so the change had to be made twice. That is the normal pairing of a criterion and its test case, and the two agree, so I don't raise it.
- **Trial controls in e-**: one finding, below.

## Findings

1. **The two new control runs decide nothing, and both have already been done**

   `./implementation-guide/336-feature-weigh-each-requirement-before-review/e-testing-plan.md`, lines 44 (TC-2) and 64 (TC-4), each add "the same prompt with the old wording, run once".
   - No "Then" clause or validation criterion uses a control's result. TC-2's own note says the control would pass the new mark too, so its outcome cannot change the verdict.
   - Step 6 of `f-implementation-exec.md` records that both controls were run early: TC-2's missed the first mark, and TC-4's met its "Then".
   - As written, g- reads as having to run both again, which costs two sessions for answers already held.

   Reuse the recorded runs: word each line as "already run once in f-; report that result in g-, no new run".

   The same edit could fix the "Automation" line (85), which still says the trials "are run once in g-" although TC-2 now needs two passing sessions.

   What is lost: a second sample of the old wording. One more run would not settle whether the new wording works better, and the plan already says the trial doesn't show that. The honest comparison is kept, because the early results are still reported.

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 1
summary: the test plan adds two control runs with the old wording that no pass condition uses and that were already run during implementation; report those results instead of running them again
```