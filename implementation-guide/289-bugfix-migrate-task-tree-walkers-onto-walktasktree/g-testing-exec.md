# migrate task-tree walkers onto walk_task_tree - Testing Execution
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.2
- **Review Anchor**: bbdff45ad2bc206c036e10ee08ede707eb98b239
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (not root; permission cases ran, none skipped)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
d- Step 6: AC1–AC12 walked against the subtasks' `g-` records. Each subtask numbered
its own ACs; the cases below are named by subtask and case ID. Fail-first was
recorded in the owning subtask's `f-`. All PASS in the full run at the parent tip.

| AC | Owning cases | Status |
|----|--------------|--------|
| AC1 linked phase file | 289.2 TC-6.1 (gate, `t/subtask-gate.t`), TC-6.7 (inference, `t/taskcontextinference.t`); 289.3 TC-3, TC-7 (status view, `walker.t` #3, #5), TC-6 (`list`, `workflowfiles-v20.t` #9); 289.4 TC-5/5b (`validate`, `t/validate-workflow.t`), TC-16 (inference mtime) | PASS |
| AC2 the check's trees | 289.2 TC-3.1–3.5, `t/taskpath.t`; valid trees guard TC-3.6 | PASS |
| AC3 each entry point | 289.2 TC-5.1–5.3, 5.5 (`t/broken-tree-entry-points.t`: exit 65, banner, integrity first), TC-5.6 (every hook and the git part, `t/hooks-broken-tree.t`), TC-1.4/1.6/5.4 (`delete` step E → exit 2); 289.3 TC-2, TC-2b (status view, self-loop under `alarm`); 289.4 TC-11 (guard) | PASS |
| AC4 `delete` | 289.2 TC-1.1–1.6, `t/task-workflow-delete-containment.t` | PASS |
| AC5 unreadable / `r--` | 289.2 TC-6.2, 6.4, 6.6 (gate, primitives, history, `record-phase-sets`); 289.3 TC-8, TC-10 (status view); 289.4 TC-7/7d, TC-12–14; 289.5 TC-3, TC-5 | PASS |
| AC6 ESC names | 289.2 TC-1.5, TC-6.3 (`delete`, gate, banner); 289.3 TC-9, TC-14 (status view text and JSON); 289.4 TC-7b, TC-9, TC-15, TC-17, TC-18b/c, TC-19c (`validate`, inference, BACKLOG scan, checkpoint) | PASS |
| AC7 `-d` gates | 289.2 TC-1.2 (`delete`); 289.4 TC-13, TC-17–19 (the D11 sites) | PASS |
| AC8 one violation | 289.4 TC-7, TC-7c (`t/validate-walker.t`) | PASS |
| AC9 re-hierarchy | 289.1 TC-1–TC-6 | PASS |
| AC10 valid trees unchanged | see Non-Functional: re-run at the parent tip | PASS |
| AC11 wall times | see Non-Functional | recorded |
| AC12 recursion guard | 289.2 TC-4.1 (hooks-trap row); 289.4 TC-20 (call-shaped row 8), TC-21 | PASS |

Parent-level cases (e-):
- **TC-P1 / TC-P2**: 289.2, 289.3 and 289.4 each ran them at their tip. At the
  parent tip `.cwf/` differs from 289.4's (289.5), so TC-P1 was repeated here (below).
- **TC-P3**: 289.1 TC-1–TC-6.
- **TC-P4**: 289.2 TC-3.6.
- **TC-P5**: 289.2 TC-4.2, TC-5.6.
- **TC-P6**: 289.4 TC-20; the hooks-trap half 289.2 TC-4.1, extended by 289.5 TC-6.

289.5 amended two behaviours recorded above:
- 289.4 TC-14 (`record-phase-sets` under an unreadable ancestor) now exits 1, not 3.
- `WorkflowFiles::list` croaks on an unsearchable task directory.

Both changes are in 289.5's c- and g-, and the tests were updated there.

### Non-Functional Tests
- **AC10 (TC-P1) at the parent tip** (`bbdff45a`):
  - Script: `<scratch>/task-289/ac10.pl`.
  - Method: a scratch clone with this tip's `.cwf/` against 289.1's (`c4c8dea5`). Each
    clone is clamped with `fix-security`. Three runs per command.
  - Commands: status text, `--depth=-1`, JSON, and `validate --verbose`. Every exit
    was 0, every run byte-stable, and stdout and stderr were **IDENTICAL** for all
    four.
- **AC11**, median of three wall times (this tip / 289.1):
  - status text 1.076 / 1.036 s;
  - `--depth=-1` 1.139 / 1.097 s;
  - JSON 1.149 / 1.095 s;
  - `validate` 4.309 / 5.015 s.

  The status view is within 4%, which matches 289.3's and 289.4's noise band;
  `validate` is faster.
- **Security (NFR4)**: covered by the link, self-loop, ESC and dangling-root cases and
  TC-P5, all in the full run.
- **Reliability (NFR5)**: every refusal case asserts the tree is unchanged.
- **Full suite**: `prove -r t/` at `bbdff45a`: 146 files, 2961 tests, PASS.
- **`cwf-manage validate`**: OK. Before that, `fix-security` clamped two files
  (`record-phase-sets`, `delete`). The branch checkout for the ff-merge had left them
  at 0700 against a recorded 0500.
- **Permission cases**: ran, not skipped (not root).

## Test Failures
None.

## Coverage Report
No line-coverage tool. Every AC part in d-'s ownership table has a named passing
case above, fail-first in its owning subtask or marked guard.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC12 hold, each traced to a named passing case in its owning subtask. AC10 was
re-run at the parent tip because of 289.5 and is identical; the full suite passes.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings
