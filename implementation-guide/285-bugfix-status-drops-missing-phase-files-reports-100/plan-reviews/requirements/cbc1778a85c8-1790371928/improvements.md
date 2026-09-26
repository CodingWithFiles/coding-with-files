<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 285
     Plan revision: cbc1778a85c83e8d952a3a5c03abfe48828cc980   Run key: cbc1778a85c8-1790371928
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 FR5 extras warning duplicates validate: applied — narrowed to a regression guard (FR6), surfaced to the owner as D1.
- 2 FR6 → AC of FR4, reuse warned-set: applied — merged into FR5; NFR3 names `%_warned_types`.
- 3 duplicated requirements, timing measurement: applied — duplicates removed, timing bullet dropped.

**Improvements lens: requirements plan, Task 285**

Prior context: I read `a-task-plan.md` in full. This is the first round, so there was no prior lens review and no change record. I did not read the supplied source-history artefact for `.cwf/docs/workflow/workflow-steps.md` (47 KB). The plan cites that file only for status values, and nothing in this lens depends on it. The code I checked: `.cwf/lib/CWF/TaskLayout.pm` (`compare`), `.cwf/lib/CWF/TaskState.pm` (`_get_all_statuses`), `.cwf/scripts/command-helpers/status-aggregator-v2.1` (`list_v21`, `calculate_progress`, `%_warned_types`), and `.cwf/lib/CWF/Validate/Workflow.pm` (`_collect_off_set`).

The main part of the plan is sized right. FR1 (count missing phases as 0%), FR2 (rows that are correct today stay correct), FR3 (missing entries appear in the per-phase view), FR4 (warn on missing) and NFR3 (one owner) all sit on `compare()`, which already returns `missing`, with the reason. Only two readers need to stop throwing it away. The findings are about the extras.

1. **FR5 mostly restates the status quo, and its one new part repeats an existing report (R3).**
   - "Not counted, not failed" is already true. `compare()` keeps `off_set` apart from `present`, and both `_get_all_statuses` and `list_v21` read only `present` (TaskLayout.pm:247–276; TaskState.pm:3279; status-aggregator-v2.1:118).
   - "Reported" is also already done. `cwf-manage validate` reports extras through `CWF::Validate::Workflow::_collect_off_set`, and it clamps names with `CWF::TaskLayout::clamp_name` before echoing them.
   - So the only new behaviour is a second stderr warning for the same fact, on every status sweep. That brings more noise (Risk 3), a second site where readdir-derived names must be clamped (NFR4), and a second message to keep in step with the first.
   - `a-task-plan.md` § Open Decisions left this to the owner ("is `cwf-manage validate`'s existing off-set report enough? … widening status to do it is the owner's call"). The requirements settle it without recording a decision.
   - Alternative: turn FR5 into a regression guard only (the AC that an extra `h-rollout.md` scores the same with and without it), and keep extras reporting in `validate`. Put this to the owner as a decision; the 261 BACKLOG entry does ask for a warning.
   - Trade-off: the status-side warning only helps an operator who runs status but never runs validate. Against that is a permanent duplicate surface and a larger clamping job.

2. **FR6 should be an AC of FR4, not its own requirement, and it should name the existing mechanism.** `status-aggregator-v2.1` already has a per-process warned-set, `%_warned_types`, keyed per directory for the "unparseable" case (line 177). Once-per-task dedup is that same pattern. State FR6 as an FR4 AC ("one line per affected task on a sweep") and name `%_warned_types` in the design as the thing to reuse. That also answers the a-plan's open decision about where dedup lives (library or caller) in favour of the caller that already does it. Dropping FR5's warning (finding 1) also halves what the dedup has to cover.

3. **Some requirements are stated twice, so each change has to be made in two places (R2/R3).**
   - FR7's AC and AC4 say the same thing.
   - NFR5's second bullet and AC3 say the same thing.
   - NFR3's first bullet repeats the closing paragraph of § Terms.
   - NFR1's second bullet ("wall time does not measurably grow") needs a before/after timing run that its first bullet already makes unnecessary: no extra traversal, and `compare()` is already called once per task.
   - Fix: keep one copy of each and drop the timing measurement. Trade-off: small, but it also shrinks what the testing phase has to evidence.

No premise finding. The defect is real, the a-plan reproduced it, and there is no simpler home than the two `present`-only readers.

```cwf-review
state: findings
summary: the extra-phase status warning repeats cwf-manage validate's existing clamped off-set report (extras are already uncounted), dedup should reuse the aggregator's warned-set, and several requirements are stated twice
```