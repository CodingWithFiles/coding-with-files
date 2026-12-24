<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 338
     Window start: 9a53ea021eea852731dd9d692944d30caf05c4e4   Run key: 9a53ea021eea-1798094312
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Correct: AC7 now covers the glossary and the weighing rule, and is limited to v2.2 tasks
- misalignment-2: applied — minor; Correct: Trade-offs now says that three reviewers and the tests follow an implementation close

I reviewed the current requirements plan against the alignment set, the glossary, `plan-review.md`, the skills for the four phases, and the round-limit and below-limit decision code in `.cwf/lib/CWF/TaskState.pm`. The previous round's report carried my lens's marker, and I checked its findings against the plan as it stands now. I did not open the source history of `.cwf/docs/workflow/phases.md`. The plan cites that file only for its status values, and nothing below depends on it.

**Alignment set:** 18 entries, none dropped, 1 defect: the `applies-when` of `central-template-pool` is truncated, so I could not judge that entry on its full condition. The visible part (template edits, phase-set reads) is not met by this plan.

**Previous round's findings:**
- misalignment-1 (order of fix and commit) is resolved by the one order in FR1 and by AC7.
- misalignment-2 (issues the author finds) is resolved by the written rule in FR1 and by AC7.
- misalignment-3 is partly resolved. FR1 now uses "agent close", but the glossary's rule on a finding's weight is still uncovered (finding 1).

**What is aligned:**
- FR1 reuses the agent close, and the constraints ask for one shared decision, as `limit_decision` already is. "At the round limit today's decision alone answers" keeps the two cases from overlapping.
- The testing-phase exemption matches the existing rule that no reviewed phase follows `g-`. In every task type's template set, `f-` is followed by `g-`, so a next reviewed phase always exists.
- FR3 reuses the existing `note agent-closed` line.
- Nothing in `.cwf/lib` or `.cwf/scripts` parses a reviewer's grade today, so FR2 duplicates no existing reader. `cwf-record-finding-resolution` already looks for the author's judged weight, so the design should reuse that.

## Findings

1. **AC7 misses the documents that define whose weight counts, and is not limited to v2.2**

   Where: AC7, against FR2 and the v2.1 constraint.

   - **Weight:** the "important finding" entry in `.cwf/docs/glossary.md` says the reviewer proposes the weight and "the author judges it". Question 3 of "Weighing a finding" in `.cwf/docs/skills/plan-review.md` says the same. Under FR2, a reviewer's `important` still counts for closing after the author has judged the finding minor. AC7 lists three outdated statements, and this is not one of them, so the source of truth for the term could ship contradicting the rule.
   - **Format:** AC7 bans text saying that every applied finding needs another round "in these phases". The constraints keep the v2.1 rule, and `plan-review.md` and the implementation-plan skill also serve v2.1 `d-` phases, where that text stays true.

   Fix: add to AC7 that the glossary and the weighing rule say an important weight from either side counts when deciding whether the phase may close. Limit AC7's ban to v2.2 tasks.

   Grade: Correct, minor

2. **The trade-off overstates what the next phase checks after implementation**

   Where: "Trade-offs", "The next reviewed phase is where that is now caught".

   The testing phase runs only the Security, Best-Practice and Privacy reviewers (`%PHASE_LENS_OVERRIDE` in `.cwf/lib/CWF/TaskState.pm`; `plan-review.md`, "The fixed lens set"). Minor fixes made after an implementation close are therefore never seen by the robustness, improvements or misalignment reviewers. Today a further round below the limit would run them. The 4-in-32 figure is offered as a cost the next phase recovers, but for implementation it is recovered only in part.

   The same gap already exists at the round limit, and the owner named implementation phases as in scope, so I propose no change to FR1.

   Fix: add one sentence to "Trade-offs" saying that after implementation the next review has three reviewers, plus the tests. The owner's choice then rests on the real cost.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the documentation criterion omits the glossary and weighing rule that let the author alone judge a finding's weight, and would ban text still true for v2.1 tasks; the trade-off also does not say that fixes made after an implementation close are reviewed by only three of the six reviewers
```