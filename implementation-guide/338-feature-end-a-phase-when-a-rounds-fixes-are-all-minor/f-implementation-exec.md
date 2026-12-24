# End a phase when a round's fixes are all minor - Implementation Execution
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md
- [x] Follow the steps in order
- [x] Record actual results and deviations

## Implementation Steps (from d-implementation-plan.md)
All six steps are done, in the planned order: tests first in steps 2 to 4, and each new test seen to fail.

## Step Results

### Step 1: Record today's answers
- **Actual**: 804 kept rounds replayed: 133 `agent-close`, 514 `not-at-limit`, 157 `owner`, none died.

### Step 2: Weights
- **Actual**: `_findings_list` replaces `_findings_numbers`; `grade_holds_open` and `judged_weight` are new. The grade table
  has 14 rows. A heading of level 3 or below inside a finding is now one of its lines, so a grade written as one is read.

### Step 3: The decision
- **Actual**: `_below_limit` asks `_limit_decision` and adds the two tests of its own, as planned. Reading and checking
  the kept report is a small sub of its own, `_kept_report`.

### Step 4: What the author and the next reviewers are told
- **Actual**: `control` prints `apply the fixes, then re-run Step 8 (fix round): <why>`. A Finished phase left open by a fix
  that the rule would not close on is `undetermined` to the next reviewers. The legend has its line.

### Step 5: Documents and skills
- **Actual**: the glossary's "agent close" holds the rule. Four skills lose their "At the round limit" paragraph and say one
  thing: flag every finding, ask `control`, then fix when it says.
- **Also changed**: a comment in `Validate/Workflow.pm`, as `validate` does not examine a phase closed below the limit.

### Step 6: Check
- **Replay**: 55 rounds went from `not-at-limit` to `agent-close` and no other answer changed. b- measured 57 by hand.
  All 55 had a next round.
- **Closed phases**: two now carry a reason, `303.3` f- and `302.3` d-. In each the last round's finding count cannot be
  read. Both are finished tasks, and only a later phase of the same task would be told.
- **Findings with no grade**: 123 of the 279 applied findings in those 55 rounds. All are from Tasks 306 to 312, before
  reviewers were asked for a grade, so no form of grade is missed.
- **Task 338's own phases**: b- and c- read as agent closes, as before.
- **Tests changed**: two that expected a fix round. `retrospective-round.t` now gives its early findings an important weight;
  `workflow-manager-control.t` has the new line.
- **Size**: 184 lines added and 59 removed in `.cwf/lib` and `.cwf/scripts`, against 200 expected.
- `cwf-manage validate` is OK.
- **Full test suite**: PASS, 198 files and 4,249 tests (4,229 before this task).

### After review round 1
Eleven findings, all applied. Ten minor; robustness-1 I weighed as important, so `control` asked for a second round.
- `control` said "commit the phase" for a round whose seal does not pass, and the closing gate then refused. It now takes
  another round.
- A grade in lower case, or a weight with no objective, was read as no grade.
- An unreadable finding count beside a `declined` flag went to the owner. It now takes another round.
- The closing gate had no test for an early close. It got two, but they asked the gate directly and not through a commit;
  see round 2.
- `control` names the findings that still need a flag.
- Three texts still gave the old rule. The `cwf-testing-exec` skill now gives the same order as the other four.
- The replay gives the same answers as in step 6.

### After review round 2
Seven findings, all minor and all applied, so `control` answered `agent close` in round 2 of 3. **The commit was then
refused**, and the cause was a defect that no reviewer or test had found:
- The commit check loads only modules whose hashes it has verified, from a list. The new rule reads grades through
  `CWF::SecurityReview`, which was not on the list, so the load died, and a failure keeps the phase open. No phase could
  have closed early at a real commit, while `control` said it could.
- The module is on the list. `t/commit-closure.t` now closes a phase below the limit through the real hook; it failed with
  the same refusal before the fix. d- had planned that test, and round 1 had asked for it.
- The refusal now gives the reason that keeps the phase open.

A fix to that code is work under review, so f- takes its third round. Round 2's fixes go with it:
- A round that does not pass gives the cause its seal records.
- An unreadable count beside a `declined` flag asks for another round only when an applied fix gives it something to review.
  Otherwise it goes to the owner, as before the task.
- Two function descriptions and the flag helper's help match the code.

Full suite after these fixes: 198 files, 4,253 tests, all pass. The replay's answers are unchanged.

### After review round 3
Three minor findings: two applied, one declined (a reason for a case no kept round has had). The two fixes are made after the
checkpoint commit, and are tested and reviewed in g-:
- When an important fix keeps the phase open, the refusal still advised flagging or a waiver.
- Three texts said that an unreadable count always costs another round.

## Blockers Encountered
None.

## Deferral Check
- [x] Every success criterion of a-task-plan.md is addressed, or tested in g-
- [x] Every acceptance criterion of b-requirements-plan.md is addressed, or tested in g-
- [x] Nothing in the design or the plan was left out
- [x] `BACKLOG.md`: the entry "Link the round-limit paragraph from the skills" is retired in j-, with the changelog


## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Done as recorded above.

## Lessons Learned
Using a rule on the task that adds it is a test of its own.
