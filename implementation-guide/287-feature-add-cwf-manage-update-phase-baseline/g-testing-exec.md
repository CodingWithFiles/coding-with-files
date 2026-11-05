# Add cwf-manage update-phase-baseline - Testing Execution
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.2
- **Review Anchor**: 6d781d5fdf2a51a73b5053bb43bf9e76fec1ba96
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
Run against checkpoint 6d781d5f. `prove -r t/`: 141 files, 2846 tests, PASS. Step 0
was 137 files and 2821 tests: 4 new files, 25 new tests.

### Functional Tests
| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1 (AC1) | `t/cwf-manage-phase-baseline.t` TC-1, TC-2 | PASS | Both lines squelched; `3 warning(s) baselined`; `validate: OK`, exit 0 |
| TC-2 (AC2) | same | PASS | `--verbose` is byte-identical to a no-store run, apart from the listing line |
| TC-3 (AC3) | TC-3, TC-4, TC-5 | PASS | Violation blocks identical with and without a store; exit 1 |
| TC-4 (AC4) | same | PASS | Only `i-maintenance.md` is listed |
| TC-5 (AC5) | same | PASS | `1 task(s) … (no-templates): 3` |
| TC-6 (AC6) | `t/warning-baseline.t` | PARTIAL | A subtask task-path parses and covers. Its top-level `5-bugfix-r` sibling, which shares only the leading number, stays uncovered. **Not run**: two top-level tasks with the same number, one covered. That is the gap best-practice raised; see Test Failures |
| TC-7 (AC7) | e2e TC-7; `t/phase-baseline.t` | PASS | The `approved` kind is refused as `undeclared kind`; nothing is applied; the allowlist copy cannot be mutated |
| TC-8 (AC8) | e2e TC-8 | PASS | An uncommitted edit is flagged and not applied; a worktree-only store is flagged and not applied |
| TC-9 (AC9) | e2e; `t/phase-baseline.t` | PASS | A known task is named without its item; `2 … name no task (withheld)`; no store text in the output |
| TC-10 (AC10) | `t/phase-baseline.t` | PASS | A shallow clone, a chmod 000 directory, an unlisted tree and no history make nothing stale; `update` refuses shallow, undetermined and not-a-work-tree trees |
| TC-11 (AC11) | e2e TC-11; `t/phase-baseline.t` | PASS | No terminal gives exit 1; an argument gives exit 2; adds and drops are listed; the write is sorted; a second run prints `unchanged`; an unparseable store is refused |
| TC-12 (AC12) | e2e TC-12; `t/phase-baseline.t` | PASS | `report` dies and a failed `require` both print every line plus "not applied", with the exit unchanged; a die in the history lines gives exit 1; a failed write leaves the store byte-identical. Also covered: a dying `is_covered` prints every line |
| TC-13 (AC13) | `t/warning-baseline.t` | PASS | The `example-kind` cycle; the approvals tests pass unedited |
| TC-14 (AC14) | e2e TC-11, TC-14 | PASS | Help, glossary heading, and a remedy on each problem line |
| TC-15 | `t/committed-store.t` | PASS | All cases, including an `ls-tree` failure with commits, and an unborn HEAD |
| TC-16 | `t/warning-baseline.t` | PASS | 16 malformed inputs; each reason checked, none echoes input |
| TC-17 | `t/validate-workflow.t` | PASS | Both chmod cases ran (not skipped) |
| TC-18 | `t/common.t` | PASS | |
| TC-19 | this repository, no store | PASS | Plain and `--verbose` output byte-identical to Step 0 |

### Non-Functional Tests
- **Performance (AC15, NFR1)**: PASS. In a throwaway clone, the slowest of 3 runs was
  5.54 s without a store and 5.54 s with one (Δ 0.00 s ≤ 0.2 s). See f- Step 8.
- **Security (NFR4)**: TC-7, TC-9 and TC-11 pass. Mutation checks, each guard removed
  in place, the named test run, then the file restored with `git checkout` and its
  sha256 re-verified:

  | Guard removed | Test | Result |
  |---------------|------|--------|
  | undef-task guard (`apply`) | `t/warning-baseline.t` | RED (killed) |
  | kind allowlist in `parse` | `t/warning-baseline.t` | RED (killed) |
  | known-task naming rule (`_name`) | `t/phase-baseline.t` | RED (killed) |
- **Usability (NFR2)**: TC-14.
- **Reliability (NFR5)**: TC-10 and TC-12.

## Test Failures
No failing test. One case is incomplete: TC-6 has no fixture with two top-level tasks
sharing a number, one covered, run through `report` or `validate`.
- **Why it's low risk**: coverage keys on the full task-path, so it should pass.
- **Why it's still open**: it is unproven.
- **What's proposed**: add it with the f- review fixes (owner's decision). It is not
  closed here. Failures found and fixed during f- are recorded there: the `is_covered`
escape, the listing order, and the `preserve` call-site pin.

## Coverage Report
Every AC1–AC16 maps to a case above.
- AC1 and AC2 on this repository are the owner's, and are carried to h-rollout.
- AC16 passes: `prove -r t/` passes and `cwf-manage validate` is OK.
- The owner's deny rules (not an AC) are done, and are in 6d781d5f.
- No line-coverage tool (core-only Perl).

## Pass 2 Results
Run against f- Pass 2 (9b2e3834), after the owner-chosen fixes R1–R3, I1–I3 and TC-6.
The Pass 1 table above is left as recorded.

- `prove -r t/`: 141 files, 2847 tests, PASS.
- **TC-6**: PASS, where Pass 1 was PARTIAL. `t/phase-baseline.t` now has two
  top-level `30-bugfix-*` tasks sharing a number, with only one covered.
  - The covered one is covered.
  - Its twin is not.
  - Nothing is stale.
- **TC-12 (AC12)**: PASS, with two added faults: `is_covered` dies, and rendering the
  baseline lines dies. Each gives:
  - the not-applied line;
  - the detail on stderr;
  - no count line;
  - every other line byte-identical to a no-store run;
  - an unchanged exit.

  The earlier faults (`report` dies, `require` fails, `_phase_set_lines` dies) still
  pass.
- **TC-15**: PASS, with added cases: `rev-parse` failing with 128, 127 or -1 reads
  `unreadable`, never an unborn HEAD. The real unborn HEAD still reads `none`.
- **TC-11**: PASS, with one addition: `_update_phase_baseline` reports a refusal on one
  line, with the command named.
- **TC-19**: PASS. With no store, the plain and `--verbose` output is byte-identical to
  Step 0.
- **Mutation checks**: re-run against the Pass 2 code, and all three are still killed.
  The tree was clean after the restore.
- **Every other case**: unchanged from Pass 1, and passing in the full suite.
- **AC15**: re-timed on the Pass 2 code after best-practice asked for a measurement over
  an argument. Same throwaway-clone method as Pass 1, then deleted:
  - with no store: 5.44 s, 5.49 s and 5.43 s;
  - with a committed store: 5.53 s, 5.61 s and 5.52 s;
  - the slowest run is 5.49 s vs 5.61 s, Δ 0.12 s ≤ 0.2 s. PASS.
- **Test weakened in Pass 2** (best-practice, this round): in `t/phase-baseline.t`, the
  failed-write case now asserts `like($err, qr/\S/)`, which always holds once `$x == 1`.
  - **What it no longer proves**: that the refusal came from the *write*. An earlier
    refusal would also pass, and the byte-identical check passes either way.
  - **Status**: surfaced for the owner. It is not fixed here, because changing the test
    is f- work.
  - **Proposed fix**: assert on the write-failure text. Also read `$@` before `close` in
    `upd()` (a nit from the same report).

The Pass 1 review round of this phase is run `6d781d5fdf2a-1790465321`:
- security: no findings;
- best-practice: findings, which was TC-6 and is now resolved.

## Pass 3 Results
The owner chose to fix T1 and N1–N4 in this re-run of testing-exec, to record N7 as a
Low backlog item, and to keep I4 and I5 deferred. N5 and N6 stay advisory.

Changes:
- **T1**: the failed-write case in `t/phase-baseline.t` now asserts that the change
  was listed, that no "Written to" line printed, and that the error is the temporary
  file the write needs. That proves the refusal is the write. `upd()` now reads `$@`
  before `close`.
- **N1**: `update` names each task directory it could not check (clamped); an
  unprintable one is counted as withheld. Two new assertions cover both.
- **N2**: `cmd_validate` builds its coverage set from `covered_list`. The row walk,
  the `is_covered` closure in `report()`, the `//= sub { 0 }` default and the stale
  comment above `_phase_set_lines` are gone. The TC-12 fault cases now inject a bad
  covered record and a bad stale list.
- **N3**: `CommittedStore::load` replaces any parser reason not matching
  `/\A[a-z][a-z ]{0,39}\z/a` with `does not parse`. Four new assertions.
- **N4**: the `rename` and `unlink` calls in `t/cwf-manage-phase-baseline.t` and
  `t/committed-store.t` die on failure.
- **N7**: added to BACKLOG.md, Low: "Consolidate the duplicated task-tree test
  fixture builders".
- Hashes refreshed: `cwf-manage`, `CWF::PhaseBaseline`, `CWF::CommittedStore`.

Results:
- `prove -r t/`: 141 files, 2847 tests, PASS.
- All 19 cases PASS. TC-10, TC-11, TC-12 and TC-15 carry the new assertions.
- **TC-19**: PASS. With no store, the plain and `--verbose` output is byte-identical
  to Step 0; `validate` is OK.
- **Mutation checks**: all three still killed. The script now restores each file from
  its in-memory copy, not `git checkout`, because the tree held uncommitted work.
- **AC15**: re-timed, same throwaway-clone method, then deleted. Without a store:
  5.43 s, 5.50 s, 5.55 s. With one: 5.44 s, 5.50 s, 5.38 s. The slowest run is
  5.55 s vs 5.50 s, Δ −0.05 s ≤ 0.2 s. PASS.

The Pass 2 review round of this phase is run `6d781d5fdf2a-1790506681`:
- security: no findings;
- best-practice: findings (T1), now fixed.

The Pass 3 review round of this phase is run `6d781d5fdf2a-1790510120`:
- security: findings (the `$WHY` guard limits characters, not vocabulary), surfaced;
- best-practice: findings (no 40-character acceptance case, shared test names,
  `do $cm` read failure), surfaced.

The review sections below hold Pass 4.

## Pass 4 Results
AC1 and AC2 on this repository. Passes 1–3 left them to "the owner, after the merge"
(e- Test Strategy said h-rollout), and the task was squashed with them open. That was
wrong: an agent may not write this repository's store, so the owner runs the command
**inside** the task, and the result is recorded here. The squash was undone by moving
the task branch back to the unsquashed history.

Owner actions, from a terminal (the TTY guard refused a `!`-prefixed run from the
session, as designed):
- `update-phase-baseline` listed 12 `adding:` lines (5 no-templates, 7 off-set) and
  wrote the store;
- committed as `4ef119c2` "Task 287: phase baseline".

Results (agent-run, against HEAD `4ef119c2`):
- **AC1**: PASS. A plain `validate` prints three lines and exits 0: the Task 260
  approval line, `12 warning(s) baselined (reported, not a violation); --verbose lists
  them`, and `validate: OK`. Against the Pass 3 no-store output, exactly the five
  off-set lines and the `no-templates` line are gone, and the count line is added.
- **AC2**: PASS. `validate --verbose` exits 0 and prints every Pass 3 no-store line
  unchanged, plus one line naming all 12 baselined entries from `phase-baseline.json`.
- The a- Milestone 4 wording ("quiet apart from `validate: OK`") is looser than b- AC1,
  which requires the count line. The Task 260 approval line is on the never-baseline
  list by design. AC1 as written in b- is met.

The Pass 4 review round of this phase is run `6d781d5fdf2a-1790512401`:
- security: findings (the dropped undefined-task guard; the `$WHY` comment);
- best-practice: findings (`do` read failure, `$WHY` test gaps, prefix stripping,
  bare `die`).

## Pass 5 Results
The owner chose to fix every Pass 4 finding in this re-run.

Changes:
- **Undefined-task guard (security 1)**: `$is_covered` in `cwf-manage` refuses an
  undefined task itself (`defined $_[1] && ...`). New TC-12 case: a stubbed decision
  with an empty task and a history row with no task; the row's line still prints.
- **`$WHY` comment (security 2)**: it now says the guard limits shape (at most 40
  lowercase letters and spaces), not wording, and that a parser must still return only
  fixed phrases.
- **`$WHY` test (bp 2)**: each replaced case has its own name, and there is a new
  leading-space case. New accepted cases: 1 character, 40 characters, and a
  40-character lowercase phrase, which states the limit honestly.
- **Prefix stripping (bp 3)**: see round 2 below. The round-1 fix was wrong and has
  been reverted.
- **`do` failure (bp 1)**: `t/cwf-manage-phase-baseline.t` and
  `t/cwf-manage-phase-set-history.t` die when `do` returns undef, with `$@` or `$!`.
- **Bare `die` (bp 4)**: the in-memory handle opens in both files now name the failure.
- Hashes refreshed: `cwf-manage` (mode 0700 kept), `CWF::CommittedStore`,
  `CWF::PhaseSetHistory`.

Results:
- `prove -r t/`: 141 files, 2847 tests, PASS.
- **Mutation checks**: four, all killed. The new one removes the lookup's guard and
  turns `t/cwf-manage-phase-baseline.t` red.
- **AC1/AC2**: plain and `--verbose` `validate` output is byte-identical to Pass 4.
- **AC15**: not re-timed. The change adds one `defined` test per lookup.

Round 1 review, run `6d781d5fdf2a-1790513426`:
- security: no findings. Its (e) note, that dies not from `load_worktree` would no
  longer be stripped, was checked and is a **real regression**: `CWF::ArtefactHelpers`
  (`atomic_write_json`) dies with `[CWF] ERROR:`, so a failed baseline write printed
  the prefix twice. The round-1 bp3 fix, which removed the prefix from
  `load_worktree` and dropped the strips, caused it.
- best-practice: findings, all fixed in round 2.

Round 2 changes:
- **bp3, redone**: library dies keep the prefix, as `CWF::ArtefactHelpers`' do.
  `load_worktree`, its tests, `CWF::PhaseSetHistory` and `t/phase-set-history.t` are
  back as they were. The two duplicated strips become one named `_error_reason`, which
  removes the prefix if present, so the command adds it exactly once. New assertions
  cover a prefixed die (not doubled) and an unprefixed one (unchanged).
- **Positional `@_` (bp round 1)**: `_cov_key` and `$is_covered` unpack named
  `($kind, $task, $item)`.
- **STDERR swap**: the in-process call runs inside `eval`; STDERR is restored and the
  dup closed before any rethrow. The unchecked `remove_tree` in `t/phase-baseline.t`
  now collects errors and dies on any.
- **Accepted `$WHY` cases**: named `one letter`, `40 letters` and `a 40-character
  phrase with spaces`.
- Hashes: `cwf-manage` and `CWF::CommittedStore` refreshed; `CWF::PhaseSetHistory`
  is back to its recorded value.

Round 2 results:
- `prove -r t/`: 141 files, 2847 tests, PASS.
- **Mutation checks**: five, all killed. The new one removes the prefix strip from
  `_error_reason`.
- **AC1/AC2**: `validate` output is byte-identical to Pass 4.

Round 2 review, run `6d781d5fdf2a-1790513896`:
- security: no findings. It noted that the Pass 4 split was wrong (the store holds 5
  no-templates and 7 off-set entries); corrected above.
- best-practice: two advisory findings, both fixed in round 3.

Round 3 changes:
- `_error_reason` unpacks `my ($err) = @_;` rather than reading `$_[0]`, which aliases
  `$@`.
- The two TC-12 fault cases each pin the die they are meant to cause ("as a HASH ref"
  and "as an ARRAY ref"), so a stub that failed earlier cannot pass.
- `cwf-manage` hash refreshed; mode 0700.

Round 3 results:
- `prove -r t/`: 141 files, 2847 tests, PASS.
- Mutation checks: five, all killed.
- AC1/AC2: `validate` output is byte-identical to Pass 4.

Round 3 review, run `6d781d5fdf2a-1790514347`: both lenses returned no findings, so
there are no reports to preserve. Earlier rounds' reports are under
`changeset-reviews/testing-exec/`.

## Review: testing-exec

### Security Review

**State**: no findings

Pass 5 round 3: no findings. It confirms that the undefined-task guard is back at the
lookup, that `_error_reason` no longer doubles the prefix, and that hashes and modes
match.

### Best-Practice Review

**State**: no findings

Pass 5 round 3: no findings. It re-checked `_error_reason`'s prefix match and judged
it proportionate at this size. It also noted that h-, i-, j- and the CHANGELOG still
say AC1/AC2 run after the merge; the retrospective re-run corrects that text.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- **Pass 1**: 18 of the 19 cases passed and TC-6 was PARTIAL; AC15 Δ 0.00 s.
- **Pass 2**: all 19 cases PASS; AC15 Δ 0.12 s; one weakened assertion (T1).
- **Pass 3**:
  - T1 and N1–N4 fixed, N7 in the backlog;
  - all 19 cases PASS;
  - the three mutation checks are all killed;
  - AC15: Δ −0.05 s;
  - the full suite (141 files, 2847 tests) passes, and `validate` is OK.
- **Pass 4**: AC1 and AC2 PASS on this repository against the owner's baseline commit
  `4ef119c2`. Every acceptance criterion is now met inside the task.
- **Pass 5 (current)**:
  - every Pass 4 finding is fixed;
  - a double-prefix regression introduced in round 1 was caught and fixed in round 2;
  - the round 2 advisories were fixed in round 3;
  - 2847 tests pass, the five mutation checks are killed, and AC1/AC2 output is
    unchanged;
  - both reviewers returned no findings in the final round.

## Lessons Learned
- A mutation harness must restore from its own copy, not from git, when the tree holds uncommitted work.
- An acceptance step only the owner may perform is still part of the task. Ask for it here, on the task branch, and never defer it to after the merge.
- A fix to how errors are reported must be checked against every source of the errors, not only the one the reviewer named (Pass 5 round 1).
