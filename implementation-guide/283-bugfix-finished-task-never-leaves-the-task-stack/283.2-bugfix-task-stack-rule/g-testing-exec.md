# task stack rule - Testing Execution
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Template Version**: 2.2
- **Review Anchor**: 6990835688bfc13b62ab5440e8d8a158dde39e51
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` at the f checkpoint (`6990835`): 131 files, 2697 tests; the one failure is
the known, pre-existing `t/backlog-roundtrip-live.t`. `cwf-manage validate` OK.

### Functional Tests

| Cases | File | Status | Red run (unfixed code) |
|-------|------|--------|------------------------|
| TC-A A1–A5, A7, A8; F1–F3; B3, B4 | `t/taskstack.t` | PASS | `taskstack-helper.out` (F, B3: 13–15 failed) |
| A6 (+ D12 detached null) | `t/taskcontextinference.t` | PASS | `inference.out` (test 2 failed) |
| TC-B B1, B2 | `t/template-copier-stack.t` | PASS | `template-copier-stack.out` (1–3 failed) |
| TC-C C1–C7 | `t/taskstack-end.t` | PASS | `taskstack-end.out` (1–3, 6–7 failed) |
| TC-E E1–E5 | `t/task-workflow-delete-stack.t` | PASS | `delete-stack.out` (1–2 failed) |
| TC-G G1–G10, TC-K K1–K5 | `t/taskstack-hook.t` | PASS | none: written with the part |
| TC-H H1, H1b | `t/subtask-gate.t` | PASS | `subtask-gate.out` (27 failed) |
| TC-J J1–J4, J6 | `t/githooks-state.t` | PASS | `githooks-state.out` (no functions: 0 run) |
| J5 (install unchanged) | `t/cwf-apply-artefacts-hooks.t` TC-I1–I18 | PASS | guard, unedited |
| TC-N N1–N10 | `t/cwf-apply-artefacts-hooks.t` | PASS | `apply-hooks-N.out` (18–19, 21, 23–25 failed) |
| TC-O O1–O5 | `t/githooks-copies.t` | PASS | `githooks-copies.out` (no functions: 0 run) |
| O6, O7 | `t/validate-security.t` | PASS | `validate-security.out` (22–25 failed) |
| TC-L L1–L8 | `t/sessionstart-hooks-check.t` | PASS | `sessionstart.out` (1–7 failed) |
| TC-M M1, M2 (M4b) | `t/cwf-claude-settings-merge.t` | PASS | `settings-merge.out` (22 failed) |

Red runs are in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-283.2/red/`.
Gaps in fail-first: the TC-A rule cases other than A6, and TC-G/TC-K, have no red run
(the module and the part did not exist, so they were written against the new code);
J and O went red only as a missing function, not as a wrong answer. The f Step 10 cases
(A8, B4, C7, E4, E5, N10, the D12 check) were written after their fixes, with no red run.

### Non-Functional Tests
- **Security (NFR4)**: A1 (no line echoed), A7, G7, G8, L2, L5, O2, O4, O5 pass.
- **Reliability (NFR5)**: the failed-write, lock-timeout and `end_guard` rollback cases,
  C3, E3, K2–K5, L3, N2, N6, N8 pass.
- **Usability (NFR2)**: every refusal names the line or task and the repair (A1, B1, C2,
  E2, F1, K3).
- **Consumer**: `t/pretooluse-planning-write-guard.t` passes (the plan named
  `t/planning-guard.t`; the guard's test is this file).
- **Performance (NFR1)**: not measured, as planned.

### Live checks, in this repository
- **One-off: PASS.** No checkout happened between the install (f Step 8) and this check;
  the live stack was byte-identical to `task-283/task-stack.at-planning` just before it.
  `task-stack peek` refused: "corrupt at line 1 (an extra line below the chain)", naming
  the repair. `git checkout bugfix/283.2-task-stack-rule` (the part's first run, under
  this session's 6 `GIT_CONFIG_*` variables) printed "replaced a corrupt task stack
  (line 1: an extra line below the chain) with the stack for the checked-out branch";
  the stack is now `283-bugfix-finished-task-never-leaves-the-task-stack`,
  `283.2-bugfix-task-stack-rule`; `task-context-inference`: conclusive, correlated, 283.2.
- **Validate window**: recorded in f (Steps 5a and 8); `validate` OK after the install.
- **Worktree exit status (git 2.43.0)**: with post-checkout exiting 1, `git worktree add`
  exits 1 and the worktree is created and listed. D15's claim holds, so
  `worktree-process.md` is unchanged. Anyone judging `git worktree add` (or
  EnterWorktree) by its exit status alone will read a made worktree as failed; the
  part's `[CWF] ERROR:` names `task-stack sync` as the repair.
- **Merge gate (FR11): OPEN.** It cannot run in the session that registered the hook.
  Evidence needed before merging 283: in a fresh session, in a clone with no
  `core.hooksPath`, the SessionStart note appears exactly once, and the hook saw the same
  `GIT_CONFIG_*` values as that session's Bash tool.

## Test Failures

None new. `t/backlog-roundtrip-live.t` test 2 fails as before this task.

## Coverage Report

No coverage tool (core Perl only). Every case in e-testing-plan.md has a test.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass; the one-off passed; the merge gate stays open for 283.
The best-practice findings (the fail-first gaps listed under Functional Tests) are
accepted by the owner: the tests are green but lack a red run, and an end-to-end test
before release covers them. The retrospective records it.

## Lessons Learned
Cases written in f with a red run saved per file left g with only the live checks.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/changeset-reviews/testing-exec/6990835688bf-1790346362/best-practice.md`
