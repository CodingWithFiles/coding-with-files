# Review block write keeps the wf file's UTF-8 - Implementation Execution
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Review Anchor**: 0127d3ca23b1af5eb71f6caf7785980d559c0c2b

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

d- Steps 1–3 were delivered as sub-subtasks, each with its own a–j and reviews, each
fast-forwarded onto this branch. Step 4 is the validation below.

## Step Results

### Step 1: 303.1.1 — the reported defect only
- **Planned**: `review_block_set` reads strictly; reports decoded before `verdict_summary`;
  `\p{Cf}` summaries refused; AC1 and failure-path tests; repair and stop the scratch repair.
- **Actual**: done, squash `60ece248`. See its j- and the CHANGELOG entry.
- **Deviations**: none at this level.

### Step 2: 303.1.2 — `CWF::IO` and every call site
- **Planned**: the module, every `.cwf/` site, scripts, hooks, spawns and `t/` (§9).
- **Actual**: done, squash `3f12b997`.
- **Deviations**: most of the §9 `t/` conversion moved to 303.1.4 (Step 3a).

### Step 3: 303.1.3 — the old rule out, the new rules in
- **Planned**: docs, `check_perl5opt` deleted, `io_boundary`/`no_shell_spawn` rows,
  ROW 7 retired, the owner's `cwf-init` edit.
- **Actual**: done, squash `ab493b08`. The rules walk `.cwf/` only; `t/` was deferred
  (303.1.3 b- FR8).

### Step 3a: 303.1.4 — the tests' IO through `CWF::IO` (not in d-)
- **Planned**: not planned here; added at the owner's request after 303.1.3's
  retrospective ("303.1.4, the `t/` changes", with TC-16's non-executable-installer case).
- **Actual**: done, squash `aefad3b6`: `t/` converted, `t` walked by the checks
  (`t/test-suite-io.t`), TC-16 as a `t/` test.
- **Deviations**: this is the deviation: the 3-way split became 4.

### Step 4: Validation (303.1)
- **Actual** (on `aefad3b6`, 2026-10-18): `prove -rQ t/` — Files=169, Tests=3524,
  Result: PASS. `cwf-manage validate` — OK (reports only: 275 v2.1 trees, the owner-approved
  difference for task 260, 10 baselined warnings).
- g- runs e-'s cases end to end; 303's paused plans resume after 303.1's j-.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (checked end to end in g-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval (`t/` moved to 303.1.4 by owner decision)
- [x] If work deferred: Follow-up task created and linked (303.1.4, done)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered by 303.1.1–303.1.4; suite and validate green on the combined branch.

## Lessons Learned
A parent's f- over sub-subtasks always breaches the cap; the waive route fits it.

## Review: Owner Choice (Waived)

**State**: waived

303.1.1-303.1.4 make up the whole window, each reviewed in its own f- and g-

```text
window af570305c11103a33b38f898b3798602151dd259 phase f production 6171 cap 2000 files 702 end ec0b1c5019917233c861f17f2d90fc362c5113db kind waived
digest fe561d1515d8
```
