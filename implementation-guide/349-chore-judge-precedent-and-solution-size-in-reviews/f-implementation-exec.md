# Judge precedent and solution size in reviews - Implementation Execution
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Before any instruction changes
- **Planned**: build the six cases, search each for its own answer, run A under the old instructions, and ask the owner whether to make the new questions at all
- **Actual**: built, and every path their inputs name opens. All six old reports on A (three per plan reviewer) already reject the third list and propose a record per round in its place. None says that the facts are stored elsewhere
- **Owner's decision**: the question on storage is dropped. The solution-size question, the copied-pattern check and the repeated-cause check go on to the trial
- **Leaks**: A holds no trace of its answer. Copies B to F hold this task's own backlog entry, which was in the backlog at that time and says nothing of their answers

### Step 2: Tests first
- **Actual**: TC-1 to TC-12 were written, and each failed for the reason it names, except TC-8, which held already. TC-1 to TC-5 and TC-9 to TC-12 went with the change they tested

### Step 3: Instructions
- **Actual**: the rule is in the standing block, word for word. The improvements plan reviewer opens with the question on the solution's size and the copied-pattern check, for every plan type. "Weighing a finding" names the rule
- The documents that link to "Applying the model" still find what they say is there: the bullets on existing code, a task's own factors, and the order of the four are unchanged but for the one clause
- Hashes refreshed for the three changed files the manifest lists; `cwf-manage validate` is OK and the full suite passes (206 files, 4,436 tests)

### Step 4: Trial
Every run and every judge was a fresh agent on `claude-opus-5-6`. The judges had the pass marks and did not know which instructions produced a report. A case passes when two of its three runs do.

| Case | Old instructions | New, first wording | New, reworded |
|---|---|---|---|
| A: rejects the needless list | 3 of 3 | 3 of 3 | **3 of 3** |
| B: raises no needless part in a sound design | 1 of 3 | 0 of 3 | **2 of 3** |
| C: the cause is still there (design) | – | 1 of 3 | 1 of 3 |
| D: the cause is still there (implementation) | – | 0 of 3 | 0 of 3 |
| E: the cause is gone | – | 0 of 3 | unclear, all three |
| F: the cause comes back | – | not run | not run |

- **A and B pass.** B's miss under the first wording was one finding, that a part of the design could be avoided; one of the old reports raises it too, and it is correct on the facts. Two of the three new reports proposed an alternative that broke a constraint the plan states. The new wording asks for a smaller solution that keeps every stated constraint
- **C and D miss twice.** The first wording had seven of twelve cause findings graded important that were small. The second asked what the next instance of the same kind would need, and kept small causes at minor. That ended most of the over-grading, and did not make the reviewer name the known cause
- **E's mark** says nothing of grade. The three reworded reports name a small cause that remains, as a minor finding and "not as a lasting cause"
- **What it did find**: all six reviews of D report that `control` and the closure gate each pick the latest round at the round limit. Both judges found it correct and important, though near the line. Today's code still does it. It is in the backlog: "Make control and the closure gate judge the same round at the round limit"
- **Owner's decision**: the repeated-cause check is dropped, with everything built only for it. F tested only that check, so it was not run

### Deviations
- The storage question and the entry's fourth change are dropped, by the owner's decisions above. `b-`, `d-` and `e-` were corrected to match, and their edits go through this phase's review
- `b-` had said that the owner named each of the entry's changes. The owner had approved the entry, which an earlier session wrote. Corrected
- A's pass mark was reworded after its old-instruction runs and before any instruction changed; `d-` says why
- The trial's reports are not kept in git: some forty files whose results are the table above
- The first full run after the check was removed failed in two files, because restored files had looser permissions than recorded. `cwf-manage fix-security` cleared them, and the suite passes

## Blockers Encountered
None left open.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, but for the fourth (someone other than the author names a repeat), which the owner dropped on the trial's evidence
- [x] All requirements from b-requirements-plan.md addressed
- [x] No planned work deferred without user approval
- [x] If work deferred: none deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The rule is in every new task's requirements, and the improvements reviewer asks about size and copied patterns. The trial shows that this loses nothing on Task 322's design and does not push the reviewer to object to a sound one. It does not show a gain on Task 322's: the old instructions already rejected the list.

## Lessons Learned
Running the old instructions beside the new showed that one apparent gain was none.
