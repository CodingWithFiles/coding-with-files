# finished task never leaves the task stack - Testing Execution
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.1
- **Review Anchor**: 201ff1ad1352f25fa4c5041e7f745a35faa4ec44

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

Each subtask ran its own cases, as planned: 283.1 owns TC-D and TC-I, 283.2 the rest.
Per-case results, red runs and fail-first gaps are in the subtask records, not repeated
here:
- 283.1: `283.1-feature-git-hook-dispatcher/g-testing-exec.md`
- 283.2: `283.2-bugfix-task-stack-rule/g-testing-exec.md` (includes the one-off)

This phase checks the two together on 283's branch, after both fast-forwards
(`66fc6241`) and f's glossary change (`ed02c308`).

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| P1 | `prove -r t/` on the merged branch | no new failures | 131 files, 2697 tests; only `t/backlog-roundtrip-live.t` test 2 fails | PASS | known, pre-existing failure |
| P2 | `cwf-manage validate` | OK | OK | PASS | after f clamped the fast-forward's permission drift |
| P3 | stack after 283.2 ended | `283` | `283` | PASS | the fix, on this repo |
| P4 | inference on 283's branch | conclusive, 283 | conclusive, correlated, 283 | PASS | |

### Non-Functional Tests
- Security, reliability and usability cases: in the subtask records, all PASS.
- Performance (NFR1): not measured, as planned.

### Merge gate (FR11)
- **By hand: PASS.** Run from the Bash tool, `sessionstart-hooks-check` with a startup
  payload printed the note once for a fresh clone of this branch (no `core.hooksPath`,
  6 `GIT_CONFIG_*` variables set), and printed nothing for this repo. The hook is
  registered under `SessionStart` in `.claude/settings.json`.
- **Fresh session: PASS.** The owner started Claude Code v2.1.282 in a fresh clone of
  `1eeb05d2` at a new, untrusted path (`task-283/fr11-clone-2`, no `core.hooksPath`).
  The trust prompt came first; the hook ran only after the folder was trusted. Asked
  to quote any "CwF git hooks" note, the session quoted one note, word for word: the
  `unset` sentence ("No git hooks path is set in this clone…"). The hook therefore
  agreed with the Bash tool: the harness's `GIT_CONFIG_*` (two `safe.directory`, one
  `http.proxyAuthMethod`) do not move the hooks path.
- **Observed: the note reaches the model, not the screen.** `SessionStart` stdout
  goes into the context, as designed. The owner saw nothing until asking, and nothing
  in the note tells the model to pass it on, although it is addressed to the user.

### Pass 2: the note shown to the user (f Pass 2)
- **Unit**: `t/sessionstart-hooks-check.t` 8 subtests PASS, including new L7 (JSON
  shape).
- **Fresh session: PASS.** Owner, Claude Code v2.1.282, a new untrusted clone
  (`task-283/fr11-clone-3`, no `core.hooksPath`) carrying the Pass 2 hook. After the
  trust prompt, the screen showed `SessionStart:startup says: CwF git hooks: No git
  hooks path is set in this clone, …`. Asked to quote any "CwF git hooks" text it
  received, the session quoted only the `additionalContext` copy ("a note shown to the
  user at session start (do not change this yourself; …)"). So `systemMessage` goes to
  the screen and not the model, as the hooks guide says. The reference page, as fetched,
  was wrong about this. The model gets the note once.

## Test Failures

None new. `t/backlog-roundtrip-live.t` test 2 fails as it did before this task.

## Coverage Report

No coverage tool (core Perl only). Every planned case has a test (subtask records).
Fail-first gaps are listed in 283.2's retrospective. The owner accepted them until the
end-to-end test before release.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Both subtasks' tests pass together on 283's branch, and the FR11 fresh-session merge
gate passed. Pass 2: the note is now shown on the user's screen, and the model is told
it was shown.

## Lessons Learned
Testing where the user looks (a fresh session, a new clone path) found that the note was not shown to the user.

## Changeset Review — Code (Waived)

**State**: waived

Owner waived pass 2: owner reviewed the hook change by hand; fresh-session integration test passed

```text
window 201ff1ad1352f25fa4c5041e7f745a35faa4ec44 phase g production 2996 cap 2000 files 157
superseded waived
digest 914968681542
```
