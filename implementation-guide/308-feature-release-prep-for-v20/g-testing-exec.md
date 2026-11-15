# Release prep for v2.0 - Testing Execution
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: d707060df2b9848335e9e93cb1dfde2c246568d7
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (the `t/` harness, template pool present: B1 finding)
- [x] Execute test cases
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## Test Results

`prove -rQ t/` at the f- checkpoint (d707060d): Files=176, Tests=3666, PASS. `cwf-manage validate`: OK (33 baselined).

### Functional Tests

| Test ID | Where | Status | Notes |
|---|---|---|---|
| TC-1 (AC3a) | `t/unsupported-layout.t` (class, trap, lookups, raise sites, brief record and layout hash croak); `t/tasklayout.t` D3 subtest (F1, F3/F3b, F4, F5, F6, F7, F8 verdicts) | PASS | After the g- review (best-practice-1): `t/unsupported-layout.t` "TC-1: the B1 shapes, both directions" adds F2 (refuses), F9, F10a and F11b (pass), F10b and F11a (refuse). |
| TC-2 (AC11) | `t/unsupported-layout.t` (message parts, hostile name `(withheld)`, no control byte, not a BrokenTree) | PASS | |
| TC-3 (AC3b) | `t/unsupported-layout.t` AC3(b), 19 helpers, exit 66 + message, phase file byte-identical, non-phase file still updated; `t/template-copier-collision.t`; `t/workflow-manager-control.t` TC-4.5 | PASS | |
| TC-4 (AC3c) | `t/pretooluse-planning-write-guard.t` Task 308 subtest | PASS, partial | v2.0 sibling allows the v2.2 crown write; v2.0 stack top denies. No test runs the `post-checkout` githook on a v2.0 branch; `expected_for_head` (what it calls) is covered in `t/taskstack.t`. |
| TC-5 | `t/taskstack.t`, `t/taskcontextinference.t` TC-308, `t/subtask-gate.t` | PASS | Inference changed in f-'s review (deviation 7): a branch vote for a v2.0 task now makes the result `uncorrelated`; the test asserts both directions and the `reasons`. |
| TC-6 | `t/contextinheritance.t` Task 308 | PASS | |
| TC-7 | `t/status-aggregator-walker.t`, `t/validate-workflow.t`, `t/cwf-manage-phase-baseline.t`, `t/migrate-v21-to-v22.t`, `t/record-phase-sets.t` | PASS | Subtask refusal to `@UNDETECTED` now only for mixed/mismatch (f- deviation 7). |
| TC-8 (D3) | `t/tasklayout.t` D3 subtest | PASS | |
| TC-9 (AC4) | `t/phase-set-history.t` | PASS | `git diff --stat b141fc40 HEAD -- t/phase-set-history.t` is empty: the B3 assertions run unchanged. |
| TC-10 (AC5) | `t/cwf-claude-settings-merge.t` | PASS | |
| TC-11 | `t/versionrouter.t` ("never routes to v2.0", failed before the narrowing per f-); `t/inheritance-task-id.t` TC-2 (exit 66 through both dispatchers) | PASS | |
| TC-12 (AC10) | `t/cwf-manage-update-end-to-end.t` Task 308 subtest | PASS | |

### Non-Functional Tests
- **Security**: hostile-name fixtures pass at every print site (TC-2, TC-5–TC-7, TC-10). `cwf-manage validate` OK after each hash refresh; each refresh named only files edited that turn.
- **Usability (NFR2)**: TC-2.
- **Reliability (NFR5)**: TC-12; AC9 classified in f- (Step results, "Re-fixtured or removed").
- **Performance (NFR1)**: none planned.

### Recorded checks

- **AC1, AC2 — removal audit** (`git grep -n` per removed name, excluding `implementation-guide/`, `BACKLOG.md`, `CHANGELOG.md`; `.cwf/templates` incl. symlinks; `script-hashes.json`; `.claude/settings.json`): no stale reference. `context-inheritance-v2.0`/`status-aggregator-v2.0` remain only in `t/cwf-claude-settings-merge.t` (the prune test). `migrate-v1-to-v2.sh`, `rollback-migration.sh`, `.cwf/docs/migration.md`, `.cwf/migration-backup`, `CWF::WorkflowFiles::list`: no references. `CWF::WorkflowFiles::V20` is kept: the frozen v2.0 name set read by TaskLayout and phase-set history. The VersionRouter v2.0 route is gone; two comments say a v2.0 task is refused before routing. Side note: `.gitignore:24` ignores `.cig/migration-backup/`, a pre-rename path; harmless.
- **AC6 — FR6** (`git grep -n -E 'v2\.1|2\.1|v2\.0|a-plan\.md|[Dd]eprecated'` over README, INSTALL, DESIGN, CWF-PROJECT-SPEC, CLAUDE, COMMANDS and `.cwf/docs`): 74 hits; 3 contrary, **fixed in g-**: `.cwf/docs/context/tools.md:26` ("1.0, 2.0 or 2.1" → "2.1 or 2.2; a task in the v2.0 phase-file names is refused"), `.cwf/docs/workflow/phases/implementation-execution.md:5` (dropped "(v2.1 only)"), `.cwf/docs/workflow/workflow-overview.md:31` ("The v2.1 workflow" → "The workflow"). The other 71: glossary v2.1/v2.2 mechanics (17), v2.1 deprecated/migrate (18), `-v2.1` helper names (12), v2.0 unsupported naming v1.1.307 (9), other deprecations (6), Claude Code 2.1.x builds (5), task or section numbers (4).
- **AC7 — FR7** (`git grep -n -i -E 'task tree|trees|workflow step'`, same set): 45 hits; 2 not permitted, **fixed in g-**: `.cwf/docs/glossary.md:1473` and `.cwf/docs/conventions/hash-updates.md:77` ("unmigrated trees" → "unmigrated phase files"); plus `glossary.md:793` ("migrate the tree" → "migrate the task's phase files"), found beside them. The other 43: the task hierarchy incl. "broken task tree" (19), worktree/working tree (12), directory or git trees (11), the Task 306 alias line (1).
- **AC8 — FR8** (names extracted from the six docs and `design-alignment.md`, compared with `cwf-manage help`, `git ls-files .cwf/scripts`, `.claude/skills`, the `CWF-PROJECT-SPEC.md` keys and the per-type symlink sets): one unmatched, **fixed in g-**: `CWF-PROJECT-SPEC.md:63` called `wf_step_config` "read until the next minor release", contrary to `design-alignment.md` §4; it now says "a deprecated alias read for one release past v2.0.x". No other unmatched entry.
- **AC9**: every B2 hit classified in f- (Step results).
- **AC12**: `git rev-parse 'v1.1.307^{commit}'` = `b141fc406b96d28223e852f527f1f02ff21e6072`, run by the agent (read-only); the plan names the owner as its runner, for confirmation.

## Test Failures

None in `prove`. The recorded checks found 7 doc lines contrary to FR6–FR8 (above), fixed in g-: one-line wording edits to docs the f- sweep missed. The three hashed ones (`glossary.md`, `hash-updates.md`, `implementation-execution.md`) had their sha256 re-recorded; `validate` OK.

## Coverage Report

No line-coverage tool is used. Plan coverage: TC-1–TC-12 each map to a test above; the remaining gap is TC-4's `post-checkout` githook run on a v2.0 branch (the `expected_for_head` it calls is tested).

## Review: testing-exec

Run key: `b86fda155f19-1794741367`

### Security Review

**State**: no findings

Summary: the new test builds every fixture inside a self-cleaning temporary directory, spawns no process, scopes its two overrides to the one test, and only adds checks that v2.0 layouts are refused; the phase-file edits are records only

### Best-Practice Review

**State**: no findings

Summary: the v2.0 refusal test now builds every planned shape and checks both directions, so the earlier record gap is closed; the record's prove totals are unchanged from before the new test was added and may predate it

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All twelve test cases pass; TC-4 has the coverage gap named above. After g-'s doc fixes: `prove -rQ t/` Files=176, Tests=3666, PASS; `cwf-manage validate` OK. AC1, AC2, AC4, AC6–AC9 met; AC12 checked, for the owner to confirm.

## Lessons Learned
*To be captured during retrospective*
