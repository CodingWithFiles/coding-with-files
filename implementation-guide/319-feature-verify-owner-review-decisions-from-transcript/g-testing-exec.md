# Verify owner review decisions from transcript - Testing Execution
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Review Anchor**: 73d52eca2edfd2e3816688d5569cef9f34af590f
- **Reviewers launched**: security,best-practice,privacy

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
Automated cases run in `prove -rQ -j16 t/` (`t/owner-dialog.t`,
`t/cwf-record-code-review-disposition.t`, `t/trust-files.t`, `t/privacy.t`,
`t/cwf-claude-settings-merge.t`, `t/v22-rounds.t`, `t/validate-hooks.t`, `t/io.t`,
`t/common.t`).

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Dialog records (AC1) | exit 0, path dialog line, fixed reason | round re-review, window defer and window waive record with the path line; waive seals the end the question named | PASS | live: owner tapped Re-review on f- round 3; recorded with `path dialog session … call …` |
| TC-2 | Not the owner's choice (AC2) | refused | pre-filled, Bash-output-only, sidechain, changed question/description, two questions, multi-select: no-question | PASS | |
| TC-3 | Location (AC2, FR8) | refused per kind | HOME, config dir, session id, not-found, ambiguous, four symlinks, FIFO | PASS | `not-owned` untested (needs a second uid); recorded in f- |
| TC-4 | Free text (AC3) | not-answered, owner route, no free text echoed | as expected | PASS | |
| TC-5 | Owner route (AC4) | --owner-route required; TrustFiles deny; staged 0600 script | as expected; script-copy residual asserted | PASS | |
| TC-6 | Fail closed (AC5) | refused; unknown type and truncated last line tolerated | as expected; also cycles and repeated uuids refuse `shape` | PASS | |
| TC-7 | Record path line (AC6) | renders, sealed, malformed refused, pre-task records read | as expected | PASS | |
| TC-8 | Active chain (AC7) | latest ask decides; rewound/compacted refused | as expected; adjacency added (`not-adjacent`) | PASS | |
| TC-9 | Controls (AC8) | refusals per control; matcher accept/refuse set | as expected | PASS | |
| TC-10 | Arguments and question (AC9) | exact JSON; flags refused; docs point at the procedure | as expected; question also refused for a stale round, stray file or mismatched window | PASS | |
| TC-11 | Settings merge | denies seeded idempotently, grants written and pruned | as expected | PASS | |
| TC-12 | Moved helpers | unchanged behaviour | ledger, stop hook, apply-artefacts, ActiveHours, hook --check tests pass | PASS | |

### Non-Functional Tests
- **Performance (AC10)**: `CWF::OwnerDialog::verify` on a generated 107 MB transcript
  (50,000 records of 2 KB). First run: 0.02 s with the ask near the end, but 28.75 s
  with the ask near the start, since every record after the first matching ask was
  decoded by pure-Perl JSON::PP. **Failed**; fixed under the owner's choice (see Test
  Failures). After the fix: 0.02 s and 0.03 s (the latter refused `not-adjacent`).
- **Live denies**: in a fresh session after the settings merge, a Write to a dummy
  `.jsonl` under the projects directory and to a staged owner script were both refused;
  NotebookEdit refuses any non-`.ipynb` path (f- Step 8).
- **Security / usability / reliability**: covered by TC-2/3/5/9 and the refusal tests'
  one-line, non-zero-exit and unchanged-file assertions; `cwf-manage validate` OK.

### Size against plan
- **Expected size**: 700 (d-)
- **Measured size**: 1321 production edit-lines (f-, 850b3ed..73d52ec)
- **Outcome**: over
- **Reason**: bought: four review rounds added the window binding (start, end, size), the adjacency rule, the shared round and artefact checks before the question, and the doc and POD to match

## Test Failures

**AC10, worst case (fixed).** Reproduce: a transcript whose matching ask is followed by
~50,000 records, then a Bash call; `verify` took 28.75 s. The owner chose to fix it in
the implementation: decoding restarts at each later matching ask, and stops once more
than 1000 records follow it (`$MAX_TAIL`; such a run is refused `not-adjacent`, as
`--dialog` must be the next call after the answer). At the owner's request the decoder
is Cpanel::JSON::XS or JSON::XS when installed, else core JSON::PP; both are tested.
Re-measured: 0.03 s.

**`t/test-suite-io.t` (fixed).** The first g- suite run failed: the new
`t/owner-dialog.t` did not call `tap_utf8`. The check lists files with `git ls-files`,
so it saw the file only once the f- commit tracked it, and the f- runs passed. Fixed by
calling `tap_utf8()`.

## Coverage Report

NFR3's refusal set is the gate: every FR2/FR3/FR6/FR8 refusal kind has its own test
except `not-owned` (needs a second uid). Full suite: see Actual Results.

## Review: testing-exec

Run key: `fcc54809012d-1796803152`

### Security Review

**State**: no findings

Summary: the transcript tail cap now lets one more record follow the owner's question before refusing, but it only bounds how long the check runs; the rule that no tool call may sit between answer and verifier is enforced separately and unchanged, and both refreshed hashes match the edited files

### Best-Practice Review

**State**: no findings

Summary: last round's tail-cap gap is closed: the question itself is no longer counted, so exactly the documented number of uuid-bearing records may follow it, the doc and comment say what is counted, and tests sit at the cap and one past it

### Privacy Review

**State**: no findings

Summary: the testing-exec window holds only the project's own file, module, task and branch names, hashes, run keys, public library names and synthetic test ids; nothing names a person, host, account or internal service

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-12 pass; full suite 193 files, 4156 tests, PASS; `cwf-manage validate` OK.
Owner steps done on the task branch: live denies (f- Step 8), a live dialog decision
(round 3 Re-review, recorded with its `path dialog` line), and AC10 (0.03 s worst case
after the fix). Two failures found and fixed here: the AC10 worst case and the missing
`tap_utf8` call.

Review round 1: security and privacy clean; best-practice found the tail cap counted
the ask itself (one record sooner than documented). Fixed, with tests at the cap and one
past it.

## Lessons Learned
The worst-case timing found a 30 s path the unit tests could not; a convention test that lists tracked files only sees a new test file once it is committed.
