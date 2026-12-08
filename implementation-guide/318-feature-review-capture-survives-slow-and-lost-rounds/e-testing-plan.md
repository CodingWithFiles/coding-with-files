# review capture survives slow and lost rounds - Testing Plan
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: 09255a195d4cab39061f37013dec0b247e69afbd

## Goal
Show that every FR and NFR of b- holds, through tests that fail on the baseline commit
(AC1) and pass after, plus the one-off AC3 history measurement and the AC5 doc and backlog
checks.

## Test Strategy
### Test Levels
- **Unit**: `CWF::IO` (`with_flock`, `append_text`, `write_bytes`), `CWF::Common`
  (`read_run_marker(path =>)`, lock paths), `CWF::ReportPreserve` (run directory, held
  primitives, classifier), `CWF::TaskState` (cutover, State-line rejects, `refreshed:`).
- **Integration**: the hooks driven with real payloads against a scratch parent in a
  temp dir: capture, ledger, run boundary, record step, refresh, classify, closure gate.
- **System**: one test driving every component over one marker, ledger and clock (NFR3);
  the FR8 end-to-end run across two phases.
- **Acceptance**: the AC table below; AC3's history measurement and AC5's doc check, at g-.

### Test Coverage Targets
- Every FR and NFR has at least one named test case below; every AC maps to one.
- Every refusal cause added by the task (`refresh-*`, `capture-busy`,
  `capture-lock-unusable`, `source-untrusted`, `output-incomplete`, the held causes) is
  hit by a test that asserts its message names the file, round and next step (NFR2).
- AC1: each new test is run against the baseline (`e38e82e3`'s code, i.e. before f-) and
  seen to fail, except the tests AC1 marks as pinning (FR8, FR14 items already fixed).
- Regression: `prove -rQ -j16 t/` green; `cwf-manage validate` OK at every f- commit.

## Test Cases
### Functional Test Cases
Each TC names its file; f- may add cases, never drop one.

- **TC-1 (FR1)** `t/subagentstop-changeset-review-capture.t`
  - **Given**: a ledgered reviewer of round R; the clock 3 h after R opened.
  - **When**: it stops.
  - **Then**: captured under R's run key with its own verdict.
- **TC-2 (FR2 a, b)** capture tests
  - **Given**: R's reviewer still running; R+1 of the same phase opens (a), or a later
    phase's round of the same family (b).
  - **When**: R's reviewer stops.
  - **Then**: its report is held under `review-runs/<R>/`; the later round's slot, record
    and capture record are byte-identical before and after.
- **TC-3 (FR2 c)** `t/review-report-preserve.t`
  - **Given**: R's record taken with the lens `capture-absent`.
  - **When**: the late report arrives.
  - **Then**: held; R's record, the closure gate result and the anchor unchanged; it
    counts for nothing in the next round's prior-report input.
- **TC-4 (FR2 d, FR3)** `t/review-report-preserve.t`
  - **Given**: TC-3's held report, then two more run boundaries (one per family).
  - **When**: `review-report-preserve --refresh` for R.
  - **Then**: the verdict is in R's record; the round file carries `refreshed:` naming
    the lens; the `## Review:` block updated; the held file removed.
- **TC-5 (FR3 refusals)**
  - **When**: a refresh meets a planted held report, an altered one, a superseded round,
    a Finished phase, a lens with a verdict, a not-yet-recorded run.
  - **Then**: each refuses with its named cause; the report stays held.
- **TC-6 (FR3 re-run)**
  - **Given**: a failure injected after the round-file rewrite.
  - **Then**: the `held:` line reads `refresh-incomplete`; a second run finishes.
- **TC-7 (FR4)** preserve and `cwf-checkpoint-commit` tests
  - **Given**: a held report for the phase.
  - **Then**: a `held:` line naming the round and the refresh command appears at record
    time and at the checkpoint.
- **TC-8 (FR5)** `t/artefacthelpers.t`
  - **Given**: a plan round open; a changeset boundary runs with a concurrent plan-family
    ledger append (and the reverse).
  - **Then**: every reviewer attributed, or the loss logged.
- **TC-9 (FR6)** `t/review-report-preserve.t`, `t/upstream-classify.t`
  - **Given**: round 1 with a security summary; round 2 security `capture-absent`.
  - **Then**: round 2's security record holds no round-1 text.
- **TC-10 (FR7)** `t/closure-gate.t`: a pointer to another round's report leaves the lens
  uncorroborated post-cutover; unchanged pre-cutover; the config key moves the cutover.
- **TC-11 (FR8)** end to end: an exec phase with findings, then the next phase's changeset
  context: a clean summary arrives; one failing `record_free_text_ok` arrives as a path.
- **TC-12 (FR9)** `t/review-report-preserve.t`: a capture holding the lock; the record
  step returns `capture-busy` within its (test-shortened) bound; the lens reads unreviewed.
- **TC-13 (FR10)** `t/security-review-classify.t`: stdout to `/dev/full` exits 3 with one
  stderr line; both exec skills name exit 3.
- **TC-14 (FR11)** `t/closure-gate.t` and a checkpoint-commit test: a malformed and an
  unknown-token State line are each warned with file and line, never echoed text; the file
  is not rewritten.
- **TC-15 (locks, D5)** `t/io-flock.t`, `t/taskstack*.t`: as d- Step 1 (coexist,
  timeout, block, unlockable reasons, nested dies, release on die); TaskStack keeps
  blocking, polling, `$HELD` and its messages.
- **TC-16 (run directory, D2)** `t/report-preserve.t`: as d- Step 3, including the aside
  name not listed and retention by run-id epoch.
- **TC-17 (boundary, D3)** `t/artefacthelpers.t`: as d- Step 4, including a planted lock
  FIFO/symlink replaced and compacted, a directory there logged `capture-lock-unusable`,
  and an over-bound record logged by size.
- **TC-18 (FR14)** items 1–2 cited to `t/common.t` and `t/run-marker-contract.t` TC-34;
  item 3 (marker symlink replaced and logged) in `t/artefacthelpers.t`; items 5–6
  (`append_text` CR/LF, `write_bytes` 0700) in `t/io.t`; item 4 fixed or carried.

### Non-Functional Test Cases
- **Performance (NFR1)**: a seeded-many-rounds fixture; one capture and one ledger hook
  run read only bounded files (asserted by size, not timing).
- **Security (NFR4)**:
  - the existing forged-marker refusal tests still pass, unmodified;
  - a reviewer launched past the join limit of an abandoned round, with no later round,
    is refused and logged (Task 273);
  - a forged and a future-dated ledger entry each attribute nothing;
  - a lock timeout with a foreign or expired reviewer is refused, not held;
  - the capture hook's write-failure branch exits 0, empty stdout, one diagnostic line,
    no report (backlog TC-5).
- **Usability (NFR2)**: every new refusal message asserted to name file, round and next
  step (see coverage targets).
- **Maintainability (NFR3)**: one test drives the capture hook, the ledger hook, classify,
  preserve and compaction over one marker, ledger and clock, asserting one membership and
  one open/ended answer per reviewer.
- **Reliability (NFR5)**:
  - the ledger, capture record and run directories stay under their bounds after many
    seeded rounds, and capture still works;
  - every held-report removal logs a line;
  - **AC3 history check (g-, not `t/`)**: the closure verdict of every committed phase
    of Tasks 310–317, computed at `68ce35fd` and at the head, is equal.

## Test Environment
### Setup Requirements
- Each test builds its own scratch parent and repo under `File::Temp`, owner-only; none
  touches the real scratch parent, `~/.cwf` or the real `implementation-guide/`.
- Clocks are injected (the existing marker tests' pattern); lock bounds and the poll
  interval are set sub-second through package variables, and assertions are on results,
  not wall-clock.
- Concurrency (TC-8, TC-12, the refresh race) uses forked children with explicit
  hand-off files, as the existing TaskStack lock tests do.

### Automation
- `prove -rQ -j16 t/`, run in the background at g-; each new file also runs alone.
- AC1 baseline check: run the new and changed test files against a worktree at the
  pre-f- commit, record which fail there.
- AC3: a scratch script computing the closure verdicts at both commits; the output is
  recorded in g-.

## Validation Criteria
- [ ] TC-1 to TC-18 and the non-functional cases pass.
- [ ] AC1: each behaviour test seen failing at the baseline; pinning tests named.
- [ ] AC2: the NFR4 cases pass.
- [ ] AC3: bounds tests pass; 310–317 verdicts equal at `68ce35fd` and head.
- [ ] AC4: the NFR3 test passes; NFR1 and NFR2 confirmed at review.
- [ ] AC5: the D9 docs checked against the code's discard paths and created files; FR14
  settled per item; the eleven entries retired under 318; `backlog-manager validate
  --all` clean; `prove -rQ -j16 t/` passes; `cwf-manage validate` OK.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every TC passed in g-.

## Lessons Learned
A cross-commit baseline must load each commit's own helpers.
