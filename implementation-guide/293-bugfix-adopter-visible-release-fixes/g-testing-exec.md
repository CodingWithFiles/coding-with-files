# Adopter-visible release fixes - Testing Execution
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.2
- **Review Anchor**: 8d54aa1b2a4431396012bdf8fc724bdc5ce905b0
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

Run on `8d54aa1b` (f checkpoint): `prove -v` over the seven plan files — 7 files, 147
tests, PASS; output in scratch `prove-g-targeted.out`.

### Functional Tests

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1.1–1.3, 1.5–1.9 | adopter skill scan, dedupe, containment, FIFO, link coverage, `core.symlinks=false`, live superset | PASS | each failed against the baseline module in f- |
| TC-1.4 | dangling citing link → unscanned, no die | PASS | already held at baseline (guard, not a defect case) |
| TC-1.7 (stray) | `.cwf/stray/cwf-y/SKILL.md` does not cover link `cwf-y` | PASS | added after robustness 3 |
| TC-2.1–2.4 | `preserve_cutover_unconfigured` / config shape (8 configs × 3 asserts) | PASS | |
| TC-2.5–2.10 | validate note: present/absent per key, tasks, shape; exit status unchanged | PASS | |
| TC-2.11 | unsearchable task root, key unset → validate exits 1 and completes | PASS | added in f- (exit 13 crash found by full suite) |
| TC-2.12 | task root with no parseable task → no guessed number | PASS | added after robustness 1 |
| TC-3.1–3.4, 3.6 | named task per-phase view; `--no-workflow`; no-arg unchanged; JSON `workflow_files`; unknown id | PASS | 3.1/3.4 failed on baseline |
| TC-3.5 | v2.0 task JSON well-formed | PASS | existing residual subtest |
| TC-4.1–4.8 | `control` next skill per type/phase; last; unknown; v2.0; no echo; non-Finished; skill text | PASS | 4.1 failed on baseline |
| TC-5.1–5.3 | install: last line restart+`/cwf-init`; silent under `CWF_UPDATE`; none on abort | PASS | |
| TC-5.4–5.5 | update: last line restart, no `/cwf-init`; none on laydown failure | PASS | |
| TC-5.6 | staging-failure `die_msg` carries the notice | NOT EXECUTED — code-read | `cwf-manage:784` appends `$RESTART_NOTICE`; not injectable without a seam (plan's fallback) |
| AC5 no-op | a no-op update ends with the notice | PASS | added after bp review 1: second `update v0.0.2` in `Task 292 TC-1` subtest |

### Acceptance Criteria
- AC1: TC-1.1–1.9 ✓
- AC2: TC-2.5–2.10 ✓; silent here (293 ≥ 274; live validate shows no note). Gate
  decisions match baseline except a non-object `workflow`/`closure`, which died before and
  now reads as the default — the intended fix (TC-2.3).
- AC3: TC-3.1–3.6 ✓; `/cwf-status` text corrected.
- AC4: TC-4.1–4.8 ✓; live `control --current-step=f-implementation-exec --task-num=293` →
  `Next workflow step: /cwf-testing-exec`.
- AC5: TC-5.1–5.5 and the no-op case executed ✓; TC-5.6 code-read only (not executed);
  `INSTALL.md` update line.
- AC6: `prove -r t/` 150 files / 3067 tests PASS; `cwf-manage validate` OK; five entries
  retired (CHANGELOG Task 293).

### Non-Functional Tests
- Security: TC-1.3/1.4/1.5 (containment, non-regular files via `read_regular`), TC-4.6
  (no echoed text), TC-2.3 (malformed config cannot switch the gate off) — PASS.
- Reliability: TC-2.7, TC-2.11 (validate never dies on config shape or an unreadable
  root), TC-1.5 (no hang) — PASS.
- Usability: TC-2.5/2.6 (note names the key and a number), TC-5.1/5.4 — PASS.
- Performance: not measured (NFR1 "no measurable change"); full suite 56 s wall, as before.

## Test Failures

None in this phase. During f-, the full suite caught one defect the plan missed (validate
crashed, exit 13, on an unsearchable task root with the key unset); fixed and covered
(TC-2.11) before f- closed.

## Coverage Report

Every new branch has a case: four `control` answers, each `@UNSCANNED` cause, each
predicate arm of FR2 (including the failed-scan and unreadable-root arms), both FR5 entry
points with their suppression and failure paths. No line-coverage tool is used here.

## Review coverage gap (closed by a manual re-review)

f-'s changeset round reviewed the tree before its findings were applied; the fixes
(read_regular, typed trap, `find_base_dir` fallback, anchored coverage, CONFIG category,
test-helper reuse) were committed in f-'s checkpoint `8d54aa1b`. This phase's changeset
is anchored at that commit, so it does **not** contain them, and f-'s "Review Follow-up"
line saying g- would cover them is wrong. The fixes are tested (suite green) but
unreviewed. Owner decision: accept, or re-run a review round over `1bd341b..8d54aa1b`'s
fix delta. Both g- reviewers recommend the re-review (the delta includes the fixes for
f-'s security finding).

**Owner decision: re-review.** The five f- lenses were run by hand over the fix delta
only: the reviewed tree was rebuilt as `1bd341b` + f-'s changeset artefact (tree
`0553e77e`) and diffed against `8d54aa1b`, excluding `implementation-guide/` (338 lines,
10 files). The run was outside a marker-driven round: the capture hooks filed what they
caught under g-'s live `testing-exec` marker (one report preserved into g-'s run directory,
moved out as misfiled), so no reports are committed; the verdicts and dispositions are
recorded here.

| Lens | Verdict | Disposition |
|------|---------|-------------|
| security | no findings | `read_regular` closes the final-component swap; no trap path fails open |
| best-practice | findings | TC-2.12 passed even if validate crashed: applied, now asserts no note and that validate completes |
| improvements | no findings | |
| robustness | findings | 1: rethrowing any non-Unreadable error from the advisory note would lose validate's integrity report: applied, now the phase-baseline pattern (`rethrow_if_broken`, else a stderr line and no note; Unreadable silent). The stderr arm is not test-injectable today (no callee dies otherwise). 2: same as best-practice. Advisory `FB_CROAK` decode: not taken, matches the codebase's substituting readers |
| misalignment | no findings | |

`cwf-manage` sha256 refreshed (no foreign commits since `8d54aa1b`). `prove -r t/` 150
files / 3067 tests PASS; `cwf-manage validate` OK.

## Review: testing-exec

### Security Review

**State**: no findings

Summary: the testing-exec diff is a prose test record with no code; it correctly reports that the post-review security fixes are tested but unreviewed, and recommends re-reviewing that delta.

Changeset-context: present; run-attribution: ok.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/changeset-reviews/testing-exec/8d54aa1b2a44-1791115376/best-practice.md`

Summary: no-op update was passed by code-read though the harness could run it — applied, now executed; code-read rows shared the PASS mark — applied, TC-5.6 now reads NOT EXECUTED; the post-review fixes favour a fresh review round — left to the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
150 files / 3067 tests PASS; validate OK; fix-delta re-review closed the coverage gap.

## Lessons Learned
A manual follow-up round has no route; the hooks misfiled it (BACKLOG).
