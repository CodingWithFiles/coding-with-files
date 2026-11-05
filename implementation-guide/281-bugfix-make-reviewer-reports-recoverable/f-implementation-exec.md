# Make reviewer reports recoverable - Implementation Execution
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.2
- **Review Anchor**: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (baseline `prove -r t/`: 117 files, 2436 tests, PASS)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–8 of `d-implementation-plan.md`, in order. Tests were written first for each step
and run against the pre-step code; the per-case fail-first record is for `g-testing-exec.md`.

## Step Results

### Step 1: FR1 — plan-family hand-back proof
- **Actual**: TC-1 added to `t/pretooluse-changeset-review-capture.t` (plan marker,
  `cwf-plan-reviewer-robustness` hand-back, then a stop-hook acknowledgement). Passed on its
  first run, as the exemption expects.
- **Deviations**: none.

### Step 2: Extract `CWF::ReportPreserve`
- **Actual**: new `.cwf/lib/CWF/ReportPreserve.pm` holds `preserved_run_dir`, `preserve_lens`,
  `compose_header`, `read_octets` (the one O_NOFOLLOW|O_NONBLOCK regular-file reader, with the
  fstat length check), `_task_tree_name`, `_over_cap_of`. All parameterised; the module never
  prints, exits or dies. The helper is now args → `preserved_run_dir` → `classify_dir` → loop →
  stage/verify. `t/review-report-preserve.t` passed unmodified (TC-2). New `t/report-preserve.t`
  covers TC-3, TC-4 (five concurrent preserves) and the in-process half of TC-5.
- **Deviations**:
  - **Containment strengthened beyond the plan.** Checking the task tree against the git root
    and the task dir against the task tree still let `make_path` create the key directory
    *outside the repo* when `<family>-reviews/<phase>` was a planted symlink: the post-mkdir
    check refused the write, but only after the directory existed. TC-5 caught it. The module
    now also checks the deepest existing ancestor of the run dir before the mkdir.
  - `make_path` now takes `error =>`: without it, File::Path *warns* on failure rather than
    dying, and the failure only surfaced at the containment check. Same cause
    (`allocation-failed`), with the real errno.
  - `_over_cap_of` also gained O_NONBLOCK and a regular-file test, since it now runs in the hook.

### Step 3: `State:` header line
- **Actual**: `compose_header($run, $lens, $state)` writes `State: findings` or
  `State: error — this capture holds no verdict; it is NOT the reviewer's report`.
  `preserved_state()` beside it is the single reader, and it searches only the header comment.
  Existing header assertions were regexes, so none needed updating.
- **Deviations**: none.

### Step 4: Capture record
- **Actual**: `CWF::Common` gains a `record` basename per family in `%RUN_MARKER`,
  `capture_record_path`, `capture_record_line` (refuses a character string, so the digest is
  always over octets) and `capture_record_digests` (a malformed line is ignored). The bounded
  read is lifted out of `read_ledger` into `_read_bounded_text`, and both callers use it.
  `begin_review_run` resets the family's record to an empty 0600 file before the marker write.
- **Deviations**: `_read_bounded_text` adds O_NONBLOCK, which the ledger read did not have.

### Step 5: Capture path
- **Actual**: `capture_report` works in this order:
  1. The stale branch.
  2. The provenance check: an unrecorded report is moved aside to
     `<report>.untrusted-<epoch>-<pid>`, with a tamper line giving the sha256 and length. If
     the rename fails, the capture is refused. An unreadable record means provenance is
     unknown, and the monotonic rule then applies.
  3. The monotonic check.
  4. The record append, which aborts the capture if it fails.
  5. The write.
  6. The preserve, for `findings` only, wrapped in `eval`.

  `read_existing` now reads raw octets and refuses a non-regular file (O_NONBLOCK).
- **Deviations**:
  - The hand-back `findings` test uses in-process `classify_text` instead of the sketch's
    `classify_message`. It is the same parser without a subprocess (NFR1).
  - A preserve failure caused by `no-rev` or `task-unresolved` is written to the log only.
    Every other preserve failure also goes to stderr through `warn_nonwrite`. Those two
    causes are expected states outside a CwF task tree, not write failures.
  - Existing `t/subagentstop` TC-30a line bound raised from 2 to 3. The added line is the
    legitimate `no-rev` preserve line, and the "no forged content" assertion is unchanged.

### Step 6: Authority rule in classify and preserve
- **Actual**:
  - **`classify_dir`** takes `preserved_run_dir` and `run_id`, and gains the `source` and
    `untrusted` result keys. It reads the round's copies first:
    - A `State: findings` copy that classifies `findings` is the authority.
    - Any other copy is `error` with a tamper warning, with one exception: a
      `State: error` copy falls through to scratch.
    - After dating, an unrecorded scratch report is `error` with an `untrusted` warning.
    - An unavailable record triggers one warning per round.

    Scratch is now read raw, hashed, then decoded with `Encode`.
  - **`run_attribution`** returns the run id as a third value.
  - **`security-review-classify`** derives the run dir with
    `preserved_run_dir(create => 0)`.
  - **The helper** re-stages a `preserved` lens after a suffix compare against current
    scratch (`source-diverged` on mismatch), refuses `untrusted` lenses as
    `source-untrusted`, and adds both causes to its closed vocabulary and `--help`.
- **Deviations**:
  - TC-16's findings lens expects `source-diverged` even when the substituted scratch is also
    unrecorded. So when a copy exists, the helper compares bodies and does not consult trust.
    Trust decides only lenses without a copy. This matches e-plan TC-16 and is more specific
    than d Step 6's "untrusted ⇒ source-untrusted".
  - The existing over-cap fixture in `t/review-report-preserve.t` planted unrecorded reports
    after the real producer had reset the record. Those reports are now correctly refused, so
    the fixture now records them as a capture would.

### Step 7: Docs, manifest, backlog
- **Actual**:
  - **Docs**: `glossary.md` updates *preserved report* (two producers, one writer, and the
    `State:` line) and *acknowledgement*, and adds a new *capture record* entry linked to
    *writer marker*. `security-review.md` § Preserving the reports adds the two provenance
    refusals, hand-back preservation and the two accepted limits. `plan-review.md` points to
    it.
  - **Manifest**: every recorded sha matched HEAD before the refresh, so there was no prior
    drift. New digests were taken with `sha256sum`, and `CWF::ReportPreserve` is registered
    without a permissions key. Helpers are at 0500 and libs at 0600. `cwf-manage validate`
    is OK.
  - **Backlog**: two entries added, *Capture log has no timestamps and no rotation* (split
    out) and *Three copies of _task_tree_name remain outside CWF::ReportPreserve*. Five
    retired to Task 281 with notes, and the reason *Enforce the plan-review record with a
    Stop hook* stays is in the backstop entry's note.
- **Deviations**: `glossary.md`, `plan-review.md` and `security-review.md` are also
  hash-tracked (the `data` section), which the plan's refresh list omitted. They were refreshed
  in the same way.

### Step 8: Validation
- **Actual**: `prove -r t/` passed: 118 files, 2520 tests. `cwf-manage validate` is OK. The
  live scratch parent holds no capture record and no moved-aside file, so no test reached it.
  AC2's live exercise is this phase's changeset round below.

### Step 9: Review fixes (owner: fix all, refactors included)
- **Actual**: every finding from the five lenses in the first round below.
  - **Write race (security).** `preserve_lens` is bound to the directory: it enters the run
    directory, checks that the physical cwd is inside the task directory, does every lookup,
    the write and the rename by relative name, then restores the cwd. The same path-based
    shape in the hooks' scratch `.out` write predates this task; backlogged as *Bind the
    capture hook scratch report write to its directory*.
  - **FIFO hangs.** `append_diagnostic` opens O_NONBLOCK and refuses a non-regular file.
    Every reader now goes through one function, `CWF::Common::read_regular` (O_NOFOLLOW,
    O_NONBLOCK, `-f` on the handle, fstat length before the read, optional size cap, returns
    the stat). `_read_bounded_text`, `read_existing`, `classify_dir` (scratch and copies) and
    the helper use it; `ReportPreserve::read_octets` is gone. `breach_window_of` in
    `cwf-record-code-review-disposition` gained O_NONBLOCK and the regular-file test.
  - **Reset ordering.** `begin_review_run` mints the run id and forms the marker text before
    it empties the record, so a run start that fails there leaves the previous run's record.
  - **Swallowed exception.** A `resolve_num` that dies is `allocation-failed` ("task
    directory lookup failed: …"), which the hand-back announces; `task-unresolved` stays the
    not-found case. Added to the helper's cause vocabulary.
  - **One provenance check.** `capture_record_admits` returns 1, 0, or unknown, with the
    digest taken once; the capture path and the classify both call it. The record line is
    parsed with named captures.
  - **One marker read.** `run_attribution` returns the validated marker third.
    `classify_dir` takes one `run =>` option (the `preserved_run_dir` hash) in place of
    `run_epoch`/`run_id`/`preserved_run_dir`; without it, it derives the run from that one
    marker (`create => 0`). `security-review-classify` is back to its HEAD bytes: the
    task-dir regex copy and the second marker read are gone.
  - **Path spelling.** Copies are looked up with `preserved_report_path` for every expected
    or discovered lens, not by listing the run directory, so a run directory that cannot be
    searched reads each copy as `error` with a warning. `classify_dir` returns each
    authoritative copy's path; the helper re-reads it from there and dates scratch from the
    stat of the descriptor it read, not a separate `lstat`.
  - **Smaller items.** `_family_file` serves `run_marker_path` and `capture_record_path`;
    `$LEDGER_MAX_BYTES` is `$RECORD_MAX_BYTES`; the helper's `@st` is gone; the `until`
    loop is a `while`; the double-negative stat test is gone. `plan-review.md` shows the
    `State:` line and names the composer; the glossary's *capture record* no longer links
    `#provenance`; comments on `append_diagnostic`, `run_attribution`, `classify_dir` and
    `breach_window_of` are updated.
  - **Tests.** TC-1 uses `stop_ack`; `review-report-preserve.t` has one record writer,
    reading the run and phase from the marker; `make_path_0700` is gone; fixture writes use
    a braced `print` and check `close`. New cases: the swapped-run-directory race, a dying
    task lookup, a failed run start keeping the record, `capture_record_admits`,
    `read_regular`/`append_diagnostic` against a FIFO (under an alarm), a symlink, oversize
    and a directory, and a FIFO `--from-changeset`.
- **Deviations**: a report whose fstat fails is now `error` in `classify_dir`, where Task
  277 made it stale (`missing:`). Both fail closed; the shared reader cannot test a
  descriptor it cannot stat for a regular file. `t/security-review-module.t` pins the new
  state.
- **Validation**: `prove -r -j8 t/` passed, 118 files, 2529 tests. Hashes refreshed with
  `sha256sum` for 11 files; the disposition helper's record matched HEAD before its refresh.
  `security-review-classify`'s entry returns to its HEAD digest. `cwf-manage validate` is OK.

### Step 10: Round-2 review fixes
- **Owner decisions**: bind the write by **inode identity** rather than by a re-resolved
  path; backlog the preserved-copy trust gap (*A preserved findings copy is trusted without
  the capture record*); fix the rest.
- **Actual**:
  - **Write race, completed (security 1).** `path_contained` re-resolves both sides at each
    call, so a swap of the task directory itself followed through every later check.
    `preserved_run_dir` now enters the task directory once, checks the physical cwd against
    the task tree AND the git root (the one anchor the sandbox cannot move), and records its
    `dev:ino` as `task_id`. Every creation and write goes through `_in_run_dir`: re-enter,
    compare identity, then per level `mkdir` (EEXIST accepted), `lstat` (a real directory),
    `chdir`, compare identity. `make_path` and the string checks are gone. The scratch-write
    backlog entry was re-added saying to compare identities, not re-resolved paths.
  - **Absent record (robustness 1).** New `append_record` never creates. The capture path
    aborts only when a readable regular record cannot be appended (the one case where a
    report with no line reads as a plant); an absent or non-regular record is provenance
    unknown, so the report is written and the log says so. The abort names the errno
    (best-practice 3). `append_diagnostic` and `append_record` share `_append_line`, so
    the name matches the contract (misalignment 3).
  - **Deleted scratch dir (robustness 2).** `classify_dir` resolves the round before the
    `opendir`; a missing dir with a known round reads the preserved copies.
  - **Silent refusal (best-practice 1).** `_derive_run` announces every cause except
    `no-rev` and `task-unresolved`, as the hand-back does.
  - **Run marker (improvements 1, misalignment 1).** `read_run_marker` reads through
    `_read_bounded_text`, so a FIFO marker is `unreadable`, not a stalled hook. This closes
    item 1 of the backlog entry *Changeset-review capture hardening*; its other items stand,
    so the entry stays.
  - **One context-block reader (improvements 2, best-practice 2).** `read_context_block` in
    `CWF::Common` returns the head block's lines and whether it was terminated; `_over_cap_of`
    and `breach_window_of` keep only their grammars.
  - **Smaller.** `read_regular` returns `(octets, why, stat, detail)`, each slot one kind of
    value; report decodes substitute, record decodes are strict, and nothing decodes in
    place; `capture_record_line` admits only phases a family maps; the helper names its
    suffix test; `_preserve_here` takes three arguments; `plan-review.md` uses the link form
    alone. Fixtures spell the marker with `run_marker_text`; the braced-print and
    `$place` cwd fixes are in.
  - **Tests.** Task-directory and task-tree swaps after derivation; absent record not
    recreated; FIFO record and FIFO marker; a phase no family admits; a deleted scratch dir;
    a task directory outside the repo announced by the classify. Fixtures now start with an
    empty record, as a real run does; two stale-rule cases record their report first.
- **Deviations**: none beyond the owner's two decisions above.
- **Validation**: `prove -r -j8 t/` passed, 118 files, 2545 tests. Hashes refreshed with
  `sha256sum`; perms at recorded values; `cwf-manage validate` is OK.

### Step 11: Round-3 review fixes
- **Owner decisions**: walk every level from the git root, as a module usable across the
  code estate; set the mode on the open handle; backlog the hook's unbounded reads (Low,
  *Bound the capture hook reads of cwf-project.json and the context block*); fix the rest;
  no round 4, clear the halt and commit.
- **Actual**:
  - **New `CWF::DirWalk::in_dir($anchor, $rel, $code, create => N)` (security 1).** From
    the anchor, each level is lstat'ed (a real directory, never a symlink), entered by its
    one-component name, and compared by dev:ino. Only the last N levels may be created. The
    cwd is restored by fchdir to a handle, and a refusal never runs `$code`. It returns
    `(1, @result)` / `(0, $why)`, and the flag alone in scalar context. `ReportPreserve` now
    walks from the git root on every write. `task_id`, `_identify_task_dir`, `_descend` and
    the `path_contained` anchor are gone: the walk is the containment. A task tree
    symlinked to `.claude/skills`, inside the repo, passed the old resolved-prefix check.
    The dot-leading base-path rejection was not added, because the walk already refuses
    that path.
  - **fchmod (security 2).** `atomic_write_text` chmods the File::Temp handle before
    `close`. A scratch probe confirmed it changes the file behind the handle, not a symlink
    swapped in at its name.
  - **Robustness.** A failed marker write removes the record it has just emptied, so the
    previous run reads as provenance unknown. A failed record append still writes the
    report, which classifies `untrusted` → `error`. A declared-`error` copy with no scratch
    report reads `error`, not `missing`. An unrecorded report dated in the run's first
    second is provenance unknown, not a tamper.
  - **Consistency.** `append_record`, `read_regular`, `read_context_block` and
    `capture_record_admits` have the scalar-context branch. `read_context_block` returns
    `(\@lines, undef, $ended)` / `(undef, $why)` and adds `absent`.
    `security-review-classify`'s `context_state` reads through it; `Fcntl` is dropped, and
    the drifted 0700 was clamped to the recorded 0500. `capture_record_digests` is folded
    into `capture_record_admits`. Classify returns the copy's octets, so the helper no
    longer re-reads them. `_over_cap_of` drops its unused captures. The glossary states the
    authority rule rather than pointing at the wrong entry.
  - **Tests.** New `t/dirwalk.t`. A round-3 containment case: a task tree symlinked inside
    the repo; it failed first against the previous module. Also: marker failure removes the
    record; same-second provenance (TC-9 now dates its plant after the first second); a
    declared-error copy with no scratch report; scalar-context cases. TC-11 now expects the
    report to be written.
- **Deviations**: none beyond the owner's decisions above.
- **Validation**: `prove -r t/` passed, 119 files, 2560 tests. Hashes refreshed with
  `sha256sum`, and `CWF::DirWalk` registered; `cwf-manage validate` is OK.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (live AC2 observation completes in the
      changeset rounds of f and g)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred; the
      `_task_tree_name` follow-up is the plan's own)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Changeset Review Round

**Round 1** (2163 production lines against the 2000 cap; 756 of them BACKLOG/CHANGELOG entry
moves by `backlog-manager retire`). The owner chose to run the five reviewers by hand over the
full changeset, and backlogged excluding both files from the cap count ("Exclude BACKLOG.md and
CHANGELOG.md from the review cap count"). All five returned `findings`; reports are in
`changeset-reviews/implementation-exec/1537fa3942cd-1790153363/`. The owner chose to fix all
of them, refactors included (Step 9).

**Live AC2 observation (round 1).** This round went through the new capture path:
- The capture record holds one line per reviewer for run `1790153363-4-8f5a59b6`.
- All five `findings` copies were placed at hand-back: their mtimes are 09:17–09:19, the
  hand-back times. The REDUCE re-staged them unchanged.
- The capture log has no move-aside, provenance-unknown or preserve-failure lines.
- The classify gave five `findings`, with `run-attribution: ok` and
  `changeset-context: present`.

**Round 2** (after Step 9; 2437 production lines against the 2000 cap, halt re-recorded). The
five reviewers were again run by hand over the full changeset. Preserve placed 5 of 5; the
classify gave five `findings`. Reports are in
`changeset-reviews/implementation-exec/1537fa3942cd-1790156387/`; fixed in Step 10.

**Round 3** (after Step 10; 2782 production lines against the 2000 cap, halt re-recorded). The
five reviewers were again run by hand over the full changeset. Preserve placed 5 of 5; the
classify gave five `findings`, `run-attribution: ok`, `changeset-context: present`. The
sections below are round 3's. Fixed in Step 11.

**Round 4**, run at `g` by owner decision. f's checkpoint had put Step 11 into this phase, so
g's changeset did not contain it. The five reviewers were run by hand over the Step 11 diff
only: round 3's reviewed tree against `1f10e996`, 16 files. Preserve placed 4 of 5, and
improvements had no findings. The classify gave:

- security: `findings`
- best-practice: `findings`
- improvements: `no findings`
- robustness: `findings`
- misalignment: `findings`

It also gave `run-attribution: ok` and `changeset-context: present`. Reports are in
`changeset-reviews/implementation-exec/1537fa3942cd-1790161248/`. The helper also reported the
task-wide window as over the cap; no halt was recorded, because f is already closed.

**Round-4 fixes** (owner: fix 1–7 and the item-8 comment; made during `g`, and committed
with it):

1. **First-second report.** A report dated in the run's first second is moved aside again,
   with a neutral log line in place of the tamper line. Step 11 had left it in the slot, which
   refused the genuine report, and the lens ended `capture-absent`. This brings the code back
   in line with the design (`c-design-plan.md:253`).
2. **`DirWalk` restore failure.** `DirWalk` returns `(0, $why, $ran)` when the cwd cannot be
   restored. If the code had died, the exception propagates with the restore failure
   appended. `preserve_lens` maps a failure after the write ran to `write-failed`.
3. **fchmod test.** `t/atomic-write-fchmod.t` pins the chmod to the handle.
4. **`read_context_block` consumers.** Its header now names all three consumers, and both
   siblings point to it.
5. **Append-failure comment.** The comment now states the `findings`-copy case, and that a
   later capture for the lens logs a false tamper line.
6. **Style.** `DirWalk` uses a bare `return`, and `//` in place of `||`.
7. **Base-path denylist.** `base_path_checked` now also rejects `.claude` and `.git`, and
   anything under them, as whole components.
8. **Worktree comment.** The anchor comments in `DirWalk` and `ReportPreserve` now name the
   nested-worktree exception, and state that `DirWalk` does not judge the destination.

Every new test failed first against the code before its fix: TC-9b ×4, `dirwalk.t` ×3,
TC-37 ×4 and fchmod ×1. `prove -r t/` passed, 120 files and 2567 tests, and
`cwf-manage validate` is OK.

**Round 5** (owner-requested, by hand, run during `g`). It covered the round-4 fixes only:
HEAD `1f10e996` against the working tree, 10 files. Preserve placed 5 of 5, all five lenses
returned `findings`, and the round classified with `run-attribution: ok`. Reports are in
`changeset-reviews/implementation-exec/1537fa3942cd-1790162800/`.

The three runtime lenses (security, best-practice, robustness) found one issue: the new
`.claude`/`.git` base-path check, and the old `.cwf` check, are case-sensitive, so a
case-insensitive macOS filesystem gets around them. Everything else is small:
- merge the `.cwf` and `.claude`/`.git` clauses;
- `_in_run_dir`'s return comment;
- a bare `worktree-process.md` reference;
- the `return` inside `eval`;
- the stringified rethrow;
- the positional boolean passed to `_move_aside`;
- the glossary still says an append failure aborts the capture.

**Round-5 fixes** (owner: implement all of them):
- One case-insensitive, ASCII-only clause (`/iaa`) now covers `.cwf`, `.claude` and `.git`.
  TC-37 rejects mixed-case forms and still accepts `.github-docs`.
- `DirWalk` no longer uses `return` inside `eval`.
- An exception object is rethrown unchanged when the restore fails, and the restore failure
  is warned.
- `_in_run_dir`'s comment now covers all three return shapes.
- The worktree reference uses its repo-relative path.
- `_move_aside` takes `ambiguous =>`.
- The glossary's append-failure wording is fixed.

Both new behaviour tests failed first against the round-5 code. `prove -r t/` passed, 120
files and 2567 tests, and `cwf-manage validate` is OK.

**Round 6** (by hand, over the round-5 fixes only: 7 files, 183 lines). All five lenses
returned `no findings`, with `run-attribution: ok`. There was nothing to preserve (run key
`1537fa3942cd-1790163763`).

## Review: implementation-exec

### Security Review

**State**: findings

Summary: unsandboxed hand-back write is contained only by repo-root prefix after symlink resolution, so a sandbox-writable base-path config or task-dir symlink can steer it into sandbox-denied dirs like .claude/skills; atomic_write_text chmods by path (symlink-followable) from the hook; hook's new config read is not FIFO-safe

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/implementation-exec/1537fa3942cd-1790157679/security.md`

### Best-Practice Review

**State**: findings

Summary: new shared readers and capture-record helpers return (value, reason) pairs without the scalar-context branch their own module mandates, so a scalar caller of append_record reads failure as success and capture_record_admits inverts; the context-block reader's second slot is a boolean on success but an error string on failure

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/implementation-exec/1537fa3942cd-1790157679/best-practice.md`

### Improvements Review

**State**: findings

Summary: the security-review-classify context_state helper still opens the changeset context block with its own reader, skipping the new shared one and its FIFO guard; one capture-record export has a single caller; the preserve helper re-reads a copy classify just read

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/implementation-exec/1537fa3942cd-1790157679/improvements.md`

### Robustness Review

**State**: findings

Summary: a failed marker write after the capture-record reset makes the prior run's genuine reports read as plants; a failed record append drops the report so a findings lens ends capture-absent; a preserved error copy with reaped scratch reads missing

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/implementation-exec/1537fa3942cd-1790157679/robustness.md`

### Misalignment Review

**State**: findings

Summary: security-review-classify still hand-rolls the changeset-context header read without the new FIFO guard; the shared context-block reader overloads its second return slot as flag or reason; a glossary pointer sends readers to an entry lacking the rule

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/changeset-reviews/implementation-exec/1537fa3942cd-1790157679/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered in 11 steps over six review rounds; rounds 4–6 ran during `g`, by hand. `prove -r t/`: 120 files, 2567 tests. `cwf-manage validate` OK. Committed as 1f10e996, with the round-4 and round-5 fixes in ce37eb96.

## Lessons Learned
Step 11 was committed into this phase after its last review round, so no later changeset could see it. Review a post-round fix diff before the checkpoint. Re-reviews scoped to that diff converged where full-changeset rounds did not.

## Review: Owner Choice (Reviewed)

**State**: reviewed

owner chose manual full review

```text
window 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f phase f production 2782 cap 2000 files 37
digest 0eebec83eb2e
```
