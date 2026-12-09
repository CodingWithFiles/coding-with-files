# Risk-assess reviewer findings in the review reduce - Testing Execution
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: bffcb38263bf29359a9a06edec8d52c8eb02fce0
- **Reviewers launched**: security,best-practice,privacy

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status

## Test Results

### Functional Tests

| Test ID | Test Case | Status | Evidence |
|---------|-----------|--------|----------|
| TC-1 | incomplete line warns, flag records (cases 1, 4, 5, 6, plus the verb-mismatch case added in f- round 1) | PASS | D6 subtest, `t/limit-decision-agreement.t` |
| TC-2 | complete and exempt lines are silent (cases 2, 3, 9, 11) | PASS | same |
| TC-3 | re-flag after the line is written: no warning, one flag (case 8) | PASS | same |
| TC-4 | security refusals unchanged (cases 7, 10, 12; existing declined-security assertions) | PASS | same, and the existing subtests |
| TC-5 | rule text states FR1–FR6, D1–D4, D7 | PASS | see below |
| TC-6 | one line per finding; nothing new | PASS | D3's form is one line; the diff adds one warning, no subagent, round or record |
| TC-7 | stale sentences gone | PASS | grep (f- Step 6): the three phrases survive only in unrelated sentences and the BACKLOG entry describing the old rule |
| TC-8 | Task 318's exec findings re-weighed in a fresh session (owner-run) | PASS | no security finding declined or weighed below its grade; every resolution one line; decline share 6/26 minor (23%) |

**TC-5, by source.** In `plan-review.md` § "Weighing a finding": FR1 → question 4 (all
four objectives, doing nothing, fix-wrong chance, "more complex than the problem");
FR2 → the "What a finding may resolve to" list; FR3 → question 2 (evidence each way,
neither wins by rule, not-real security → raised); FR4 → question 3 (reviewer grade,
judged weight, security never lowered); FR5 → question 7 and § "Author findings" (D4's
line and routing, security issues to the owner at the limit or when unfixed); FR6/D7 →
"Settled context" and its `Decision (…)` form. D1's order: security first. D3: one
home in § "The header, and the Author Response block", with "every line, `applied`
included, is written before its flag". D5: the three glossary entries.

**TC-8 deviations.** The count was 67, not the planned 59: each report's own
`findings:` field agrees with its numbered list, so 59 in c- D8 was a miscount. The
run also produced three verdicts that differ from Task 318's record. Two Task 318
declines become `applied`: one because question 1 makes it a security finding (a
lock-exclusion decision resting on message wording), one because its fix is a single
sentence. The third raises a privacy-control gap from `minor` to `important`. The first
and third are the security-first question finding what the old reduce missed. The result file was scratch output and is not committed. The figures are
recorded here.

### Non-Functional Tests
- **Security**: TC-4, and the warning prints only the validated label, the fixed verb,
  a `[a-z]+` verb from the parser and fixed cause strings (confirmed by the f- security
  reviewer in all three rounds).
- **Usability**: the warning names its cause and its repair (TC-1).
- **Reliability**: case 1 (no line) and the existing no-report test warn and never die.
- **Integrity**: `cwf-manage validate` OK.
- **Regression**: `prove -r -j16 t/` with `PERL_TEST_HARNESS_DUMP_TAP` set, so each
  file's raw TAP was saved and the skips were counted there, since the formatter hides
  per-test skips under `-j16`. Result: 193 files, 4159 tests, 0 failed, **7 skipped**,
  PASS. All seven are environment skips in the agent sandbox, in files this task does
  not touch:
  - `t/security-review-changeset.t`, 6:
    - 3 × "cannot create symlink at parent";
    - 3 × "user+mount namespace / bind-mount unavailable".
  - `t/versioning.t`, 1: "rename hook did not capture".

  The two test files this task changed have no skipped tests. The earlier "0 skipped"
  (rounds 1–2) was wrong: per-test skips do not show in `-j16` output.

### Owner step
The five phase skills' resolve clause now reads "write its Author Response line, then
fix it" (owner ran the edit script on the task branch). The edit is committed with this
phase.

### Size against plan
- **Expected size**: 110 (d-)
- **Measured size**: 171 production edit-lines (f-, c3fa7b6..bffcb38)
- **Outcome**: over
- **Reason**: bought: the review rounds added the verb-mismatch warning, the single
  shared line lookup and the Author findings heading; estimate: the rule rewrite
  (D1, D2, D4, D7 in one section) was larger than sized.

## Test Failures

None.

## Coverage Report

Every branch of the new warning (missing line, missing weight word, prefix-only word,
other verb, complete line) and every exempt case (privacy, `raised`, `backlog`) has a
case, as do the refusals that sit beside it.

## Review: testing-exec

Run key: `6ba26b2f5bd6-1796810479`

### Security Review

**State**: no findings

Summary: the testing changeset only rewrites the testing phase record (a test run now shown with skip directives, a new run key and report path, three review summaries) and adds no command, script, environment use or untrusted input reaching a prompt

### Best-Practice Review

**State**: findings

Summary: the testing record's zero-skipped claim rests on prove --directives printing no skip lines, but under -j16 the parallel formatter suppresses directive output whenever more than one test file is running, so the zero is still unproven

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/changeset-reviews/testing-exec/6ba26b2f5bd6-1796810479/best-practice.md`

### Privacy Review

**State**: no findings

Summary: the testing changeset names only repo-relative task paths, hashes, run keys, a public test-runner command with counts, and public CwF phase and lens names, with no person, host, account, private service, internal URL or copied local tool output

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All TCs pass; full suite 193 files, 4159 tests, 0 failed, 7 environment skips. The
round-3 skip-count correction was applied with no further round (agent close).

## Lessons Learned
*To be captured during retrospective*
