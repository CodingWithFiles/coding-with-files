<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 318
     Window start: dc6f13db8db3b5980fa26642235f59a9fd41336f   Run key: dc6f13db8db3-1796718238
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the TC-11 row names its file; the coverage sentence excepts FR12, FR13 and FR15 (the AC5 check); NFR5's removal logging cites the retention test and states the refresh removal has none. The record claimed more than it showed, read by every later phase (Useful)
- best-practice-2: applied — AC1 re-run per subtest: every 318 subtest that runs at the baseline fails, the rest never run there; the pinning tests are named as e- planned (Correct)

## Best-practice review: testing-exec changeset, Task 318

**Scope.** I read the changeset and the source list. I enumerated every listed source directory with Glob, and all of them were present. The changeset contains:
- a one-line contract comment in `.cwf/lib/CWF/ReportPreserve.pm` and its manifest hash;
- three sentences reworded in the BACKLOG entry on weighing fix cost;
- eleven BACKLOG entries retired into CHANGELOG with evidence notes;
- the `f-` review block refreshed and closed (Finished, waived);
- the `g-testing-exec.md` test record.

It has no Go, SQL, web, hook, skill or agent-prompt change, so the golang, postgres, agentic-saas and claude-code sources did not apply. I checked against:
- perl `documentation.md` and `testing-debugging.md`
- software-design `traceability.md` and `validation.md`
- product-development `estimation.md`
- requirements `precision.md`

**What I found consistent:**
- **`held_reports` comment.** It now matches the code. Every return in `held_reports` (`ReportPreserve.pm:833-891`) is a two-value list: `([], undef)`, `(undef, $why)` or `(\@held, $why|undef)`. The documented hash keys match what is pushed, plus `cause`, which `_classify_held` sets. This settles the previous round's stale-comment finding (perl `documentation.md` #96: a stale comment is worse than none).
- **BACKLOG wording.** The reworded text is now internally consistent. Frequency uses the five bands of "The probability spectrum" and the other factors use low/medium/high. The decline-by-default rule is gone, which matches the closing "replaces the blanket" paragraph.
- **`estimation.md`.** The size record (1100 expected, 2180 measured, "over", with a reason) states the miss openly and names its cause. That fits the advice to measure forecast accuracy in both directions.

What remains is in the `g-` test record's trace from requirement to evidence.

## Findings

1. **The test record's trace from requirement to test has gaps, and its coverage sentence claims more than the table shows.**
   - **TC-11 row names no test file.** `g-testing-exec.md`, Test Results table: the row reads "FR8 end-to-end test, f- step 10". `e-testing-plan.md:39` says "Each TC names its file", and every other row names one. The test exists at `t/security-review-changeset.t:3402` (`318 FR8: an exec phase's summaries reach the next phase's changeset`). A reader of `g-` cannot find it from the record.
   - **The coverage sentence overclaims.** The Coverage Report says "Every FR and NFR has a named test above". FR12 (tmp-paths convention), FR13 (discard-path docs) and FR15 (backlog retirement) have no row. They are settled by the AC5 doc and backlog check, which is a review, not a named test.
   - **One NFR5 clause is not evidenced.** NFR5's "every held-report removal logs a line" (`e-testing-plan.md:121`) is not cited anywhere in the record.

   Source: `~/analysis/software-design-best-practice/best-practice-analysis/traceability.md` § "Trace From Goal to Scenario to Decision": keep the chain from each requirement to the scenario that tests it; a high-priority scenario with nothing below it is an open risk.
   Fix: name the file on the TC-11 row, reword the sentence to "every FR and NFR has a named test or the AC5 check", and cite the removal-logging test.
   Grade: Useful, minor

2. **The AC1 baseline evidence is per file, so it cannot show that each new test failed before the fix.**
   - **File granularity hides individual tests.** The AC1 paragraph lists 13 of 16 changed test files as failing at `e38e82e3`. A file fails if any one test in it fails. So a new test that passes at baseline but sits inside a failing file is invisible to this check. Such a test is testing the wrong thing.
   - **The checklist item is not met as worded.** `e-testing-plan.md:144` requires "each behaviour test seen failing at the baseline; pinning tests named". The tests the plan expects to pass at baseline (the FR8 summary test, and FR14 items 1 and 2) sit in `security-review-changeset`, `common` and `run-marker-contract`. The record lists all three as failing and never names those tests as pinning. The three files it does call pinning or refactor-only are different files.

   Source: `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` #232 and #234: "A test that passes before you write the fix is testing the wrong thing."
   Fix cost: moderate. Re-run the AC1 worktree with per-subtest TAP output (`prove -v`) and record which subtests fail or pass at baseline. Alternatively, narrow the AC1 claim in the record to file level and say so.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the test record names no file for the end-to-end summary test, says every requirement has a named test though three are checked only by review, and its before-fix baseline is per file, so it cannot show each new test failed first
```