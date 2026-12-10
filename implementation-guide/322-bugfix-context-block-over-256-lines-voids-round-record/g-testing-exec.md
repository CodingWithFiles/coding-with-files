# context block over 256 lines voids round record - Testing Execution
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Review Anchor**: 95491102c55eee8bc7edfee7c4babb6881aee862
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

### Deviations from e- (owner decisions, 2026-12-10)
- **The record-less latest-round waiver was dropped at f-.** e- TC-19 (d), TC-21's `--window` cases, TC-22, TC-23's window wording, TC-24's `latest`/`cover` flag and TC-26 tested it, and go with it.
- **The drop left the sibling looping.** The sibling's shape (TC-29 a) is a record-less latest round whose redo halts over the cap. With the existing routes, the record-less round made step 0 decline (`record-absent`), so the owner's over-cap window waiver never started the next window, and every redo halted again. The test showed it: `# credited none record-absent`, `cap exceeded`. The owner chose a producer-only fix over restoring the dropped route. When the latest round has no record and the current owner record is a verified over-cap window waiver, that waiver stands for the letter's rounds (`round_records`, and the `$prev_round` decline in `resolve_anchor_end`, through one `window_waived` check). The waived window started no later than the rounds' mark, so dropping them can only widen the next window. The sibling then closes on two owner choices: waive the window, then waive the round that follows. AC3's "one waiver" becomes two. The refusal text, `checkpoint-commit.md` and both exec skills name the route. The BACKLOG entry "A latest review round with no record has no route when its redo halts over the cap" is deleted.

### Functional Tests
| Test | Where | Status | Notes |
|------|-------|--------|-------|
| TC-1–TC-5 | `t/security-review-changeset.t`, `t/alignment-resolve.t` | PASS | pass 1 |
| TC-4b | `t/security-review-changeset.t` | PASS | dropped declared rules |
| TC-14 | `t/io.t` | PASS | pre-322 per-path block |
| TC-15 | `t/security-review-changeset.t`, `t/trust-files.t` | PASS | `blank` fixture |
| TC-19 | `t/waiver-cover.t` | PASS | (a), (b), (c), (e), (f), (h), (i), (j); (d) dropped |
| TC-20 | `t/waiver-cover.t` | PASS | index, HEAD, commit, rename, no baseline, a non-sha `git` answer; commands quoted |
| TC-21 | `t/waiver-cover.t` | PASS | `blocked`, `deleted`; window cases dropped |
| TC-22 | — | dropped | grammar unchanged |
| TC-23 | `t/waiver-cover.t` | PASS | covered rounds named |
| TC-24 | `t/security-review-changeset.t` | PASS | probe after the waiver; `record-deleted` |
| TC-25, TC-26 | — | n/a | a recorded latest round's waiver binds through `owner_round_record`, unchanged |
| TC-27 | `t/waiver-cover.t` | PASS | latest, earlier, `record-deleted` with and without the answer |
| TC-28 | `t/waiver-cover.t` | PASS | whole-file scan, symlink, discard route; never rewritten |
| TC-29 (a) | `t/security-review-changeset.t` | PASS | halt → window waiver → round under the cap → its waiver covers the record-less round; no exception without a verified window waiver, or with a round waiver |
| TC-29 (c), (d) | `t/waiver-cover.t` | PASS | three rounds is the limit; one waiver closes it, with the cover line |
| TC-29 (e) | `t/waiver-cover.t` | PASS | show and restore |
| TC-29 (f), (g) | `t/security-review-changeset.t`, `t/waiver-cover.t` | PASS | an edit after the waiver counts; a later record-less round is not covered |
| TC-29 (b), (h), (i) | — | not separately tested | (b) is (a) with no earlier round; (h) is the existing `reports-uncorroborated` (TC-L4); (i) is (a)'s third run |
| TC-30 | grep; `t/review-runs-unaccounted.t` | PASS | the grep finds nothing; `rest-x` is `malformed` |
| TC-31 | `t/waiver-cover.t` | PASS | the digest waiver format is unchanged, so (c) is the pre-change record |

### Owner step: the sibling's real state
This branch's CwF was laid over a copy of the affected project's stuck state. There, the first round has a record, two later rounds (the latest among them) have none, and the owner has waived the over-cap window. f- Step 8 then started at that waiver's end (step 0) and stayed under the cap. Before the fix, the same state fell back to the baseline and halted far over it. No new owner choice was needed. The rest of the walk (the reviewers, the round waiver and the checkpoint) was not run on the copy, because reviewer capture is tied to this repository's scratch directory. The owner accepted `t/waiver-cover.t` TC-29 for those steps.

### Non-Functional Tests
- **Security (NFR4):** a git-held record refuses in the recorder, the producer and the checkpoint; a die is never read as no cover (TC-20); a covered report is never rewritten, and a symlinked one refuses (TC-28). The redo exception widens a window and never narrows one.
- **Usability (NFR2):** TC-27.
- **Maintainability (NFR3):** tests read `CWF::IO::CONTEXT_MAX_LINES()`.

### Size against plan
- **Expected size**: 920 (d-)
- **Measured size**: 869 production edit-lines (f-, 96873a9..315605b)
- **Outcome**: within

## Test Failures
None open. The full suite passes (195 files, 4214 tests), and `cwf-manage validate` is OK.

Review round 1 (`8182e7f469ad-1796914897`): all six findings were applied.
- The deleted-record commands are shell-quoted.
- `record-deleted` without the cover answer no longer advises a re-run.
- The redo exception and the git grammar branch have negative tests.
- The discard command is filled in per covered round.
- The owner-step paragraph is generalised (privacy).

Review round 2 (`b575981d4278-1796917545`): security found nothing.
- Two best-practice test gaps were applied: the unverified-waiver case now asserts the declined credit, and a control-byte path is tested.
- The privacy finding was declined by the owner. Round 1's report says only that an unnamed project's copy is a scratch copy, which identifies nothing.

## Coverage Report
By named critical path, as e- sets: every `waiver_cover` answer, every `at`, and each consumer's branch. No line coverage tool is in use.

## Review: testing-exec

Run key: `780f5bf5b747-1796932971`

### Security Review

**State**: no findings

Summary: the testing-exec diff only records round 2 in the testing phase file and adds two stricter tests, one that an unverified waiver still declines credit and one that a control byte in a printed git path is escaped and quoted

### Best-Practice Review

**State**: no findings

Summary: both round-2 test additions discriminate: the unverified-waiver credit check would fail without the verified guard, and the control-byte test would fail without the escape branch; the phase-file update records the round faithfully

### Privacy Review

**State**: no findings

Summary: the testing-exec changeset names no people, hosts, accounts, private services, internal URLs or local tool output; the new phase-file text repeats only the owner's reason for declining a privacy finding, and the new test data is made up

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned cases pass or are recorded as dropped; the `window_waived` producer fix added; the sibling's copy opens its next round at 827 lines, under the cap. Full suite: 195 files, 4214 tests. Three review rounds, the last clean.

## Lessons Learned
A throwaway clone of the adopter's state was the decisive test; use it for adopter-driven bugfixes.
