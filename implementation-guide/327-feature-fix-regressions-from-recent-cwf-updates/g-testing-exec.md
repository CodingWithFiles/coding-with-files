# Fix regressions from recent CwF updates - Testing Execution
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## Work in this phase
f-'s round-3 fixes, flagged `applied` at the round limit: the checkpoint subject
read-back reports a git failure through `CWF::Common::git_failed`; `_closed_by_squash`
loads `CWF::TaskState` itself.

## Test Results

### Functional Tests
`prove -rQ -j16 t/`: PASS (after the round-3 fixes). `cwf-manage validate`: OK.

| Test ID | Covered by | Status |
|---------|------------|--------|
| TC-1 agent close route | `t/seal-closure.t`, `t/workflow-manager-control.t` | PASS |
| TC-2 g- at the limit | `t/retrospective-round.t` D1 subtest | PASS |
| TC-3 owner waiver route | `t/retrospective-round.t` D1 subtest (waive route) | PASS |
| TC-4 exec size | `t/exec-size.t` D2 subtest | PASS |
| TC-5 empty close | `t/taskstack-end.t` D3 subtest | PASS |
| TC-6 phase ends chain | `t/workflow-manager-control.t` D4, `t/phase-closed.t` | PASS |
| TC-7 helpers | `t/phase-closed.t` (D7 round trip, D5 cases) | PASS |
| TC-8 delete guard | `task-workflow.d/delete` uses `checkpoint_stem`; suite | PASS |
| TC-9 FR4 | grep: no closure-cutover symbol or key in `.cwf/`/`t/` (remaining "cutover" hits are the privacy-lens cutover and rollout prose); FR4c test | PASS |
| TC-10 FR6 | five titles retired under Task 327 in CHANGELOG.md; BACKLOG.md removals committed here | PASS |

Live check: after f-'s close, `control` printed `continue` / `Next phase: /cwf-testing-exec`.

### Non-Functional Tests
- **NFR2**: new messages read: each names its object and gives a route.
- **NFR4**: refusal and owner-condition cases pass; seal verify tests unchanged.
- **NFR5 FR1**: "next reviewed phase" appears in 9 files across `.cwf/docs` and skills;
  each agrees with the glossary `flag` entry.
- **NFR5 FR5**: the pause rule is only in `.claude/rules/cwf-owner-questions.md`, and
  says only the owner's own message lifts it.
- **D1 evidence**: `cwf-manage validate` OK; no historical g- turns red.

### Size against plan
`cwf-exec-size --task-num=327`: "no comparison: d- not an integer".
Raw numstat over `.cwf/lib` and `.cwf/scripts` from the task baseline: 174 added,
147 deleted (net +27).

## Test Failures
- **NFR3 (size)**: FAIL. 174 production lines added against a cap of 80. Net growth is
  27 lines: most additions replace deleted code (the cutover block, the gate note).
  The overshoot is the closed-phase check (`phase_closed`, `_closed_by_squash`) and
  the review-round fixes. Owner accepted (net +27 is "a bit over"); size NFRs are
  to be net goals, a strong guideline, with large overshoots raised.

## Coverage Report
Every TC maps to at least one test; no coverage tool.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All TCs pass; NFR3 over the cap, accepted by the owner. Two review rounds; round 2 clean.

## Lessons Learned
A size requirement written as a cap on added lines measured the wrong thing; size goals
are net goals from now on.
