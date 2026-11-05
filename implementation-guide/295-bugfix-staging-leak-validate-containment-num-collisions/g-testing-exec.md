# Staging leak, validate containment, num collisions - Testing Execution
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.2
- **Review Anchor**: 66da595e257918214b4b8cba58e3d2223cd961fe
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
Run at checkpoint `66da595e` (no source change since). Fail-first results for each case
are in f- Step Results 1–3.

### Functional Tests

| Test ID | Test | Status | Notes |
|---------|------|--------|-------|
| TC-A1 | live index untouched, normal exit | PASS | TC-3 (Task 194), stat-dirty + untracked fixture |
| TC-A2 | live index untouched, exit 2 | PASS | TC-4 (Task 194) |
| TC-A3 | unwritable `.git` | PASS | TC-295-A3; skips as root |
| TC-A4 | output parity | PASS | TC-1..TC-7, TC-CONFIRM, cap tests unchanged |
| TC-A5 | private index cannot be replaced | PASS | TC-295-A5 |
| TC-A6 | stale private index not reused | PASS | TC-295-A6 |
| TC-A7 | fork child exits with `POSIX::_exit` | PASS (inspection) | `security-review-changeset:1545` `exec('git', @args) or POSIX::_exit(127)`; the END block it guarded is gone. Not automatable as planned: the captured git calls and the forked `git_check` both resolve `git` through `PATH`, so no `PATH` lets one find it and not the other |
| TC-A8 | leftover `.lock` (added in f- round 2) | PASS | TC-295-A8 |
| TC-A9 | unreadable index path (added in f- round 2) | PASS | TC-295-A9; skips as root |
| TC-B1–B4 | false/empty, reference, compile failure, rendering | PASS | `t/cwf-manage-validator-containment.t` |
| TC-B5a/b/c | reader gate | PASS | B5e1–e3, plus control B5e0 |
| TC-B6, B7 | broken tree → 65; Security row on that path | PASS | |
| TC-B8 | baseline gate | PASS | |
| TC-B9 | regression | PASS | phase-set-history, phase-baseline, section-refs-guard suites; also drift-note case B9 |
| TC-C1–C6b | collisions and unreadable trees refuse | PASS | `t/template-copier-collision.t`; mode cases skip as root |
| TC-C7 | re-run is not a collision | PASS | |
| TC-C8 | control byte rendering | PASS (inspection) | every path in `refuse_identifier_collision` goes through `diag_path` (`template-copier-v2.1:361,369`). Not automated, by owner decision: see "Slug grammar" below |
| TC-C9 | regression; unused identifier creates | PASS | `t/template-copier-stack.t` green |
| TC-C10 | false-value die in the walk refuses (added in f-) | PASS | |
| error_line | shared renderer (added in f- round 5) | PASS | `t/taskpath.t`, `t/phase-set-history.t` |

Targeted run: 9 files, 256 tests, PASS. Full `prove -r t/`: 153 files, 3120 tests, PASS.

### Non-Functional Tests
- **NFR1 (inspection)**: the only added git call is `rev-parse --path-format=absolute
  --git-path index` in `security-review-changeset`; `cwf-manage` and `template-copier-v2.1`
  add none (`enumerate_tasks` is a filesystem walk).
- **NFR4**: TC-B5 (reader gate), TC-B4 and TC-C8 (rendering): PASS.
- **NFR5**: every new test uses `isolate_git`/`tempdir` fixtures; TC-A1's mtime moves by
  `utime`; no `sleep`.

## Test Failures
None.

### Slug grammar (found by the testing-exec review, round 1)
f- Step 3 and the first g- run said a task-shaped name cannot hold a control byte. That
is wrong: `generate_slug` writes only `[a-z0-9-]`, but the strict reading grammar
(`$TASK_DIRNAME_RE`) accepts any character in the slug, so
`5-chore-a<ESC>b` is a valid task directory and TC-C8's planned fallback test could be
built. The owner chose to fix the grammar instead (slugs
`/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/aa`, at most `SLUG_MAX_LEN` characters, on read: what
creation writes) in its own task: BACKLOG "Task slug grammar accepts any character on
read". TC-C8 stays an inspection result here.

## Coverage Report
Every AC has a case; every new branch (copy/unlink failure, stale index, lock, unreadable
path, each containment path, each refusal rule, re-run skip) has one. Validation
criteria: fail-first recorded in f- ✓; `prove -r t/` green ✓; `cwf-manage validate` OK ✓;
no test writes outside its temp dirs ✓.

## Review Round 1 (superseded by round 2)
Run `66da595e2579-1791137706`. Security: no findings. Best-practice findings, owner
decisions:
1. TC-C8 inspection instead of the planned fallback test: the premise was wrong; a
   backlog item fixes the slug grammar instead (above).
2. TC-A7's inspection fallback lacked its reason: recorded in the row.

## Review Round 2 (superseded by round 3)
Run `66da595e2579-1791138196`. Security: no findings. Best-practice: the proposed slug
pattern used an alternation and admitted Unicode under `/u`, so read and write would
still differ. Owner decision: target `/\A[a-z0-9-]+\z/aa`, in the backlog entry and above.

## Review Round 3 (superseded by round 4)
Run `66da595e2579-1791138602`. Security: no findings, with notes for the future task.
Best-practice: `[a-z0-9-]+` is not "exactly what creation writes", since `generate_slug`
also collapses and trims hyphens. Owner decision: target
`/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/aa`. The security notes (the two readers disagree on a
newline; under a WARN outcome `diag_path` stays load-bearing) are added to the entry.

## Review Round 4 (superseded by round 5)
Run `66da595e2579-1791138948`. Security: no findings. Best-practice: (1) the read grammar
lacks creation's `SLUG_MAX_LEN` cap, and the test list the 50/51 boundary; (2) the readers
also disagree on the type segment (`[a-z]+` vs `\w+`), best fixed by one shared `qr//`
fragment. Owner decision: both added to the backlog entry.

## Review Round 5 (superseded by round 6)
Run `66da595e2579-1791139095`. Security: no findings. Best-practice: round 4's shared
fragment wrongly took in `is_task_shaped`, which is deliberately loose so that
`check_task_level` can flag a strict-rule failure as `bad-name`; built from the strict
fragments, an off-grammar directory would be skipped silently. Owner decision: share
fragments among the strict readers only, keep `is_task_shaped` loose, add a
still-task-shaped assertion to the tests, and correct the length-check reason.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/changeset-reviews/testing-exec/66da595e2579-1791139461/best-practice.md`

Round 6 findings, both applied to the backlog entry after review (owner decision: no
round 7, so this last BACKLOG edit is **unreviewed**; the follow-up task's own plan
reviews cover it):
1. The `/` slug test cannot exist as a directory name, and a 50-character slug is not
   flagged: tests now name the reader each case targets.
2. Tightening `parse_branch` would silently drop an off-grammar task branch
   (`TaskStack.pm:186`): branches now need the same off-grammar decision as directories.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case passes (TC-A7 and TC-C8 by inspection, reasons recorded); full suite
153 files, 3120 tests, PASS; `cwf-manage validate` OK. Six review rounds, all on the
testing record and the slug-grammar backlog entry it spawned; no code change in this phase.

## Lessons Learned
Six review rounds on one backlog entry's wording; deferred design belongs to its own task's plan reviews. Stop after one round.
