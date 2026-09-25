<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 283
     Plan revision: e1361759fce9fb04a892860492b1999303277516   Run key: e1361759fce9-1790316485
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: c-design-plan.md (design), Task 283**

**Inputs.** I read the plan, `a-task-plan.md` and `b-requirements-plan.md` in full. I also read the previous phase's improvements report whole. Its marker names the improvements lens. All four of its findings were applied in b, and none is re-raised here. There is no prior round on this file, and the worktree diff was not supplied because the file is untracked. Of the two plan_source_history artefacts, I read neither, because the current code settled every question this lens raised. `.cwf/task-stack` history was not supplied and was not needed.

**Codebase check** (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskContextInference.pm`):
- `correlate_signals` (151–239) and the inconclusive path (65–93) read only each signal's `top`.
- The only thing that reads a signal's `candidates` beyond the first is `_format_verbose_breakdown` (620–625). It prints `top`, the first candidate's score, and `top of N`, the count.
- POD line 692 reads "Branch, Worktree, State File, Recency (top 5), Progress (top 5)". "top 5" is attached to Recency and Progress, not to State File.
- `parse_dirname` and `resolve_num` are already imported (line 11), and the recency gate is at 403–404. D1, D2 and D5 reuse what exists.

**Premise.** The design should be built as scoped. It makes a reader-only change in one function, and the rule that decides "finished" is lifted out once and shared, not written twice. I also weighed getting the state signal to reuse recency's `enumerate_tasks` pass, by looking entries up in a set of unfinished task numbers. That would couple two independent signals and their call order to save a handful of `resolve_num` calls. It loses.

**Findings**

1. **D3 collects five candidates when one is all anything uses (R3; its rationale is also factually wrong).**
   - D3 says it keeps five "to keep the verbose breakdown the same shape as today ('top 5', POD line 692)". POD 692 does not give State File a top 5. Verbose output shows only `top` plus a count (`top of N`). So the extra four candidates buy one integer in verbose output.
   - Stopping at four more unfinished entries also costs more `resolve_num`/`state_done` calls than b's NFR1 allows. NFR1 says "The scan stops at the first qualifying entry."
   - **Simpler alternative:** stop at the first candidate and return `candidates => [{task, score}]`, `top => task`. The loop becomes find-first, with no counter or cap. The early-stop wording in D3's rationale and in Data Flow step 6 collapses to "first kept entry → `top`".
   - **Trade-off:**
     - Gain: less code, cost exactly as NFR1 states, and no unfounded "same shape" claim to maintain.
     - Loss: verbose shows `top of 1` instead of `top of ≤5`. `/cwf-current-task list` already shows the full stack to anyone who wants it.
   - **Fix:** revise D3, Data Flow step 6, and the "top 5" parenthetical.

**No change needed:**
- D1 (reader-only, no migration).
- D2: `_is_finished` is a small helper, and NFR3 requires the two sites to share it.
- D3's `parse_dirname` swap, which removes a local regex in favour of the one TaskPath already uses.
- D4 (silent containment falls back to today's behaviour).
- D5 (one full statement of the rule, other places point to it).
- The Constraints section.

```cwf-review
state: findings
summary: state signal scan collects up to five candidates, but only the top is correlated and verbose output shows just a count; the claimed "top 5" doc basis refers to other signals — stop at the first unfinished entry
```