# status drops missing phase files, reports 100% - Testing Execution
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.2
- **Review Anchor**: b3044571702523abc7c02916f7bc58321e48b724
- **Reviewers launched**: security,best-practice

## Goal
Execute `e-testing-plan.md` against the f- implementation (b3044571).

## Execution Checklist
- [x] Test plan read
- [x] Automated cases run (`prove -r t/`)
- [x] Manual / acceptance cases run (TC-16, TC-17, TC-27, TC-28)
- [x] Results recorded

## Test Results

### Suite (TC-18)
`prove -r t/`: **PASS**, 134 files, 2775 tests. `cwf-manage validate`: **OK**,
with no FR15 line.

### Automated cases: all PASS
| TC | Where | Result |
|---|---|---|
| TC-1, 2, 3a–e (feature + bugfix), 8, 10, 11a–d, 14, 20a, 22 | `t/task-state.t` (T285 block) | PASS |
| TC-9a/b, 11a/b, 19a–k, 20b–d, 21, 23a–c, record_candidate states | `t/tasklayout.t` | PASS |
| TC-4, 5a/b, 6, 7a/b, 10 (warning), 13, 15, NFR5 | `t/status-missing-phase.t` | PASS |
| TC-12 (TC-26/27/27b unmodified; TC-10/11/11b changed as f- lists), TC-22 gate | `t/subtask-gate.t` | PASS |
| TC-24a, 24c (existing too-new cases unmodified) | `t/security-review-changeset.t` | PASS |
| TC-25a/b | `t/template-copier-symlink-refusal.t` | PASS |
| TC-26 (moved locator) | `t/fence-converged-sites.t`, `t/fence-convergence.t` | PASS |
| TC-29a–l | `t/record-phase-sets.t` | PASS |
| TC-30a | `t/validate-workflow.t` | PASS |
| TC-30b | `t/cwf-manage-section-refs-guard.t` | PASS |

Red-first evidence (baseline source, stashed) is recorded in f- Step 2.

**Not automated: TC-24b.** An unknown step name gives no guard list. The helper
rejects an unknown `--wf-step` before `later_or_current_wf_files` is reached, so
the branch is defensive; it was verified by reading the code.

### TC-17: manual retrospective-gate check. PASS
Task 284's directory was copied into a scratch git tree, with
`j-retrospective.md` deleted, and `workflow-manager status 284 --workflow` was
run there:
```
Warning: task 284: phase file(s) counted as 0%: j-retrospective.md (absent)
+ 284 (bugfix): delete-task-refuses-a-task-with-no-commits - 25%
  ...
  - j-retrospective.md        Missing	(0%, absent)
```

### TC-27: this repository's first run. PASS (with owner decision)
- a. The report-only run listed 289 candidates. 285 were explained. **4 were
  unexplained**: the early v2.0 tasks 1-bugfix, 1-chore, 1-feature and 2-feature,
  which lack v2.0 phases. This stopped the run for the owner, as planned, and the
  owner chose to record them as they are.
- b. Cross-check: 161 baselined tasks, 160 agree. The one disagreement is Task
  260 (`b-` on disk, not in its baseline templates). 128 tasks have no baseline.
- c. `--write --include=1,2` wrote 289 records. The diff is exactly 289 inserted
  `- **Phase Set**:` lines. A second `--write` wrote nothing, and a report-only
  run after the review fixes lists `recorded: 289 task(s)`. Validate prints no
  FR15 line.
- d. NFR1: in `git diff <baseline> HEAD` over `WorkflowFiles`, `TaskLayout`,
  `TaskState` and `status-aggregator-v2.1`, no added line calls git, `system`,
  `exec` or `qx`. The only matches are the word "exec" in
  `f-implementation-exec.md`.

### TC-16: census. PASS
Every task's `state_done` was compared before (baseline source) and after (recorded):
**identical**. Before the write, with the change in place, only the four early
tasks differed (100 → 25), which recording them resolves. No FR10-affected task
exists in this tree.

### TC-28: migration installed. PASS
`.cwf/scripts/migrations/record-phase-sets` is tracked. Its `script-hashes.json`
entry records `0500` and sha256 `437ea522…f107968`, which matches the file. Its
working mode is 0500, and validate reports OK.

### Correction to f-: coverage of the exec-review fixes
f-'s "Review findings: dispositions" says g-'s changeset review covers the fixes
made after the f- review round. **It does not.** Those fixes were committed in
the f- checkpoint (b3044571), which is this phase's review anchor, so this
phase's changeset holds only this file. The fixes (TaskLayout `explained`,
`_type_set` and `plan_file_of`; the migration's walk-failure handling and its
`--include` warning; the TaskState per-name check; `phase_letter_of` in
security-review-changeset) are tested (TC-29k/l, the task-state.t
newline case, record_candidate `explained`) but have **not been through a
changeset review**. This is raised to the owner rather than assumed.

## Validation Criteria
- [x] Red-first cases shown failing on baseline, recorded in f-
- [x] All TCs passing (TC-24b by reading only)
- [x] TC-12: gate tests unmodified except the listed value changes
- [x] TC-27a/b: the unexplained candidates were put to the owner; no cross-check
      disagreement beyond Task 260
- [x] TC-16: no change
- [x] TC-28: migration tracked and hash-recorded
- [x] `prove -r t/` green, `cwf-manage validate` clean

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass. The only unplanned outcome was the four unexplained
early tasks, which the owner resolved.

## Lessons Learned
The census and git cross-check were the acceptance evidence that mattered. See j-retrospective.md.
