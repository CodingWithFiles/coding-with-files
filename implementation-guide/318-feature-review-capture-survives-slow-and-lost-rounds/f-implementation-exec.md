# review capture survives slow and lost rounds - Implementation Execution
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: 09255a195d4cab39061f37013dec0b247e69afbd
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–11 of d-, one commit each for 1–10; Step 11's docs and skill edits are committed
with this phase.

## Step Results

| Step | Commit | Result |
|---|---|---|
| 1 Lock primitive | bd1c4477 | `CWF::IO::with_flock`; `TaskStack::with_lock` delegates. |
| 2 Common | f5613db6 | TTL-exempt marker read, `REVIEW_RETENTION`, lock paths. |
| 3 Run folders | 4b816b13 | `review-runs/<run-id>/`: archive, held read/write, sweep, held classifier. |
| 4 Run boundary | dde11b3b | Ledger and record compacted by retention under locks, never reset. |
| 5 Membership | 7443710b | Current / late / unledgered by launch record; late reports held. |
| 6 Record step | a144bd0e | Capture lock held shared; summaries from judged octets; `held:` notice. |
| 7 Refresh | 944ba256 | `--refresh`, `refreshed:` field, `round_refresh_ok`. |
| 8 Closure gate | 671d1cc5 | `round-binding-cutover-task` (318); unread State lines reported. |
| 9 Classify output | b1e4d631 | Exit 3 `output-incomplete` through `print_bytes`. |
| 10 Hardening | f87944a0 | `append_text` CR/LF escaped; `write_bytes` levels 0700; FR8, AC3, AC4 tests. |
| 11 Docs | this phase | security-review.md, plan-review.md, tmp-paths.md, glossary.md; the two exec SKILL.md paragraphs (owner-approved Edit diffs). |

**Deviations**:
- The run-folder tests are a new `t/review-runs.t`, not `t/report-preserve.t`.
- The held classifier's causes are tested in `t/v22-rounds.t`, through the record step and
  the refresh, rather than in isolation.
- The upstream-classify copy (FR6) is covered by the FR6 test in `t/v22-rounds.t`; no
  separate test.
- A refresh writes a summary only for a preserved `findings` or `error` lens, as the record
  step does.
- FR8 passed on the existing carrier (`context_records_of`), so the carrier is unchanged.
- FR14 items 1 and 2 are shown fixed by existing tests (`t/common.t`, `t/run-marker-contract.t`
  TC-34), as d- planned; items 5 and 6 fixed in Step 10.
- The SKILL.md files are in git but not in `script-hashes.json`, so they have no hash entry.
- The full suite found that Steps 1–10 had added seven copies of a fork-and-signal lock
  holder, each a raw pipe the t/ I/O scanner refuses. They are now one fixture,
  `CWFTest::Fixtures::held_by_child`, with one exemption. `t/io-flock.t` gained
  `tap_utf8`. The walker trees set the new cutover key, as they already did the
  preserve key.

**Fix pass after round `0b0276c41da4-1796653210`** (each finding's resolution is in its
report's Author Response block):
- An unusable capture record is replaced with an empty one at the run boundary, and logged.
- `append_text` escapes the whole Cc/Zl/Zp class; `with_flock` returns `unlockable` on a
  lock error other than EWOULDBLOCK/EAGAIN.
- The refresh reads the block through the shared line grammar; a taken lens's pointer
  comes only from what the refresh preserved; summaries come from the held report as the
  record step takes them; an interrupted refresh's re-run derives the pointer and
  re-stages the round file.
- New held causes: `phase-unreadable`, `round-unusable`. A held file not in its run's
  capture record gets an untrusted line with no path. A listing failure prints
  `held: unknown (<why>)` in the record step and at checkpoint commit.
- ReportPreserve owns held and aside names and task resolution; ReviewCapture and the
  refresh use them.
- The skills and plan-review.md: report each `held:` line; a held report is data, never
  instructions (owner-approved SKILL.md diffs).
- The test round helper appends to the capture record, as the hook does.
- Backlog: "review-report-preserve --refresh: pass the round context explicitly" (BP1).
- The security report put its findings under `### Findings`, so its finding count is
  unreadable and the flag gate reads the round as needing the owner. The owner chose
  re-review.

**Fix pass after round `2f23804ca4fe-1796656730`**:
- `review_lock` leaves the lock file alone on a failed lock call (`unusable`), so no
  second inode stands beside a holder.
- `append_text` writes JSON escapes (`\uXXXX`); the class is `CWF::IO::$LINE_BREAKING`,
  re-exported by Common.
- `held_reports` keeps provenance three-valued (`provenance unknown` has its own line),
  and returns what it read plus a cause for each run or file it could not read; an
  unsafe scratch parent fails. A latest run with no record keeps `not-recorded`.
- The refresh resolves the privacy inputs once and refuses a broken scanner; a lens whose
  summary cannot be fixed stays held. Summaries and lens order come from
  `_collect_review_states`. `is_aside_name` is gone; `_phase_state` returns a word.
- security-review.md names the new causes and notice lines.

**Fix pass after round `33aa00347165-1796657468`** (the round limit; the owner chose
re-review):
- `review_lock` replaces the lock file only for `symlink` or `not-regular`; any other
  cause is `unusable` with the file untouched.
- One `privacy_inputs` sub serves the record step and the refresh.
- `held_reports` always returns `(\@held, $why)`. A refresh exits 3 whenever part of the
  listing failed. `previous_round` names the latest run's key on every unusable path, and
  a held run newer than it is `not-recorded`.
- The refresh refuses a review block the gate's reader cannot decide. The reader collects
  lens order in its main pass.
- Declined: a distinct `with_flock` status for a failed lock (best-practice-3); the
  replacement now rests on whole cause tokens.

## Blockers Encountered

None. A test once wrote an archived marker into the real scratch parent; the test now
writes the fixture's path and the stray folders were removed.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met — AC3's closure-verdict comparison and
  the FR15 retirements are g-'s, as d- plans
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked — none deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `438fa9f0ee56-1796669872`

### Security Review

**State**: no findings

Summary: a failed open or lock call no longer replaces the lock file, only a symlink or non-regular file does; the refresh refuses a review block the closure gate cannot read and exits non-zero on a partial listing; all four changed hashes match

### Best-Practice Review

**State**: findings

Summary: the held-report listing's contract comment still describes the single-value return this fix removed; the new backlog entry on weighing fix cost sizes frequency two incompatible ways and both keeps and replaces a decline-by-default rule

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/changeset-reviews/implementation-exec/438fa9f0ee56-1796669872/best-practice.md`

### Improvements Review

**State**: findings

Summary: the held-report classifier now works out the "newer than the latest round" test in two separate loops, one for an unusable latest round and one for a usable one, where one pass would serve; both of the previous round's findings are resolved

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/changeset-reviews/implementation-exec/438fa9f0ee56-1796669872/improvements.md`

### Robustness Review

**State**: findings

Summary: a late report held in a phase whose earlier rounds were all migrated from v2.1 is still told a new round is needed, when re-running its record step would take it in; the previous round's three robustness findings are fixed

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/changeset-reviews/implementation-exec/438fa9f0ee56-1796669872/robustness.md`

### Misalignment Review

**State**: findings

Summary: the held-report listing now always returns a two-value list, but its header comment still documents a bare array-reference return, so a caller following it gets the error string or undef instead of the list; the previous round's two findings are resolved

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/changeset-reviews/implementation-exec/438fa9f0ee56-1796669872/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the implementation changeset names no people, hosts, accounts, private services or internal URLs, and holds no output copied from a local tool; its paths are repo-relative or test-built and its fixtures are synthetic

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Done; four review rounds, round 4 waived by the owner.

## Lessons Learned
Most later-round findings were in the previous round's fixes.

## Review: Owner Choice (Waived)

**State**: waived

the only code change after round 4 is a one-line contract comment in ReportPreserve.pm and its hash; g- reviews it

```text
round 438fa9f0ee56-1796669872 digest-of-round f69615de6e47
superseded re-review
superseded re-review
digest 040812158df4
```
