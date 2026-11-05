# Align template-version headers in tasks 27-29 - Testing Execution
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.2
- **Review Anchor**: 5e1ec4014723a1bb450e2809397c359478611a24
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

## Test Environment

TC-2, TC-7 and TC-8 compare captured behaviour either side of the change, so this phase
took a **third** capture rather than reusing `f-`'s. `capture-baselines.pl verify` wrote
the same eleven invocations into
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/verify/` — same argv,
same filenames, same stdout/stderr separation, same manifest format as `baseline/`.
This one is taken **after** the checkpoint commit `5e1ec401`, so the evidence below is
against the committed tree, not the worktree `f-` measured. The changeset checks are
correspondingly run in the post-commit `3baff304..HEAD` two-dot form, which is what
`e-` TC-3 prescribes for this side of the commit.

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | eighteen headers read 2.1, nothing else does | 24 anchored `2.1`, 0 anchored `2.0` | 24 / 0 | **PASS** | anchors keep the prose line at `27-…/j-retrospective.md:156` out of the count |
| TC-2 | the mismatch warning stops firing for these three | each `hierarchy` stdout differs from baseline in the `Format:` line only; every stderr empty; `task-context-inference` exit 1 | one hunk per task, `3c3 Format: v2.0 → v2.1`; no `Version mismatch` in any `verify/*.stderr`; exit 1 | **PASS** | positive control, not containment |
| TC-3 | nineteen single-line edits tree-wide and nothing more | 19 entries; every `+`/`-` content line a `Template Version` line; no added file | 19 entries (18 × `1 1` + `t/task-reference-template-version.t` at `56 13`); shape clean; porcelain clean | **PASS** | `56 13`, not `51 13` — see below |
| TC-4 | the detector is unmodified | `.cwf/lib/CWF/TaskPath.pm` absent from TC-3's list | absent | **PASS** | read off TC-3's list; not a separate command |
| TC-5 | the warning still fires for a genuine mismatch | cases 1/2/5 collect 5 warnings with `$warnings[0]` naming the path; cases 3/4/6/7 collect 0 | 17 per-case assertions, all green, both directions | **PASS** | full assertion list below |
| TC-6 | TC-5 can fail | the inverted case fails; restoring returns the suite to green | failed as required; restored run green | **PASS** | failure text below |
| TC-7 | behaviour either side compared, not assumed | every difference explained | two differ, both explained | **PASS** | see "Differences and their explanations" |
| TC-8 | integrity output is unchanged | `validate` stdout byte-identical | `cmp` clean, 914 bytes | **PASS** | five `WORKFLOW` reports, the expected count |

**All eight pass.** No test failures, so the stop condition in `d-implementation-plan.md`
was never reached.

#### TC-3 — why the test file reads `56 13` and not `51 13`

`f-implementation-exec.md` records `51 13` for `t/task-reference-template-version.t`.
The difference is the five lines added between the two measurements, in response to the
robustness finding raised in `f-`'s changeset review: `is($n, scalar @CASES, 'every case
ran')` and its four-line comment. The **entry count is unchanged at 19** and no new path
appeared, which is what TC-3 and TC-4 actually assert; the per-file line counts are not
pinned by any criterion, and `b-` AC3 pins `1 1` only for the eighteen header files.

#### TC-5 — the full assertion list

S7 ran 18 assertions: the 17 the plan prescribes, plus the loop-completeness guard added
this task. Three per firing case, two per silent one, exactly as `e-` TC-5 describes.

```
ok 1 - detect_format: normal
ok 2 - warnings emitted: normal
ok 3 - first warning names the path: normal
ok 4 - detect_format: heading between the section and the field
ok 5 - warnings emitted: heading between the section and the field
ok 6 - first warning names the path: heading between the section and the field
ok 7 - detect_format: fenced example of the field outside the section
ok 8 - warnings emitted: fenced example of the field outside the section
ok 9 - detect_format: fenced example of the field inside the section
ok 10 - warnings emitted: fenced example of the field inside the section
ok 11 - detect_format: the section heading is matched case-insensitively
ok 12 - warnings emitted: the section heading is matched case-insensitively
ok 13 - first warning names the path: the section heading is matched case-insensitively
ok 14 - detect_format: a level-1 heading ends the section before the field
ok 15 - warnings emitted: a level-1 heading ends the section before the field
ok 16 - detect_format: no field
ok 17 - warnings emitted: no field
ok 18 - every case ran
```

Both directions are covered: assertions 3, 6 and 13 are the three fixtures that must
warn; 8, 10, 15 and 17 are the four that must not. A detector that warned
unconditionally would fail the second group.

#### TC-6 — the observed failure

Case 1's expected warning count was inverted `5` → `0` and `prove -r t/` captured to
`baseline/prove-inverted.out`:

```
    #   Failed test 'warnings emitted: normal'
    #   at t/task-reference-template-version.t line 130.
    #          got: '5'
    #     expected: '0'
    # Looks like you failed 1 test of 16.

#   Failed test 'S7 - detect_format takes the header when it is read'
t/task-reference-template-version.t ........
Failed 1/4 subtests
Test Summary Report
t/task-reference-template-version.t      (Wstat: 256 (exited 1) Tests: 4 Failed: 1)
Result: FAIL
```

The assertion discriminates. Restoring the value returned the suite to `Result: PASS`.
Note "1 test of 16", not 17: `next unless $want_warnings` skipped the inverted case's own
first-line match, which is the asymmetry that ruled out a hard-coded plan count made
visible.

**This capture predates the loop-completeness guard**, and the arithmetic is the proof:
16 is `17 − 1` against the seventeen-assertion file as it stood when TC-6 ran. The
eighteenth assertion was added later in the same phase, in response to `f-`'s robustness
finding, and against the current file the same inversion would read 17. The best-practice
reviewer caught the inconsistency and it is recorded here rather than papered over. The
guard's own demonstration is TC-6b below.

#### TC-6b — the loop-completeness guard can fail too

Not in `e-`'s plan: this assertion did not exist when `e-` was written. It was added
during `f-`'s review round and shipped without the teeth check `e-` TC-6 requires of
every other assertion in S7, which the best-practice reviewer raised as its finding. Run
now rather than argued away, using TC-6's own method — a mutation of the thing the
assertion exists to catch, which here is an early exit from the loop rather than a wrong
expected value. `last if $n >= 3;` inserted at the head of S7's loop,
`prove t/task-reference-template-version.t` captured to
`verify/prove-guard-mutated.out`:

```
    #   Failed test 'every case ran'
    #          got: '3'
    #     expected: '7'

#   Failed test 'S7 - detect_format takes the header when it is read'
Failed 1/4 subtests
t/task-reference-template-version.t (Wstat: 256 (exited 1) Tests: 4 Failed: 1)
  Failed test:  3
Result: FAIL
```

The guard catches exactly the silent-shrinkage failure it was added for: four of the
seven fixtures stopped running and the subtest went red rather than green-on-less. The
mutation was reverted (`git diff` over the file is empty) and the suite re-run.

### Non-Functional Tests

- **Performance**: no test, per `e-`. The change removes work and `b-` set no budget.
  Observed anyway: the suite ran 119–123s across four runs this task, within its usual
  spread.
- **Security**: FR4(a–e) discharged by shape, and the security reviewer's independent
  verdict on the committed changeset was **no findings**. No command construction, no
  git-output parsing, no new executable, no environment-variable read. The one live
  category, FR4(e) pattern risk, is TC-1 and TC-3 — both anchored, both pass. Scratch
  artefacts are under the effective-UID-derived leaf created `0700`; `capture-baselines.pl`
  now carries `0700` on its own `mkdir` too, closing the gap the misalignment reviewer
  named in `f-`. S7's fixtures keep `File::Temp::tempdir(CLEANUP => 1)`.
- **Reliability**: TC-7's stop condition is the test and it never fired. The failure mode
  that matters is silent corruption of a merged historical record; TC-3's tree-wide form
  is what would catch it, and it reports exactly the nineteen intended paths.
- **Usability**: TC-2's empty stderr **is** the usability outcome. Every helper that
  touches tasks 27–29 now begins with its own output rather than three mismatch blocks:
  `hierarchy` 736 → 0 bytes, the six per-task `status` calls 474/520/478 → 0,
  `task-context-inference` 736 → 0.

### Differences and their explanations (TC-7)

Every difference between `baseline/` and `verify/` is accounted for. Two streams moved;
neither is a regression.

| stream | baseline | verify | explanation |
|---|---|---|---|
| all eleven `.stderr` | 474/520/478, 736 ×4, 0 | **all 0** | the change itself — no mismatch left to report |
| `status-{27,28,29}-wf` stdout | 64 / 87 / 66 | 386 / 547 / 388 | at v2.0 the aggregator had no phase names to apply, so `--workflow` was byte-identical to the plain form. At v2.1 it enumerates the phases. Task 27 now lists its seven files at `Finished (100%)`. This is the correction the task exists to produce. |
| `task-context-inference` stdout | 269 | 270 | candidate ordering and the named workflow step; this session's own progress through the task, not the header change. `f-` measured 277 at a different point in the same session for the same reason. Exit status **1** at both, matching the manifest. |
| `hierarchy-*` stdout | 128 / 152 / 130 | unchanged | the one differing line is `Format:`, which is the same byte count in both |
| `validate` stdout | 914 | 914, byte-identical | `cwf-manage` does not call `detect_format` |
| plain `status-*` stdout | 64 / 87 / 66 | unchanged | v2.0 and v2.1 agree on the summary form |

**Negative half of TC-2, checked and clean**: no mismatch block naming any directory
*other than* 27, 28 or 29 appeared in the post-change capture. Had one, it would be a
report to the owner rather than a failure of this task — the `hierarchy` assertion is
tree-wide by construction.

**What was deliberately not quieted.** `.cwf/scripts/command-helpers/context-manager.d/version`
(exits 3) and `.cwf/scripts/validate-migration.sh` (exits 2) remain pinned to 2.0 and will
now complain about tasks 27–29 exactly as they already do about every other v2.1 task. No
header was reverted to silence them, and neither helper was edited. The detector in
`.cwf/lib/CWF/TaskPath.pm` is untouched, which TC-4 proves — it has stopped warning about
these three because the discrepancy is gone, not because it was silenced.

## Test Failures

None. TC-6's failure is an induced one and is the test passing, recorded above rather
than here.

## Coverage Report

`e-`'s targets are categorical, not a percentage, and all three are met:

- **100% of the eighteen files** verified changed, one line each, by count (TC-1) and by
  shape (TC-3) — inside a tree-wide check of 19 entries, so an accidental edit to any
  other tracked file would have been caught rather than merely unlooked-for.
- **Both directions of the warning** covered — three fixtures that must warn, four that
  must not, all seven green. Plus the loop-completeness guard, so a future edit cannot
  shrink that set silently.
- **Every acceptance criterion mapped**: AC1→TC-1, AC2→TC-2, AC3→TC-3, AC4→TC-4+TC-5,
  AC5→TC-7, AC6→TC-8, AC7→TC-5+TC-6. All eight test cases map back to at least one AC.

Full suite: `prove -r t/` → `Files=114, Tests=2281, Result: PASS`, captured to
`verify/prove-final.out` **after** the loop-completeness guard landed and after the TC-6b
mutation was reverted. This is the closing evidence for the shipped file, replacing the
earlier quoted-not-captured number.

`Tests=2281` is unchanged from the pre-guard runs, and that is correct rather than
suspicious: `prove`'s `Tests=` counts top-level results, and S7 is **one** of them
however many assertions run inside it. Measured rather than asserted —
`prove t/task-reference-template-version.t t/tasklayout.t` reports `Files=2, Tests=24`,
which is 4 subtests plus 20, not the 38 assertions those files actually run. The
best-practice reviewer expected 2282 and inferred from its absence that the closing run
predated the guard; the inference was reasonable and the premise is wrong. Its other
half — that TC-6's `16` is pre-guard arithmetic — was right, and is now recorded at TC-6
with TC-6b supplying the missing demonstration.

## Review: testing-exec

### Security Review

**State**: no findings

No report artefact: `review-report-preserve` writes none for a `no findings` lens
("security: nothing to preserve (no findings)").

The reviewer verified rather than accepted this phase's one affirmative security claim —
that `capture-baselines.pl` now carries `0700` on its own `mkdir` — and checked the three
structural collisions the new fenced blocks and `- **Key**: Value` lines could have
created against CwF's own wf-file parsers (column-0 `#` inside fences, fence balance,
Task-Reference key forgery). All clear. It also recorded, deliberately as an observation
and not a finding, that `capture-baselines.pl` interpolates `$ARGV[0]` into a scratch path
with no `..` rejection — safe here because the leaf is an author-typed literal and the
script is untracked throwaway, but worth auditing if that leaf ever comes from a slug,
branch name or config value. Carried here so the observation is not lost with the scratch
directory.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/278-bugfix-align-template-version-headers-in-tasks-27-29/changeset-reviews/testing-exec/5e1ec4014723-1789916726/best-practice.md`

### Findings and their disposition

One finding, in two halves. **The first half was right and is applied; the second rests on
a wrong premise and is recorded as such rather than silently dropped.**

- **Right: TC-6's evidence predates the loop-completeness guard, which therefore shipped
  with no teeth check.** Exactly so — `# Looks like you failed 1 test of 16` is `17 − 1`,
  which only holds of the seventeen-assertion file. The guard exists to stop coverage
  shrinking silently, which is precisely the failure mode only a mutation can confirm it
  catches, and `e-` TC-6 requires that check of every other assertion in S7. **Applied**:
  TC-6b above runs it — `last if $n >= 3` in S7's loop, `every case ran` fails
  `got: '3' expected: '7'`, mutation reverted, suite re-run. TC-6 now states plainly that
  its own capture is pre-guard.
- **Wrong premise: "with the guard the suite must report 2282".** `prove`'s `Tests=`
  counts top-level results, and an assertion added *inside* a subtest does not move it.
  Measured: `prove t/task-reference-template-version.t t/tasklayout.t` → `Files=2,
  Tests=24`, against 38 actual assertions. So `2281` is the right number before and after
  the guard, and its constancy is not evidence of a stale run.
- **Right in substance regardless: the closing number was quoted, not captured.** The
  reviewer reached the wrong conclusion from the right instinct — a number a later reader
  would rely on was not backed by an artefact under a leaf that survives. **Applied**:
  `prove -r t/` was re-run after the guard and after the TC-6b revert, captured to
  `verify/prove-final.out`, and the Coverage Report now cites that capture.

Everything else the reviewer checked it cleared, including the `done_testing`-over-plan
choice, both-direction coverage, strictures, and the absence of a permanent regression
guard over the eighteen edited headers — which it correctly read as the argued owner
decision at `b-requirements-plan.md:305` rather than a defect.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All eight test cases pass against the committed tree. The behaviour the task set out to
change — three version-mismatch blocks on every helper invocation that touches tasks
27–29 — is gone, and the evidence is a positive control (stdout diffed against its
baseline) rather than an absence check that a truncated capture would satisfy. The
detector that produced those blocks is unmodified and now has test coverage for the
warning itself, in both directions, with an observed failure proving the assertion
discriminates.

## Lessons Learned
The changeset this phase reviewed was 1 file / 213 lines, against 44 files / 3654 lines
at the task baseline. That narrowing is the anchor chain working, and it is why two
reviewers on a phase is enough here: there was one file to read.

TC-5 is the case worth carrying forward. Asserting that a warning is gone by grepping
for its absence passes on a truncated capture, on a helper that failed to run, and on a
stream redirected to the wrong place. Diffing the whole stdout against a recorded
baseline and asserting the sole differing line is `Format:` fails on all three.

TC-6b exists because an assertion arrived after the test plan closed. Adding the case
retroactively was correct, but it was a reviewer who noticed the gap, not the phase.
