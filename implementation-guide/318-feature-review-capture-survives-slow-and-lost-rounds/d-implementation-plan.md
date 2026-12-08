# review capture survives slow and lost rounds - Implementation Plan
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: e38e82e3cd3f346201762361ff889fc0a23bb0d5
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Implement c-'s design (D1–D10) so that a real reviewer's verdict is neither lost nor
credited to the wrong round, however long the reviewer runs, and retire the eleven folded
backlog entries.

## Trade-offs
- **Spends / buys**: spends Simple (three membership answers, a per-run directory, two
  locks, a refresh route) and some Efficient (a 72-hour retention, a 256 KiB record bound).
  Buys Correct: no verdict lost to marker age, none credited to another round, and every
  loss named. Useful: no re-review round after a slow reviewer.
- **Expected size**: 1100
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**One review window.** This project's cap is 2000 production edit-lines
(`implementation-guide/cwf-project.json` `security.review.max-lines`), with `t/**` and
`implementation-guide/**` excluded from the count. The expected ~1100 lines fit, so f- runs
Step 8 once, after Step 11 (improvements, round 1). If the producer measures over the cap,
f- stops for the owner's route as the skill says. Because the whole change lands before
this task's own exec review round, the hooks that capture that round already have the
notice and the refresh (robustness, round 1).

**Every step's commit refreshes the `script-hashes.json` entries of the hash-tracked files
it touches** (`hash-updates.md`), so `cwf-manage validate` stays green at every commit
(robustness, round 1).

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/IO.pm`:
  - `with_flock(path, mode, bound, code)`, the one lock primitive (D5):
    - mode `sh`|`ex`; `bound` in seconds, or `undef` to block without limit;
    - the flags `O_RDWR|O_CREAT|O_NOFOLLOW|O_NONBLOCK`, 0600, regular-file check;
    - results `locked` | `timeout` | `unlockable`, the last with a reason: `symlink`,
      `not-regular` or `open-failed: <errno>`;
    - **not re-entrant**: a nested call on a path this process already holds dies as a
      programming error, whatever the mode, so an `ex` request never runs under a `sh`
      hold. The held-path entry is cleared on every exit, `$code` dying included. No new
      caller nests; TaskStack keeps its own re-entrancy (improvements, best-practice,
      robustness, round 2);
    - the poll interval and every caller's bound are package variables a test can set
      to sub-second values.
  - No new removal helper. A planted lock file (symlink, FIFO) is replaced with
    `write_bytes($lock, '', mode => 0600)`: its temp-file-and-rename replaces any
    non-directory entry atomically, the idiom the marker path already uses. A run-folder
    entry is removed with a bare `unlink`, which never follows a link.
    `_unlink_guarded` stays as it is (misalignment round 2, improvements round 3).
  - **Lock file unusable after the one retry** (a directory at the path, or a failed
    replacement): callers refuse with `capture-lock-unusable`, naming the lock path, the
    `unlockable` reason and its manual removal. The boundary logs the same line
    (robustness, round 3).
  - `append_text`: interior CR/LF in a diagnostic line becomes a literal `\n` (FR14
    item 5).
  - `write_bytes`: missing directories are made with mode 0700, and a comment states that
    the caller must have guarded the parent (FR14 item 6).
- `.cwf/lib/CWF/TaskStack.pm`: `with_lock` wraps `with_flock`, keeping its contract
  exactly:
  - blocking without limit by default (`bound => undef`);
  - `nonblocking => 1` polls `HOOK_LOCK_TRIES` × `HOOK_LOCK_WAIT`, then dies with today's
    message;
  - `$HELD` re-entrancy, checked before `with_flock` is called;
  - today's messages, mapped from `unlockable`'s reason (symlink, not-regular).
- `.cwf/scripts/cwf-manage`: the cutover OFF note covers both cutover keys.
  `acquire_update_lock` is left alone, as c- D5 decided: it returns a handle held for
  the rest of `cmd_update`, and reshaping the updater's install path is outside this
  task (improvements, round 2).
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: TaskStack's lock-sysopen exemption is
  removed. cwf-manage's stays, with its own reason (a handle-scoped update lock), since
  the shared comment that CWF::IO holds no locks becomes untrue.
- `.cwf/lib/CWF/Common.pm`:
  - `read_run_marker` gains `path =>`; `REVIEW_RETENTION` (259200);
  - `$RECORD_MAX_BYTES` goes from 65536 to 262144, and its rationale comment is rewritten
    for retention-based compaction;
  - lock paths follow the section's derivation: a `lock` key in `%RUN_MARKER` read
    through `_family_file` (`review-capture-<family>.lock`), and `run_ledger_lock_path`
    beside `run_ledger_path`;
  - `RUN_MARKER_TTL`'s comment is rewritten: it is the join limit, not a capture lifetime.
- `.cwf/lib/CWF/ArtefactHelpers.pm` (`begin_review_run`, `_compact_ledger`):
  - retention-based compaction of the ledger and the capture record under
    `with_flock(..., ex)`, never dropping a line younger than retention;
  - skip and log on a timeout. On `unlockable`: replace the lock file (`write_bytes`),
    log it and retry once, the same rule as the record step and the refresh; if the
    retry fails, log `capture-lock-unusable` and skip until the next boundary;
  - when compaction cannot bring the record or the ledger under `$RECORD_MAX_BYTES`
    without dropping a young line, log the size instead, as c- says (robustness, round 3);
  - archive the marker (`ReportPreserve::archive_marker`) before writing it, and fail on
    a failed archive;
  - run-directory retention and repair are done by calling `ReportPreserve::sweep_runs`
    (best-practice, round 1);
  - no capture-record reset, and no unlink of the record on a failed marker write;
  - log when a symlink at the marker path is replaced (FR14 item 3);
  - a log line when an unreadable ledger is deleted;
  - the Task 277 header comment updated.
- `.cwf/lib/CWF/ReportPreserve.pm`, the run-directory owner (D2, D6):
  - **Walk and write**: a held run is a `$run` hash (root = scratch parent, `run_rel` =
    `review-runs/<run-id>`, `create`). The existing `_in_run_dir` and `_write_in_run`
    (write-once: identical, `destination-exists`, untrusted) serve the archive; there is no
    second walk wrapper (misalignment, round 1).
  - **Archive**: `archive_marker`, and `read_archived_marker` (`read_run_marker(path =>,
    ttl => 'exempt')` plus the run-id-equals-name check).
  - **Held-file primitives only**, each inside the walk: `held_read($run_id, $lens,
    $phase)` returns read_existing's three-way answer with the fstat mtime;
    `held_move_aside(...)` renames a planted held file by name to `_move_aside`'s
    `<name>.untrusted-<epoch>-<pid>`, with the tamper log line left in `capture_report`;
    `held_write(...)` writes by name. They take no monotonic decision. `held_reports`
    lists held files through an anchored name pattern that rejects an aside name
    (misalignment, round 3).
  - **Classifier and notice**: `held_reports($task, phase =>)` returning `cause`, and
    `held_line($report)`. The interrupted-refresh case is the classifier's own takeable
    cause, `refresh-incomplete` (`refreshed:` names the lens and the preserved report
    equals the held bytes), so the notice and `--refresh` agree (robustness, round 3).
  - **Removal and retention**: `remove_held`; `sweep_runs($now)` ages by run-id epoch and
    removes a non-directory at `review-runs/` or `<run-id>/` with `unlink`, logged.
  - **Refresh support**: `preserve_round` gains `replace_from => $octets`. The replacement
    runs inside `_in_run_dir`, and overwrites the occupant by name only when its bytes
    equal `$octets`. Any other occupant stays `round-diverged` or `round-untrusted`. The
    `preserve_round` and `_write_in_run` header comments are rewritten to name this one
    licensed overwrite (misalignment, round 2).
- `.cwf/lib/CWF/ReviewCapture.pm`:
  - `belongs_to_run` returns `('current'|'late'|'unledgered', \%marker)` or `(undef,
    $token)`, applying the round-file test to `current` and `unledgered`.
  - **The monotonic gate stays here, once.** `capture_report` gains a target abstraction:
    three callbacks (read, move-aside, write), scratch slot or held file, so a held file
    is never reached by an unchecked path. The stale check
    (`overwrite_licensed` against the target run's epoch), the provenance move-aside, the
    upgrade-only rule and record-then-write run unchanged against either target.
    `_preserve_at_capture` is skipped for a held target (improvements, misalignment, round
    1).
  - It reads the marker TTL-exempt and takes the exclusive capture lock around the decision
    and the write. On a lock failure it decides membership unlocked and holds any
    non-refusal.
- `.cwf/lib/CWF/SecurityReview.pm`:
  - `run_attribution` reads TTL-exempt;
  - `classify_dir` fills `copy` for scratch-sourced lenses (`[path, octets]`).
- `.cwf/lib/CWF/TaskState.pm`:
  - the cutover helpers take a key, and a `round-binding-cutover-task` default of 318;
  - `_collect_review_states` returns the record's `Run key:` and its rejected State lines
    (`[line, class]`);
  - `_lens_corroborated` binds the pointer key, post-cutover;
  - the round grammar gains `refreshed:` (`compose_round`, `round_record_read`), and
    `round_refresh_ok($old, $new)` allows only capture-absent → verdict plus the field.
- `.cwf/scripts/command-helpers/review-report-preserve`:
  - the shared capture lock held from classify to the round-file write, with
    `capture-busy` on timeout. On `unlockable`, the record step and `--refresh` replace
    the lock file (`write_bytes`), log it and retry once; a failed retry refuses
    `capture-lock-unusable` (robustness, rounds 2 and 3);
  - summaries from `copy` octets, none for capture-absent (FR6);
  - the `held:` notice;
  - `--refresh` (D4), with causes `refresh-superseded`, `refresh-not-recorded`,
    `refresh-finished` and `refresh-has-verdict`, all read from `held_reports`. It is
    re-runnable: on the classifier's `refresh-incomplete` cause it finishes the block
    update and the held-file removal (robustness, rounds 2 and 3);
  - the POD updated.
- `.cwf/scripts/command-helpers/security-review-classify`: every line through
  `print_bytes`, a checked close, exit 3 `output-incomplete` (FR10).
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: before the closure check, it prints
  the FR11 `state line not read:` warnings and the `held:` lines.
- `.cwf/scripts/hooks/subagentstart-changeset-review-ledger`: the append under the shared
  ledger lock (2 s), unlocked plus a log line on failure.

### Supporting Changes
- `.cwf/docs/skills/security-review.md`:
  - "When a reviewer's report is discarded" (D9's list);
  - the refresh route;
  - classify exit 3;
  - the `round-binding-cutover-task` key beside `preserve-cutover-task`;
  - no verdict-losing path called "fail-open".
- `.cwf/docs/skills/plan-review.md`: classify exit 3 and the `held:` notice in the v2.2
  steps.
- **Skill files** (single source of truth: `.claude/skills/<name>/SKILL.md`, per
  `docs/conventions/design-alignment.md`): only `cwf-implementation-exec` and
  `cwf-testing-exec` call classify inline, so only they gain classify exit 3 in Step 8b
  and the `held:` notice. The plan skills get it through `plan-review.md` (improvements,
  round 2).
  - The edits are made with the Edit tool, each one a diff the owner approves, as Task 306
    did. There is no script (security, round 2).
  - The edited files, and their hash entries if tracked, are committed in f-.
- `.cwf/docs/conventions/tmp-paths.md`: the exception list (D9).
- `.cwf/docs/glossary.md`:
  - run marker, launch ledger and capture record amended;
  - join limit, late report, held report and refresh added.
- Tests (below).

## Implementation Steps
Each step: write the failing test first (AC1: it fails on the baseline), make it pass, run
the step's suites, refresh the touched files' hashes, then commit. Lock-bound tests set the
bounds and poll interval to sub-second values, and assert on results rather than on tight
wall-clock timing (robustness, round 1).

**Step 1: Lock primitive (D5).**
- [ ] Test `t/io-flock.t`:
  - shared/shared coexist; shared/exclusive returns `timeout`;
  - `bound => undef` blocks until the holder releases;
  - a symlink, a FIFO and a directory at the path each return `unlockable` with their
    reason, without hanging;
  - a nested call on a held path dies, in both `sh`→`ex` and same-mode cases;
  - after `$code` dies, the lock and the held entry are both released: a second process
    then sees contention on a fresh hold.
- [ ] `CWF::IO::with_flock`, and `TaskStack::with_lock` wraps it. `t/taskstack*.t` stays
  green, with an added test that a blocking `with_lock` waits and a nested one runs.
- [ ] TaskStack's `PerlConventions` exemption removed, cwf-manage's reason rewritten; the
  conventions test stays green.

**Step 2: Marker reader, retention, record bound, lock paths.**
- [ ] `t/run-marker-contract.t`:
  - `read_run_marker(path =>)` keeps every refusal (symlink, FIFO, oversize, malformed,
    future-dated);
  - the run-id-equals-name check;
  - `REVIEW_RETENTION` and the lock-path helpers in both scalar and list context, as the
    section's contract test does.
- [ ] Implement it, with both comment rewrites.

**Step 3: Run directory (D2) in ReportPreserve.**
- [ ] `t/report-preserve.t`:
  - archive and read back, write-once;
  - a planted symlink or file at `review-runs/` or `<run-id>/` is refused by the walk and
    replaced by `sweep_runs`, logged;
  - a run-id mismatch is refused;
  - `held_read`/`held_write` round trip;
  - `held_reports` causes: takeable, refresh-incomplete, superseded, not-recorded,
    finished, has-verdict;
  - an aside file (`.untrusted-<epoch>-<pid>`) in a run folder is not listed;
  - `held_line` prints only grammar-checked fields;
  - the sweep ages by run-id epoch: a report held late in its run, then the retention edge.
- [ ] Implement it.

**Step 4: Run boundary (D3, D5, FR14 item 3).**
- [ ] `t/artefacthelpers.t`:
  - the capture record is not reset, and a held report's line survives two boundaries;
  - no line younger than retention is dropped;
  - a ledger line of the other family's open round survives;
  - a compaction lock timeout skips and logs;
  - for each of the two lock files, a planted FIFO or symlink is replaced, logged and
    compacted after the retry; a directory there logs `capture-lock-unusable` and skips;
  - young lines seeded past `$RECORD_MAX_BYTES`: none is dropped, and the size is logged;
  - a failed marker write keeps the record;
  - a failed archive fails the boundary;
  - a symlink at the marker path is replaced and logged;
  - an unreadable ledger is deleted with a log line;
  - FR5: a concurrent append during compaction is kept, or the loss is logged.
- [ ] Implement it.

**Step 5: Membership and capture (D1, D5).**
- [ ] `t/subagentstop-changeset-review-capture.t` and
  `t/pretooluse-changeset-review-capture.t`:
  - FR1: a ledgered reviewer 3 h after its run opened is captured;
  - FR2 (a), (b), (c): a late report is held, and the later round's record and capture are
    untouched;
  - an unledgered report after the record is held against the current run;
  - the monotonic rules on a held target: an upgrade only, a planted held file moved aside
    through the walk, record-then-write;
  - NFR4: unledgered past the join limit is refused and logged (Task 273), and a forged or a
    future-dated ledger entry attributes nothing;
  - a lock timeout with a foreign or expired reviewer is refused, not held;
  - an interleaved capture and record step: the report is classified or held, never lost;
  - TC-5: the write-failure branch exits 0 with empty stdout, one diagnostic line and no
    report.
- [ ] Implement it.
- [ ] `t/subagentstart-changeset-review-ledger.t`: the append under the lock; an unlocked
  fallback is logged.

**Step 6: Record step (FR6, FR9, FR4 notice).**
- [ ] `t/review-report-preserve.t`:
  - FR6: round 2 with security capture-absent after a round-1 summary shows no round-1
    text;
  - FR9: a capture holding the lock makes the record step return `capture-busy` within its
    bound, and the lens never counts as reviewed;
  - a FIFO at the capture lock path: the record step replaces it, logs it and records;
    a directory there refuses `capture-lock-unusable`, naming the path;
  - the `held:` lines, both classes.
- [ ] `t/upstream-classify.t`: `copy` is filled for scratch lenses.
- [ ] Implement it.

**Step 7: Refresh (FR3).**
- [ ] `t/review-report-preserve.t`:
  - after (c), a refresh puts the verdict in R's record, with the round file's `refreshed:`
    field and the block updated;
  - FR2 (d): two later boundaries, and the refresh still admits it;
  - a planted held report and an altered one are refused `source-untrusted`;
  - a superseded round, a Finished phase, a lens with a verdict and a not-yet-recorded run
    each refuse by name, and the report stays held;
  - two concurrent refreshes give one outcome and one `capture-busy`;
  - a failure injected after the round-file rewrite: the `held:` line between the runs
    reads `refresh-incomplete`, and a second run completes the block update and the
    removal;
  - `replace_from` overwrites only an occupant equal to `$octets`.
- [ ] `t/v22-rounds.t`: `round_refresh_ok` refuses any other change; the closure gate
  accepts a refreshed round.
- [ ] Implement it.

**Step 8: Closure gate (FR7, FR11).**
- [ ] `t/closure-gate.t`:
  - FR7: a pointer to another round's report leaves the lens uncorroborated, post-cutover,
    and is unchanged pre-cutover;
  - FR11: a malformed and an unknown-token State line are each returned with the line and
    class;
  - a `cwf-checkpoint-commit` test: the warning names the file and line and never echoes
    the text.
- [ ] Config key tests beside the preserve cutover's, and the validate note for both keys.
- [ ] Implement it.

**Step 9: Classify output (FR10) and FR8.**
- [ ] `t/security-review-classify.t`: stdout to `/dev/full` exits 3 with one stderr line.
- [ ] Implement it.
- [ ] FR8 end to end: an exec phase with findings, then the next phase's changeset context.
  A clean summary arrives; one failing `record_free_text_ok` arrives as a path only. If it
  fails on the baseline, fix the carrier (`context_records_of`) with the free-text rule
  unchanged.

**Step 10: Hardening items, NFR3, NFR5 bounds.**
- [ ] FR14:
  - items 1 and 2 are already pinned by `t/common.t` (the FIFO at the marker path) and
    `t/run-marker-contract.t` TC-34 (a symlinked scratch level on the read path). Write no
    new tests; the retirement note cites them (improvements, round 1).
  - items 5 and 6: tests in `t/io.t`.
- [ ] AC4 (NFR3): one test driving the capture hook, the ledger hook, classify, preserve
  and compaction with one marker, ledger and clock, asserting one membership answer.
- [ ] AC3 (NFR5 bounds): a seeded-many-rounds test that the ledger, capture record and run
  directories stay under their bounds and capture still works.

**Step 11: Docs, skills, full suite, review.**
- [ ] The D9 docs. The FR13 list is checked against every non-write path in
  `ReviewCapture`, `ReportPreserve` and the hooks, and the FR12 tmp-paths list against the
  files the code creates.
- [ ] The two exec skills edited with the Edit tool (owner-approved diffs) and committed.
- [ ] `cwf-manage validate` OK; `prove -rQ -j16 t/` in the background; then f-'s Step 8
  (one round), and fix rounds as the skill says.

**At g-, not in `t/`: AC3's closure verdicts (NFR5).**
- Compute the closure verdict of every committed phase of Tasks 310–317 twice: at the
  pre-task commit (68ce35fd), and at the head. Record both in g-; they must be equal.
- This is a measurement for this task, not a shipped test: it reads this repository's own
  history. It also gives the fixed baseline the robustness review asked for (improvements,
  robustness, round 1).

**Retirement (FR15), at g- or rollout.** `backlog-manager retire --task=318` for each of
the eleven entries, its note naming the test or the earlier fix; the CHANGELOG through
`backlog-manager changelog`.

## Code Changes
No sketch: c- fixes the interfaces (Interface Design). The two places where order is the
point:
- **`capture_report`**:
  1. `read_run_marker(ttl=>'exempt')`.
  2. Under `with_flock(capture, ex, 2s)`: `belongs_to_run` (round-file test inside) picks
     the target (slot or held), then the one monotonic gate runs against it.
  3. On `timeout` or `unlockable`: `belongs_to_run` runs unlocked. Refusals are logged; any
     other answer goes through the gate against the held target.
- **`begin_review_run`**:
  1. Compact the ledger under `with_flock(ledger, ex)`, skipping on timeout and replacing
     an `unlockable` file.
  2. Under `with_flock(capture, ex)`: compact the record and run `sweep_runs`.
  3. Archive the marker (fail on error).
  4. Write the marker.

## Test Coverage
**See e-testing-plan.md for complete test plan.** The tests named in each step are the
minimum; e- maps every AC to a test.

## Validation Criteria
- Every step's tests fail on the baseline commit (AC1) and pass after.
- `prove -rQ -j16 t/` passes.
- `cwf-manage validate` is OK at every step commit.
- `backlog-manager validate --all` is clean.
- The f- review round closes under the round limit.
- AC3's closure verdicts are equal at 68ce35fd and at the head (recorded in g-).

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `1d9e4fd8f4d0-1796640647`

### Improvements Review

**State**: findings

Summary: a new public remove-entry helper is added to replace planted lock files and run-folder entries, though the existing temp-file-plus-rename write already replaces a planted symlink or FIFO atomically and the unlink builtin never follows a link

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/implementation/1d9e4fd8f4d0-1796640647/improvements.md`

### Misalignment Review

**State**: findings

Summary: the held-report move-aside does not reuse the capture module's untrusted-suffix naming, and the held-report listing is not required to reject that name, so a moved-aside planted file could be listed as a held report

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/implementation/1d9e4fd8f4d0-1796640647/misalignment.md`

### Robustness Review

**State**: findings

Summary: an interrupted refresh is reported as not takeable by the shared held-report classifier, so the notice steers the operator away from the re-run that repairs it; an unremovable lock file (e.g. a directory) leaves capture, record and refresh failing with no terminal cause naming the path; the designed size log for an over-bound record or ledger is missing, so its fail-open state goes unsignalled

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/implementation/1d9e4fd8f4d0-1796640647/robustness.md`

### Security Review

**State**: no findings

Summary: the skill-file edits now go through owner-approved Edit-tool diffs with no script; locks refuse symlinks and non-regular files, planted entries are unlinked without being followed and logged, and held reports are reached only through the guarded walk and the single upgrade-only gate

### Privacy Review

**State**: no findings

Summary: the implementation plan and its changeset name no people, hosts, accounts, private services or internal URLs, and hold no output copied from a local tool

### Best-Practice Review

**State**: no findings

Summary: the shared lock routine now refuses any nested call on a lock the process already holds, so an exclusive request can no longer run quietly under a shared hold; the other round-3 changes match the cited Perl practice and the design's choice of one module owning the run folders

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Eleven steps done; 2180 production edit-lines against 1100 planned (four review rounds).

## Lessons Learned
Weigh severity against fix cost before applying minor findings.
