# Make reviewer reports recoverable - Testing Execution
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.2
- **Review Anchor**: 1f10e9962edad99eef92ed75f611264368d82a1e
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (isolated throwaway repos; no case reaches the live scratch dir)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none at `g`)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -r t/` at `g`: **119 files, 2560 tests, PASS** (baseline before the task: 117 files,
2436 tests). `cwf-manage validate`: OK. After the round-4 fixes (see `f`'s Changeset Review
Round): **120 files, 2567 tests, PASS**, validate OK. The round-4 tests all failed first
against the code before their fix: TC-9b (now a verdict-bearing genuine report), the
`dirwalk.t` restore-failure case, TC-37's `.claude`/`.git` rejections, and
`t/atomic-write-fchmod.t`.

### Functional Tests

Fail-first was recorded as each step was built (log kept in scratch during `f`; transcribed
here). "By construction" marks guards against the new mechanism misfiring, which the
pre-change code could not do.

| Test ID | Where | Fail-first | Status |
|---------|-------|------------|--------|
| TC-1 (FR1) | `t/pretooluse-changeset-review-capture.t` | exempt: passed on first run, as the exemption expects | PASS |
| TC-2 | `t/review-report-preserve.t` unmodified after Step 2 | exempt: regression | PASS |
| TC-3 | `t/report-preserve.t` | absent-module red (cannot compile before Step 2) | PASS |
| TC-4 (AC3h) | `t/report-preserve.t`, five concurrent preserves | exempt | PASS |
| TC-5 (NFR4) | `t/report-preserve.t` + hook half | red: reviews dir symlinked outside left a directory outside (first extraction); round-3 case (task tree symlinked to `.claude/skills` inside the repo) red against the round-2 module, 2 assertions | PASS |
| TC-6 | `t/review-report-preserve.t` | red: no State line in the header | PASS |
| TC-7 | `t/common.t` | red: `capture_record_line` undefined | PASS |
| TC-8 | `t/artefacthelpers.t` | red: the boundary left the old record | PASS |
| TC-9 | capture hook | red ×7: plant kept the slot, nothing moved aside, no tamper line | PASS |
| TC-10 | capture hook | by construction | PASS |
| TC-11 | capture hook | oversize half by construction; the append-failure half changed in round 3 (below) | PASS |
| TC-12 | capture hook | by construction | PASS |
| TC-13 | capture hook | red ×4: no copy at hand-back | PASS |
| TC-14 | capture hook | red ×1: no preserve failure logged | PASS |
| TC-15 | helper + classify | red: lens read `capture-absent` | PASS |
| TC-16 | helper + classify | red: substituted scratch exit 0; untrusted not refused | PASS |
| TC-17 | classify | red ×3 | PASS |
| TC-18 | classify | by construction (dating already came first) | PASS |
| TC-19 | helper | red ×3: unrecorded report copied into the tree | PASS |
| TC-20 | helper | red ×2: author response read as `destination-exists` | PASS |
| TC-21 | classify | by construction (the classify wrote nothing) | PASS |

**Changed in `f` by the review rounds, owner-approved:**
- **TC-11, append-failure half.** The plan said to abort the capture. After round 3 the report
  is written anyway and the log names the errno: it then reads as untrusted, so it classifies
  `error`. Aborting had turned a `findings` verdict into a silent `capture-absent`.
- **Added:**
  - `t/dirwalk.t`, the `CWF::DirWalk` unit cases.
  - TC-9b: an unrecorded report dated in the run's first second is moved aside with a neutral
    log line, and the genuine report takes the slot (as rewritten in round 4).
  - Marker failure removes the emptied record.
  - A declared-`error` copy with no scratch report reads `error`.
  - Scalar-context cases.
  - FIFO cases for the record, the marker and the disposition helper.
  - Task-dir and task-tree swaps.
  - A reaped scratch dir.

### Non-Functional Tests
- **Performance (NFR1)**: the hook path adds no subprocess. The `findings` test runs
  in-process through `classify_text`, and the hook suites' timings are unchanged.
- **Security (NFR4)**:
  - TC-5, TC-9, TC-16, TC-17 and TC-19 pass.
  - Hook stdout is empty on every new path.
  - Every write from the unsandboxed hook walks from the git root through real directories.
  - Every mode change is an fchmod on the open handle.
- **Usability (NFR2)**: `source-untrusted` and `source-diverged` appear only in the helper's
  existing vocabulary and `refused (<cause>)` line shape.
- **Reliability (NFR5)**: the full suite is green, and every test uses the isolated-repo default.

## Test Failures

None at `g`.

## Coverage Report

No coverage tool; coverage is by case. Every b- AC and every d- Step 5/6 case has a named test
(table above). Every new cause token, and every tamper and unknown branch, has at least one
test that reaches it.

**AC2 (live).** The `f` rounds went through the new capture path:
- Round 1: five copies were placed at hand-back, the REDUCE re-staged them unchanged, and the
  log was clean.
- Rounds 2 and 3: preserve placed 5 of 5, and the classify returned `run-attribution: ok` and
  `changeset-context: present`.

No round was evidence-free and no report was laundered. This phase's round is below.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Summary: test record shows five planned fail-first cases as "by construction" without listing them as owner-accepted exemptions, and gives no fail-first result for the tests added to fix review-reported defects

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/testing-exec/1f10e9962eda-1790160025/best-practice.md`

**Owner disposition:**
1. **Accepted as exemptions:** TC-10, TC-11 (oversize half), TC-12, TC-18 and TC-21. Each one
   guards against the new mechanism misfiring, so the pre-change code cannot fail it.
2. **Fail-first not done** for the cases added during the review rounds. They pass now, but
   no run shows them failing against the pre-fix code. The one exception is the round-3
   containment case in TC-5, which was shown red first. The rest are:
   - the scalar-context cases;
   - the marker failure removing the record;
   - the FIFO cases;
   - the task-dir and task-tree swaps;
   - the reaped scratch dir;
   - TC-9b as first written (its round-4 rewrite did fail first);
   - `t/dirwalk.t`'s original cases (its round-4 and round-5 additions did fail first).

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- TC-1 to TC-21 pass. `prove -r t/`: 120 files, 2567 tests, PASS. `cwf-manage validate`: OK.
- Fail-first:
  - Recorded for the planned cases.
  - The five "by construction" cases are owner-accepted exemptions.
  - The review-round additions made in `f` have no fail-first (owner decision).
  - Every test added for rounds 4 and 5 failed first against the code before its fix.
- The owner asked for the Step 11 fixes to be reviewed, since the checkpoint had put them in
  `f`. Three extra rounds ran by hand during `g`:
  - **Round 4** reviewed the Step 11 fixes and found a regression: the first-second
    move-aside. It was fixed.
  - **Round 5** reviewed those fixes and found one issue: the base-path denylist was
    case-sensitive. It was fixed.
  - **Round 6** reviewed the round-5 fixes, and all five lenses returned no findings.
- Details are in `f`'s Changeset Review Round.
- AC2 (live): every round classified with `run-attribution: ok`, and no round was
  evidence-free.

## Lessons Learned
The review-round tests added in `f` have no fail-first run. Tests added from round 4 on were run red first, as they were written.
