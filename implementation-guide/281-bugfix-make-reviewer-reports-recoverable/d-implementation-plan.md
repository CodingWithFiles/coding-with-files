# Make reviewer reports recoverable - Implementation Plan
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.1
- **Review Anchor**: 3e4608d29006a0e4abbfe3801e4cbcd2068dd768
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Make reviewer reports recoverable following the approved design and requirements.

Implements `c-design-plan.md` D1–D6. **Excluded, restated:** no automatic retry or re-emit of
a lost or verdict-less report (Task 279 owner decision). **Unchanged, restated:** `findings`
and `error` are preserved, `no findings` is not; hooks stay fail-open with empty PreToolUse
stdout; no `.claude/settings.json` registration changes.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Fail-first (b- AC1).** Every FR2–FR4 test case is written and run against the code **before**
its step's change, and its failure is recorded in `g-testing-exec.md`. FR1's case (Step 1) is
exempt by name: it proves current behaviour and is expected to pass first time.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ReportPreserve.pm` (new) — `preserved_run_dir`, `preserve_lens`,
  `compose_header` (+`State:` line), `preserved_state` (the header's one reader),
  `_over_cap_of`, `_slurp_raw`, `_task_tree_name`, moved from the helper (D2, D3). **Never
  prints, never exits, never dies**: every failure is `(undef, $cause)`, and the helper maps
  causes to its own stdout and exit codes. It now runs from an **unsandboxed** hook, and its
  header says so. It does not `use CWF::SecurityReview` (that module uses it).
- `.cwf/scripts/command-helpers/review-report-preserve` — thin caller of the module; per-lens
  branch for an existing preserved `findings` copy (re-stage, suffix-compare); new causes
  `source-untrusted`, `source-diverged` in the header's closed vocabulary (D2, D4).
- `.cwf/lib/CWF/ReviewCapture.pm` — record-then-write; plant move-aside; capture-time
  `preserve_lens` for `findings`, in `eval` (D1, D4).
- `.cwf/lib/CWF/Common.pm` — per-family capture-record basename in the `%RUN_MARKER` spec,
  `capture_record_path($family)`, `capture_record_line`, `capture_record_digests`; the bounded
  regular-file read lifted out of `read_ledger` into one private helper both readers call
  (D4).
- `.cwf/lib/CWF/SecurityReview.pm` — `classify_dir` authority rule behind
  `preserved_run_dir => $dir`; trust check after dating (D4).
- `.cwf/lib/CWF/ArtefactHelpers.pm` — `begin_review_run` **resets** the family's capture
  record to an empty 0600 file just before the marker write (D4, amended below).
- `.cwf/scripts/command-helpers/security-review-classify` — derive the run directory with
  `preserved_run_dir(create => 0)` and pass it (D4).

**Design amendment (from this round, recorded in `c-design-plan.md` D4).** The capture record
is one file **per family**, reset to empty at that family's run boundary, instead of one shared
file compacted by epoch. Only the current run's lines are ever read (capture and classify both
date before they trust; stragglers are refused before any append), so earlier runs' lines have
no reader. An **empty** file rather than none also means absence during a run is itself a
signal (reaped or tampered), which closes the first-reviewer gap an unlinked-when-empty file
left open.

### Supporting Changes
- `.cwf/security/script-hashes.json` — refresh `sha256` for every hashed path above
  (ArtefactHelpers, Common, ReviewCapture, SecurityReview, review-report-preserve,
  security-review-classify) and register `CWF::ReportPreserve` in the same shape as the
  other `CWF::` modules; per `.cwf/docs/conventions/hash-updates.md` (pre-refresh
  `git log` check per file, `sha256sum`, validate). Helpers stay 0500, libs 0600.
- `.cwf/docs/glossary.md` — preserved report (producer, when written, `State:` line),
  acknowledgement, new *capture record* entry linked to *writer marker* (FR6).
- `.cwf/docs/skills/plan-review.md` § "Preserving the reports" and
  `.cwf/docs/skills/security-review.md` — reports are placed at hand-back; the two new
  causes; a preserved `error` file is labelled not-a-report.
- `BACKLOG.md` / `CHANGELOG.md` via `backlog-manager` only (FR5, D6): split the capture-log
  item out of the /tmp-window entry, then retire five entries; add a follow-up for the three
  remaining `_task_tree_name` copies.
- Tests: `t/report-preserve.t` (new), `t/review-report-preserve.t`,
  `t/pretooluse-changeset-review-capture.t`, `t/subagentstop-changeset-review-capture.t`,
  `t/security-review-module.t`, `t/security-review-classify.t`, `t/common.t`,
  `t/artefacthelpers.t`.

## Implementation Steps
### Step 1: FR1 — plan-family hand-back proof (test only)
- [ ] Add to `t/pretooluse-changeset-review-capture.t`: a `cwf-plan-reviewer-robustness`
      hand-back with a full `findings` report under a `plan-review-run` marker, then a
      stop-hook call with a verdict-less acknowledgement; assert the report path holds the
      report and classifies `findings`. Isolated repo per the `run_hook` default.

### Step 2: Extract `CWF::ReportPreserve` (behaviour-preserving)
- [ ] Move `preserved_run_dir` (helper lines 218–349: marker read TTL-exempt, task/phase
      cross-checks, `run_key`, task resolution, probe, pre-/post-mkdir containment),
      `compose_header`, `_over_cap_of`, `_slurp_raw`, `_task_tree_name` into the module;
      `preserve_lens` from the per-lens loop body (destination, symlink refusal,
      identical-occupant compare, atomic write, length assert, bad-file unlink).
- [ ] **Parameterise as they move**: no helper globals. `compose_header` and `_over_cap_of`
      read `\%run`; `_task_tree_name` takes `prog` (as `classify_dir` does); every `fail()`
      / `print` / `exit` in the moved bodies becomes a returned cause.
- [ ] `preserved_run_dir` options: `marker => \%info` (use an already-validated marker, no
      re-read — the hook passes its own, so a run boundary between two reads cannot file run
      N's report under N+1); `task_num`/`phase` cross-checks (helper only); `create => 0`
      (classify: no `make_path`, report the dir or its absence).
- [ ] **Anchor containment at the git root** (security): `path_contained($task_tree, $root)`
      before the pre-mkdir check, so a symlinked task tree cannot carry the unsandboxed hook's
      write outside the repo.
- [ ] `_slurp_raw` gains `O_NONBLOCK` and a regular-file check on the open handle (as
      `CWF::ActiveHours` does), so a FIFO at a destination cannot hang the hand-back hook.
- [ ] Concurrent creation needs no new code — `File::Path::_mkpath` already treats a
      concurrent creator's directory as created. Correct the stale "EEXIST is not reachable
      here" comment instead.
- [ ] Helper becomes: args → `preserved_run_dir` → `classify_dir` → loop over
      `preserve_lens` → stage/verify → record. stdout, exit codes and causes unchanged.
- [ ] `t/review-report-preserve.t` green unchanged — the proof the extraction preserved
      behaviour. New `t/report-preserve.t` unit-tests `preserved_run_dir` and `preserve_lens`
      directly, including five concurrent `preserve_lens` calls into one new run dir (AC3h)
      and a task tree symlinked outside the repo (refused, nothing written). **AC3h is exempt
      from fail-first by name, as FR1 is**: it proves a property `make_path` already has, so
      it is expected to pass first time; its first run is recorded in `g-` as such.

### Step 3: D3 — `State:` header line
- [ ] Fail-first: extend `t/review-report-preserve.t` with an `error` lens asserting the
      header's not-a-report line; record the failure.
- [ ] `compose_header(\%run, $lens, $state)` emits `State: findings` or the `error` line.
      `preserved_state($octets)` beside it is the one reader of that line (classify's step 1
      uses it). Update the existing byte-exact header assertions.

### Step 4: D4 — capture record (Common + run-boundary reset)
- [ ] Fail-first cases in `t/common.t` and `t/artefacthelpers.t`: line grammar; digest lookup
      (0/1/2 digests; malformed line ignored; oversize and symlink ⇒ `(undef, $why)`; empty
      file ⇒ `([])`, i.e. known-empty, not unknown); `begin_review_run` leaves an empty 0600
      record for its family and does not touch the other family's.
- [ ] **Digests are over UTF-8 octets, everywhere.** `capture_record_line` takes the octets
      `atomic_write_text` is given; every verifier (capture's existing-file check, classify)
      hashes the file's **raw** bytes, never text decoded through `:encoding(UTF-8)`. Every
      fixture in Steps 4–6 carries a non-ASCII character (an em dash), because an ASCII
      fixture cannot tell the two apart.
- [ ] `capture_record_line` validates run/phase/lens and composes
      `run=… phase=… reviewer=… sha256=…\n` (`Digest::SHA`); written with
      `append_diagnostic(capture_record_path($family), $line)`.
- [ ] Lift `read_ledger`'s bounded read (`O_NOFOLLOW`, fstat regular-file, size cap) into one
      private Common helper; `read_ledger` and `capture_record_digests` both call it.
      `capture_record_digests` returns `(undef, $why)` only when the file cannot be read.
- [ ] `begin_review_run`: after the phase-admitted early return and before the marker write,
      replace the family's record with an empty file (`atomic_write_text`, 0600; refuse
      through a symlink via the existing `_unlink_guarded` discipline). No epoch compactor.

### Step 5: D4 + D1 — capture path
- [ ] Fail-first cases (hand-back hook and stop hook, isolated repos):
  - AC4a — a well-formed `no findings` plant at the report path **before any capture of the
    run** (record freshly reset, empty): genuine report lands, plant moved to
    `<report>.untrusted-<epoch>-<pid>`, tamper line carries path, sha256, length.
  - robustness — a genuine non-ASCII `findings` report followed by the acknowledgement stays
    in place (its digest matches), is not moved aside.
  - robustness — empty hook stdout on a successful capture-time preserve and on an
    identical-occupant result.
  - robustness — record unreadable (oversize): stored `findings` is **not** replaced by a later
    acknowledgement; append failure aborts the capture.
  - AC4c — `error` then `findings` from the same reviewer still upgrades; TC-2H-4/6 green.
  - AC3a — after a `findings` hand-back the preserved report exists in the run dir, unstaged.
  - AC3e — acknowledgement after a preserved `findings` leaves it byte-identical.
  - AC3d — `preserve_lens` failure (read-only task dir) still captures and exits 0 with
    empty stdout.
  - NFR4 — a symlinked `plan-reviews` dir, destination, or task tree planted before hand-back
    is refused; nothing written outside the tree; the capture still lands; exit 0, empty
    stdout.
- [ ] `capture_report`: after the stale branch, read digests; trusted/unknown ⇒ monotonic
      unchanged; untrusted ⇒ rename aside (refuse capture if rename fails) and treat as
      absent. Append record (abort on failure) → `atomic_write_text` → if the message
      classifies `findings`, `eval { preserved_run_dir(marker => $info); preserve_lens }`
      (copy `$@` at once, `eval { …; 1 } or do { … }` form), log a named cause on failure.

### Step 6: D4 — authority rule in classify and preserve
- [ ] Fail-first cases in `t/security-review-module.t`, `t/security-review-classify.t`,
      `t/review-report-preserve.t`:
  - AC3b — scratch leaf deleted after a capture-time preserve: classify `findings`, preserve
    re-stages the existing copy, exit 0.
  - AC4b — scratch substituted after capture: classify keeps `findings` (preserved copy),
    preserve `refused (source-diverged)` exit 3; for a `no findings` lens (no copy) classify
    `error` + stderr `untrusted`, preserve `refused (source-untrusted)`.
  - security D4-1 — preserved copy edited to a `no findings` body under a `State: findings`
    header ⇒ `error`, tamper warning, no fall-through.
  - robustness D4-4 — a previous round's leftover in scratch is `missing:`, no tamper warning.
  - AC4f — a refused lens's bytes are not copied into the run dir.
  - robustness — re-running the preserve helper after the author has filled in
    `# Author Response` still re-stages the copy (no `source-diverged`).
  - `security-review-classify` creates nothing in the task tree.
- [ ] `classify_dir(..., preserved_run_dir => $dir)`: dating first; then per lens steps 1–4;
      step 1 reads the copy through the same `O_NONBLOCK` regular-file read and
      `preserved_state`.
- [ ] `security-review-classify` derives the run dir with `preserved_run_dir(create => 0)`
      and passes it; on failure omits it.
- [ ] Preserve helper: a lens with an existing preserved `findings` copy ⇒ re-stage it; if
      scratch is present and trusted, **suffix-compare** — the copy is header + `"\n"` +
      the exact octets, so not-diverged is `substr($have, -length $body) eq $body`. No header
      parse, so a hand-edited Author Response cannot trip it. Untrusted ⇒ `source-untrusted`.

### Step 7: Docs, manifest, backlog
- [ ] Glossary, `plan-review.md`, `security-review.md` per Supporting Changes.
- [ ] Manifest refresh per `hash-updates.md`; perms at recorded; `cwf-manage validate` OK.
- [ ] `backlog-manager add` the capture-log item and the `_task_tree_name` follow-up;
      `backlog-manager retire` ×5 with notes. *Enforce the plan-review record with a Stop
      hook* stays unchanged: `backlog-manager modify` edits priority only and BACKLOG is not
      hand-edited, so why it stays is recorded in the backstop entry's retire note.

### Step 8: Validation
- [ ] `prove -r t/` green; `cwf-manage validate` OK.
- [ ] This task's `f`/`g` changeset rounds exercise the changed path live (AC2).

## Code Changes
### Before (`capture_report`, monotonic gate)
```perl
if ($state == 1 && overwrite_licensed($mtime, $info->{epoch})) { ...; $state = 0; }
if ($state == 1) { ... monotonic compare ... }
atomic_write_text($target, $octets, mode => 0600);
```

### After
```perl
if ($state == 1 && overwrite_licensed(...)) { ...; $state = 0; }
if ($state == 1 && _untrusted($family, $info, $phase, $reviewer, $target)) {  # raw bytes
    _move_aside($target) or return;   # tamper line with sha256 + length
    $state = 0;
}
if ($state == 1) { ... monotonic compare, unchanged ... }
my ($line) = capture_record_line($info->{run}, $phase, $reviewer, $octets) or return;
append_diagnostic(capture_record_path($family), $line) or return;   # record-then-write
atomic_write_text($target, $octets, mode => 0600);
_preserve_at_capture($info, $reviewer, $octets)                       # eval, never dies
    if (classify_message($msg) // '') eq 'findings';
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Review cap
Production diff is dominated by the Step 2 move (≈400 lines out of the helper, ≈450 into the
module) plus ≈300 lines across Steps 3–6; tests do not count. Expected under the 2000-line
cap for one `f` round. If `security-review-changeset` exits 2, take a route from
`security-review.md` § "The over-cap halt" — do not self-route.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `51a7eb8dc9416a6c960c2e498714ba20924847aa`
Run key: `51a7eb8dc941-1790150612`

### Security Review

**State**: findings

Summary: moving preserved-report writes from the sandboxed helper into the unsandboxed capture hook keeps containment anchored only on the task-tree path, which is checked as text; a symlinked task-tree root passes both abs_path checks and would let the hook write outside the repo — add a task-tree-within-git-root check and a test

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/implementation/51a7eb8dc941-1790150612/security.md`

### Best-Practice Review

**State**: findings

Summary: the concurrent-preserve mkdir fix and its five-way test are bundled into a step labelled behaviour-preserving with no recorded fail-first run, contrary to the plan's own every-FR3-test-fails-first rule

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/implementation/51a7eb8dc941-1790150612/best-practice.md`

### Improvements Review

**State**: findings

Summary: the capture record needs no epoch compactor since only the current run's lines are ever read — reset a per-family file at the run boundary instead; the concurrent-mkdir handling is already provided by make_path; the diverged-body check can be a suffix compare rather than a header-stripping parser

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/implementation/51a7eb8dc941-1790150612/improvements.md`

### Robustness Review

**State**: findings

Summary: capture-time trust check hashes decoded text rather than the written octets, so any non-ASCII genuine report reads as a plant and is displaced by the acknowledgement; an unlinked-when-empty record leaves each run's first reviewer unprotected; hook re-reads the run marker; moved code prints to hook stdout; body compare breaks after author responses

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/implementation/51a7eb8dc941-1790150612/robustness.md`

### Misalignment Review

**State**: findings

Summary: the preserved-header parse is planned twice (classifier and preserve helper) with no home beside the header writer; the capture-record reader and compactor copy the ledger's reader and compactor without saying which is canonical; moved subs still read helper globals

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/implementation/51a7eb8dc941-1790150612/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–8 were executed as planned. Steps 9–11 were added for review fixes. Deviations are recorded per step in `f-implementation-exec.md`.

## Lessons Learned
The plan's hash-refresh list missed the hash-tracked docs (the `data` section). Derive that list from the manifest, not from memory.
