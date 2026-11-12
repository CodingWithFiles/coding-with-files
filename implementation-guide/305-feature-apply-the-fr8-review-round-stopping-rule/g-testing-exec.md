# Apply the FR8 review-round stopping rule - Testing Execution
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Review Anchor**: 04f2cf59cdbc9e3995754d3bc6b623b7b9376821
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

### Functional Tests
The tests are in `t/limit-decision-agreement.t` (agreement, A) and
`t/limit-decision-units.t` (units, U). Rows marked "added in g-" had no test after f-.

| Test ID | Covered by | Status | Notes |
|---------|------------|--------|-------|
| TC-1 | A "below the limit"; `t/round-limit.t` unchanged | PASS | |
| TC-2 | A "every finding applied: agent close"; live in this task | PASS | f- round 7 was an agent close: `control` printed `agent close`, and the commit went through with no owner record. A post-commit tree change is covered by TC-7's step 9 cases, not by a commit-then-edit case. |
| TC-3 | A "the dropped flag…"; U "author_response_line" | PASS | Covers a missing line, an empty reason, another verb, a line in the reviewer body, and a body digest mismatch. Re-staging after the response is not exercised on its own. |
| TC-4 | A "--security is raise-only"; U resolutions | PASS | |
| TC-5 | A cases (security backlogged, designated dropped, author designation); A "in g-, a security fix…" (added in g-); U `is_security_finding` | PASS | The g- refusal of `applied` had no test after f-. A c- agent close is not exercised. |
| TC-6 | U `verdict_detail`; A "a flag out of range", "a count missing" | PASS | |
| TC-7 | A record conditions (limit, ignored, head, count), raised, step 9 integrity | PASS (partial) | Not exercised as decision cases: `.claude/settings.local.json` changed after the round, a lowered configured limit, and the probe failing. U covers the settings-file digest. |
| TC-8 | U lstat, `ignored_digest`, `integrity_set` (symlinks, fail-closed); A excluded script, new settings file, staged-only edit, commit since | PASS (partial) | Not exercised: an entry removed from the manifest with the script then edited, and preserve writing `ignored unreadable`. |
| TC-9 | A "the next phase is told…" (added in g-) | PASS after fix | **Defect found**, see below. |
| TC-10 | A "the configured limit, changed after a close" (added in g-) | PASS | Limit set to 2 and to 4 after the close: the decision, the walk and validate all still give agent close. The ineligible-round half is A's validate column. |
| TC-11 | A "the walk names the close…" (added in g-); live on this task | PASS | The live walk shows `code review: AGENT-CLOSED (round 72a414c8e6c9-1794476532; fixed unreviewed 0, dropped 1)`. Not covered: the walk run without git, and the retrospective-extras bullet. |
| TC-12 | A "control lines…" | PASS | |
| TC-13 | A "an owner waiver…"; A "a re-review opens round 4…" (added in g-) | PASS | |
| TC-14 | A "a v2.1 phase at the limit…" (added in g-) | PASS | |
| TC-15 | — | DEFERRED | The FR14 content is written in i- (d- plan), so this case runs after i-. |
| TC-16 | U "one home for the rule…" | PASS | |
| TC-17 | A AC17 loop: all four readers, one-line detail | PASS | |
| TC-18 | A "no agent route wrote an owner record" (added in g-); existing disposition tests | PASS | |
| TC-19 | U round grammar (no `limit` line); `cwf-manage validate` OK over Task 304 | PASS | |
| TC-20 | U round grammar; A "no limit line" | PASS (partial) | The below-limit half is not exercised. |

### Non-Functional Tests
- **Security**: TC-3, TC-5, TC-8 and TC-18 pass. The hostile-path scrub of the note uses
  the existing `scrub_token`, and the TC-9 defect came from that scrub.
- **Usability**: TC-12 passes. TC-3 to TC-7 assert the refusal text.
- **Reliability**: the TC-7 record cases and TC-19 pass. The NFR5 probe-failure input is
  not exercised (TC-7).
- **Performance**: none required.

## Test Failures

**TC-9: `note agent-closed` labels were mangled.** This is fixed in g-.
- **Reproduction**: an agent-closed f- with two applied security findings; run the g-
  producer. The note read `robustness-2?security-1`.
- **Cause**: the producer joined the labels with `,`, and every note field then goes
  through `scrub_token`. Its class `[A-Za-z0-9._/-]` has no comma, so the comma became
  `?`. The legend documented a comma-separated list the scrub could never emit.
- **Fix**: each label is now its own field, `note agent-closed <phase> <run-dir>
  <label>...|none`. The producer legend and `security-review.md` are updated, and both
  hashes are refreshed. The fix is in g-, not back in f-, because it is one line and
  this round reviews it.

**Fixture faults, not code:**
- TC-14 first set only f- to v2.1, and the decision rightly answered `uncountable`
  (`format-version-mixed`).
- TC-13 first wrote the re-review without its round digest, and the producer rightly
  refused a fourth round.

## Coverage Report
- 14 of 20 cases pass in full, 4 pass in part (TC-7, TC-8, TC-11, TC-20), and 1 is
  deferred (TC-15).
- TC-9 passes after the fix above.
- The partial sub-cases are listed in the table. Each is a variant of a condition
  that is tested by another route. None is a security bypass, except that the probe
  failing is untested. That path fails to `owner` by construction (`limit_decision`'s
  eval).
- Full suite: `prove -rQ t/` PASS (173 files, 3596 tests), run after the TC-9 fix.
  The TC-5 g- subtest was added afterwards, and `t/limit-decision-agreement.t` then
  passed on its own (25 subtests).
- `cwf-manage validate`: OK.

## Review: testing-exec

Run key: `910399b3aa1b-1794477947`

### Security Review

**State**: no findings

Summary: the test now saves its actual starting directory before switching into the temporary repo, and the wf file adds only plain review metadata with no fence, comment or record syntax, so nothing changes trust, paths or the integrity files

### Best-Practice Review

**State**: no findings

Summary: the directory-change test now saves and restores the directory it actually started in, as the rest of the test suite does, and the module it no longer calls there is still used elsewhere in the file, so no import is left unused

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-9 defect fixed in g-; round 2 clean.

## Lessons Learned
A scrubbed field cannot carry a separator its class excludes.
