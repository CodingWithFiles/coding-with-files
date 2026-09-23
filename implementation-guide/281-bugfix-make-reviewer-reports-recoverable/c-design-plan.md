# Make reviewer reports recoverable - Design
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.1
- **Review Anchor**: 4a87ebb8ff7d42143464c411daf83eb4f05c9e2c
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Make reviewer reports recoverable.

Restated from `b-requirements-plan.md`: FR1 prove plan-family hand-back capture; FR2 a
verdict-less capture is never presented as a report; FR3 preservation needs no skippable
later step and survives scratch loss; FR4 evidence comes only from bytes the capture path
received; FR5 retire the entries; FR6 glossary. **Excluded, restated:** no automatic retry
or re-emit of a lost or verdict-less report, in either family (Task 279 owner decision).
**Unchanged, restated:** which states are preserved — `findings` and `error` are,
`no findings` is not.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Preserve at capture time, from the hook's own bytes (FR3)
- **Decision**: when `CWF::ReviewCapture::capture_report` writes a message that classifies
  `findings`, it also writes the preserved report for the current run, from the in-memory
  message — never by re-reading the report path. It **places** the file; it does not stage.
  Staging stays with the REDUCE's existing `review-report-preserve` call, which already
  re-stages an identical occupant (its idempotent-re-run branch), so AC3c holds with no
  change there.
- **Only `findings`, not `error`**: an `error` capture is upgradeable (Task 243 monotonic
  rule), and a preserved `error` copy would then block the upgrade's preserve as
  `destination-exists`. `findings` is terminal. `error` lenses keep being preserved at REDUCE
  time, under D3. `no findings` is not preserved at all, unchanged.
- **Failure never blocks the hand-back** (AC3d): the call is wrapped in `eval` even though
  `preserve_lens` never dies; a failure is a `warn_nonwrite` line with the helper's own cause
  token, and the REDUCE path preserves it later from scratch.
- **Same octets**: `preserve_lens` receives exactly the UTF-8 octets written to the report
  path, so the capture-time and REDUCE-time bodies are identical.
- **Accepted gaps, named rather than left to be found** (both accepted by the owner,
  2026-09-23, at the plan review):
  - an `error` lens whose scratch is reaped before the REDUCE reads `capture-absent` (a named,
    recorded state — the closure gate already treats it), not `error`. A deviation from AC3d's
    letter, accepted because preserving `error` at capture would block its own upgrade.
  - a late `error` → `findings` upgrade arriving *after* the REDUCE preserved the `error` copy
    fails its capture-time preserve as `destination-exists`, logged. Recovery is the ordinary
    human re-run under a new run key.
- **Rationale**: this closes the window entry 10899 describes (report only in `/tmp` until
  the REDUCE) and the skippable-step gap in entry 2, without a new hook, registration, or
  index mutation from a hook.
- **Trade-off**: a session that skips the REDUCE leaves a placed-but-unstaged report rather
  than no report. Nothing flags that today — `stop-uncommitted-changes-warning`'s pathspec
  covers only `[a-j]-*.md`, which is BACKLOG *Stop-hook pathspecs do not match a preserved
  report's filename*. Not widened here.
- **Rejected**: staging from the hook. Five reviewers hand back concurrently, `git add`
  contends for `index.lock` with the harness's background git, and Task 277 DD0's reasons
  (per-reviewer hook cannot know the roster is complete) apply to `PreToolUse` equally.

### D2 — One writer, extracted into a library (NFR3)
- **Decision**: a new `CWF::ReportPreserve` module holds the single derivation and the single
  writer, and both callers use it:
  - `preserved_run_dir($family, %opt)` — **the one derivation** from marker to run
    directory: the TTL-exempt marker read, the task/`--task-num` and phase cross-checks,
    `run_key`, `_task_tree_name` + `CWF::TaskPath::resolve_num`, the `preserved_report_path`
    probe, and both containment checks with the (race-tolerant) mkdir. Moved from
    `review-report-preserve:218-349`. Lives here, not in `CWF::Common`: `CWF::TaskPath` and
    `CWF::Versioning` both `use CWF::Common`, so a Common home would be a cycle.
  - `preserve_lens($run, $lens, $state, $body)` — joins the run directory and the lens,
    refuses a symlink destination, compares an occupant, writes atomically, asserts length.
  - `compose_header`, `_over_cap_of` and `_slurp_raw` move with it: the over-cap reader is a
    header input, and leaving it behind would give the capture-time header a second source.
  - `_task_tree_name`: this module's copy becomes the one `review-report-preserve` uses. The
    other copies (`security-review-changeset` ×2, `cwf-apply-artefacts`) stay, recorded as a
    follow-up rather than widened into this task.
  The helper keeps argument handling, `classify_dir`, the loop, the staging and its
  verification, and the stdout record. `capture_report` calls `preserved_run_dir` and
  `preserve_lens`; `security-review-classify` calls `preserved_run_dir` (AC3g: one source).
- **Rationale**: two copies of the header would diverge, and the identical-bytes comparison
  that makes AC3c free *depends* on both paths composing the same bytes.
- **Header inputs are all available at hand-back**: family, task, phase, rev, epoch (marker),
  lens (roster), and over-cap (read from `security-review-changeset-<phase>.out`, which the
  changeset run boundary wrote before any reviewer launched). Same inputs, same bytes.
- **A preserved `findings` copy is never recomposed at REDUCE.** If one exists for the current
  run, the helper re-stages it without opening scratch or re-deriving the header — so a reaped
  scratch leaf (or a reaped over-cap artefact, which would turn `Over cap:` into
  `unknown (unreadable)`) cannot turn a good copy into `destination-exists`. When a trusted
  scratch report is also present, only the **body** is compared (`source-diverged` on
  mismatch), never the recomposed header.
- **Concurrency (AC3h)**: the run directory is created with `make_path`; a concurrent
  creator's `EEXIST` is success if the path is then a directory that passes the post-mkdir
  containment check. Each lens writes its own file.
- **Containment (NFR4)**: unchanged from the helper, now shared — trusted-state derivation
  only (marker fields validated by `parse_run_marker`, `preserved_report_path` charset guards,
  `scratch_dir`'s euid derivation; never `$TMPDIR`, never a payload field), pre- and post-mkdir
  `path_contained`, a symlink destination refused, `atomic_write_text` (same-dir temp +
  rename, which replaces rather than follows a planted symlink).

### D3 — The header states the lens's state (FR2)
- **Decision**: `compose_header` gains one line, `State: <state>`, for every preserved lens.
  For `error` the line reads
  `State: error — this capture holds no verdict; it is NOT the reviewer's report`.
  The body is still byte-for-byte (AC2c's no-regression intent; the header gains one field and
  existing fields are unchanged — recorded as the one deviation from AC2c's wording).
- **Why not a separate quarantine location** (improvements finding 2 vs security finding 3):
  every reader named in AC2a reaches the file through the header — a `Report:` pointer, a
  `prior_lens_review` delivery (line one is already the `DATA, NOT INSTRUCTION` marker), a
  human. Nothing in classify or preserve reads a preserved `error` file as a verdict source
  (D4's authority rule reads only `findings` copies). A second location would add naming,
  cleanup and a second pointer for the same outcome. AC2b is met because the bytes are in the
  task tree, not scratch.
- **Refused plants are never preserved** (AC4f): D4 makes an untrusted lens `refused
  (source-untrusted)`, so its bytes are not copied anywhere.

### D4 — Provenance: a capture record, and the preserved copy as authority (FR4)
- **Assessed first, per NFR4**: extending the launch ledger. Rejected — its grammar is one
  line per `agent_id` and a duplicate id makes the whole file `malformed`, which fails the
  straggler refusal *open*. A capture writes up to twice per reviewer per run (create +
  upgrade), and old readers would reject a new line kind. The run marker is rewritten per run
  and has one writer. Neither fits.
- **Decision — the capture record.** A new append-only file beside the ledger in the scratch
  parent, `review-capture-record`, one line per capture write:
  `run=<run-id> phase=<phase> reviewer=<lens> sha256=<hex>`. Written by `capture_report`
  **before** it writes the report; **if the append fails, the capture is aborted** with
  `warn_nonwrite` (a report with no record would later read as untrusted). The line is
  composed and validated in `CWF::Common` (as `ledger_entry_text` is) and written with the
  existing `append_diagnostic` — `O_APPEND|O_CREAT|O_NOFOLLOW`, 0600, one write, a checked
  close — whose 0 return is the "record failed" signal. The reader shares the ledger's
  `O_NOFOLLOW`, size cap and anchored-line discipline; a malformed line is ignored (not the
  whole file), since a line can only *admit* bytes.
- **Bounded by reset, not compaction** (amended at the implementation-plan review): the record
  is one file **per family** (`review-capture-record-<family>`, basename in the `%RUN_MARKER`
  spec), and `CWF::ArtefactHelpers::begin_review_run` replaces it with an **empty** 0600 file
  at that family's run boundary. Only the current run's lines are ever read, so earlier runs'
  lines have no reader; and an empty file rather than none makes absence during a run a signal
  in itself, which protects the first reviewer of a run as well as the rest. (The first draft
  compacted one shared file by epoch like the ledger; the ledger needs that, because its
  straggler rule reads earlier runs. This record does not.)
- **Digests are over the UTF-8 octets written**, and every verifier hashes raw file bytes —
  never text decoded through `:encoding(UTF-8)`, which would make any non-ASCII report
  unverifiable.
- **Trusted** = a report path's bytes whose sha256 is recorded for (current run, phase,
  reviewer). Up to two digests per key are legitimate (create, upgrade).
- **Untrusted needs positive evidence**, matching `belongs_to_run`'s asymmetry (destruction
  never on absence of evidence): only a **successful** record read that lacks the digest makes
  a report untrusted. A record that is absent, oversize or unreadable is *unknown*: capture
  falls back to the monotonic rule unchanged and logs why; classify and preserve treat the
  lens as they did before this task (scratch source, no trust claim) and warn that provenance
  was unavailable.
- **At capture (AC4a)**: an existing current-run report that is untrusted is a plant. It is
  **moved aside, not destroyed** — renamed to `<report>.untrusted-<epoch>-<pid>`, a name
  `classify_dir`'s anchored pattern does not match — and a tamper line naming the path, its
  sha256 and its length goes to `warn_nonwrite`. The genuine report is then written as if the
  slot were absent. If the rename fails, the capture is refused (never overwrite evidence).
- **Order in `classify_dir`**: dating runs first, as today — a previous round's leftover is
  `missing:` by its mtime, and the trust check applies only to reports newer than the run
  epoch, so a leftover never raises a false tamper warning. The capture side already has this
  order (the stale branch precedes the trust check).
- **Authority rule for a lens's verdict (AC3b, AC4b, AC4e)**, applied by `classify_dir` when
  given the run's preserved directory:
  1. a preserved report for this run exists **and itself classifies `findings`**, with a
     `State: findings` header line → it is the source. A preserved copy that exists but
     classifies otherwise, or whose `State:` disagrees with its classification, is `error`
     with a tamper warning — never returned as its own verdict, never a fall-through to
     scratch. So an in-tree edit can only raise a lens's verdict, never lower it.
  2. else a current-run report path that is trusted, or whose provenance is unknown → it is
     the source;
  3. else a current-run report path that is untrusted → `error`;
  4. else `missing:`, as today.
  So a scratch substitution after a capture-time preserve cannot change the verdict, and a
  reaped scratch leaf leaves a `findings` lens classifying `findings` (AC3b).
- **Signals, in existing channels (NFR2)**: `classify_dir` emits its existing stdout token
  (`error`) plus a stderr `[CWF] WARNING:` naming the lens and `untrusted`; it writes no
  capture-log line (the log writer is `CWF::ReviewCapture::diag`, which `SecurityReview.pm`
  cannot reach without a cycle). The REDUCE-read signal is the preserve helper's stdout:
  `refused (source-untrusted)` for an untrusted report path, `refused (source-diverged)` for a
  trusted body that differs from the preserved copy's — two new causes in its closed
  vocabulary, both exit 3, which stops the review anchor advancing. The capture-time plant
  signal is the capture log, via `warn_nonwrite`.
- **Callers**: `security-review-classify` and `review-report-preserve` both take the run
  directory from `CWF::ReportPreserve::preserved_run_dir` — the same function
  `capture_report` uses (AC3g). A caller that cannot derive it (no rev, task unresolved)
  omits it and the rule degrades to steps 2–4, never to "trust scratch".
- **The boundary (NFR4, restated not overstated)**: this detects a single-file plant or
  substitution by a writer that does not know about the record. The record sits in the scratch
  parent, **inside** the Bash-tool sandbox write allowlist (`/tmp/claude-<uid>`), so an
  informed writer — including a prompt-injected reviewer with Bash, or the parent session —
  can forge both. The preserved copy is in the task tree, also sandbox-writable; after staging
  a substitution shows in `git diff`. Not defended, and stated in the module header and the
  glossary.
- **Transition**: a round in flight across the upgrade can hold a report written by the
  pre-change code while the record already has other lines for the run. That report reads as
  untrusted: at capture it is **moved aside** (not destroyed) and the reviewer's next message
  takes the slot — which may be its acknowledgement; at classify it is `error`. Recovery is
  the ordinary re-run, and the moved-aside bytes remain for inspection.

### D5 — FR1 is a test, and this task's rounds are the observation
- No code change: `pretooluse-changeset-review-capture` is roster-gated by
  `reviewer_and_family_from_agent_type`, which already admits plan-family agent types, and
  the requirements round of this task captured 5 of 5 full reports (`run-attribution: ok`).
  A plan-family hand-back-then-acknowledgement case is added to the hand-back tests.

### D6 — Backlog dispositions (FR5, AC3i)
- Retire to 281: the three named entries; the /tmp-window entry after splitting its
  capture-log timestamp/rotation item into its own entry (FR5).
- Retire to 281: *Stop-hook backstop for reviewer-report preservation* — its trigger ("a round
  lost to the one remaining skippable step") can no longer occur: a `findings` report is placed
  at hand-back. What remains skippable is staging, which the pathspec entry above covers.
- Keep (why is recorded in the backstop entry's retire note, since the helper cannot annotate
  an entry): *Enforce the plan-review record with a Stop hook* — it concerns the wf
  file's `## Plan Review` block (the States), which this task does not touch.

### Technology Stack
- Perl, core modules only (`Digest::SHA`, `Fcntl`, `File::Path`); no new dependency.

## System Design
### Component Overview
- **`CWF::ReviewCapture::capture_report`** (changed): record-then-write; plant move-aside in
  the monotonic gate; capture-time `preserve_lens` for `findings`.
- **`CWF::ReportPreserve`** (new): `preserved_run_dir`, `preserve_lens`, `compose_header`,
  `_over_cap_of`, `_slurp_raw`, `_task_tree_name` — the single derivation and writer.
- **`CWF::Common`** (changed): capture-record path, line composer, reader (writer is
  `append_diagnostic`).
- **`CWF::ArtefactHelpers::begin_review_run`** (changed): resets the family's capture record
  to empty.
- **`CWF::SecurityReview::classify_dir`** (changed): the D4 authority rule behind an optional
  `preserved_run_dir`.
- **`review-report-preserve`** (changed): calls `preserve_lens`; new causes
  `source-untrusted`, `source-diverged`.
- **`security-review-classify`** (changed): passes `preserved_run_dir`.
- **Hooks**: unchanged scripts and registrations — both reach `capture_report`.
- **Docs**: `.cwf/docs/glossary.md` (preserved report, acknowledgement, and capture record —
  defined as a provenance record in the sense of the existing *writer marker* entry, and
  linked to it);
  `.cwf/docs/skills/plan-review.md` and `security-review.md` where they describe when a report
  is preserved and the cause list.

### Data Flow
1. Reviewer calls `SubagentHandback` → `pretooluse-changeset-review-capture` →
   `capture_report(agent_type, agent_id, message)`.
2. Roster gate → marker → `belongs_to_run` → report path → existing-file check: previous-round
   (mtime) → overwrite; untrusted (record read, digest absent) → tamper log, move aside;
   trusted or provenance unknown → monotonic.
3. Append capture record (digest; abort on failure) → atomic write of the report path.
4. If the message classifies `findings` → `preserve_lens` → preserved report placed in
   `<task-dir>/<family>-reviews/<phase>/<run-key>/<lens>.md` (unstaged).
5. `SubagentStop` fallback → same `capture_report`; an acknowledgement is refused as a
   non-upgrade, so the preserved copy is untouched (AC3e).
6. REDUCE: `review-report-preserve` → `preserved_run_dir` → `classify_dir` (authority rule) →
   per lens: a preserved `findings` copy → re-stage (body-compare against trusted scratch if
   present); else `preserve_lens` for `findings`/`error` → `git add` → verify.
   `security-review-classify` → same authority rule → States.

## Interface Design
### Library interfaces
- `CWF::ReportPreserve::preserved_run_dir($family, task_num => $n, phase => $p)` →
  `(\%run, undef)` / `(undef, $cause)`; `%run` = `family, task_num, task_dir, phase, rev,
  epoch, key, run_dir, over_cap`. The optional cross-checks are the helper's; the hook passes
  none. `$cause` from the helper's closed vocabulary. Never dies.
- `CWF::ReportPreserve::preserve_lens(\%run, $lens, $state, $body_octets)` →
  `('written'|'identical', $path)` / `(undef, $cause)`. Never dies.
- `CWF::ReportPreserve::compose_header(\%run, $lens, $state)` → header octets, with `State:`.
- `CWF::Common::capture_record_line($run, $phase, $lens, $octets)` → `($line)` /
  `(undef, $why)`; appended with `append_diagnostic(capture_record_path(), $line)`.
- `CWF::Common::capture_record_digests($run, $phase, $lens)` → `(\@hex)` / `(undef, $why)`;
  `(undef, …)` means provenance *unknown*, never untrusted.
- `classify_dir(..., preserved_run_dir => $dir)` — optional; absent means steps 2–4 only.

### Data Models
```
review-capture-record-<family> (scratch parent, mode 0600, append-only, reset empty per run):
  run=<run-id> phase=<[a-z-]+> reviewer=<roster lens> sha256=<64 hex>\n
preserved report header (+1 line):
  State: findings | error — this capture holds no verdict; it is NOT the reviewer's report
```

## Constraints
- Hooks stay fail-open with empty PreToolUse stdout; the roster gate stays first.
- No registration change, so no fresh-session dependency for the change itself.
- Monotonic two-write bound unchanged (the record adds no write to the report path).
- `capture_report` must not read a report into the parent's context; `preserve_lens` takes
  the body as an argument.
- Every hashed file changed or added (`ReviewCapture.pm`, `Common.pm`, `SecurityReview.pm`,
  `ArtefactHelpers.pm`, the two helpers, the new `ReportPreserve.pm`) is refreshed or
  registered in `.cwf/security/script-hashes.json` in the same commit, perms at recorded.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one writer, one record,
      one authority rule, all on the report path → preserved report path.
- [ ] **Risk**: Are there high-risk components that need isolation? No — each change fails
      closed and has existing suites around it.
- [ ] **Independence**: Can parts be worked on separately? D3 alone; D1, D2 and D4 share the
      writer and the authority rule.

0–1 signals: no decomposition.

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `89939aa7d477a74b1dba44e4aec996517f864f00`
Run key: `89939aa7d477-1790150256`

### Security Review

**State**: findings

Summary: an edited in-tree preserved copy could lower a lens's verdict if the authority rule picks it by header rather than by its own classification; an unreadable or oversized capture record (append-only with no compaction) would let a later acknowledgement or no-findings message overwrite a genuine findings report, bypassing the monotonic rule

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/design/89939aa7d477-1790150256/security.md`

### Best-Practice Review

**State**: findings

Summary: on detecting a planted report the capture hook overwrites it and logs only that tampering occurred, destroying the planted bytes' identity; record the replaced digest or keep the plant aside

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/design/89939aa7d477-1790150256/best-practice.md`

### Improvements Review

**State**: findings

Summary: the preserved-report destination is derived twice (a new marker-to-run-dir function plus a preserve function that re-forms the path from task, key and phase), so the "same source" guarantee depends on two copies staying in step; derive it once and pass the directory in

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/design/89939aa7d477-1790150256/improvements.md`

### Robustness Review

**State**: findings

Summary: treating an unrecorded digest as a plant lets a later acknowledgement overwrite a genuine report when the record append fails or the record is unreadable; the preserve step still needs scratch after a reap; the capture record grows without compaction until everything classifies error

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/design/89939aa7d477-1790150256/robustness.md`

### Misalignment Review

**State**: findings

Summary: preserved-run-dir in CWF::Common creates a Common->TaskPath->Common cycle and a second task-dir home; the over-cap reader is left out of the extraction, which breaks identical-header re-staging; the capture record re-implements append_diagnostic; the classifier's untrusted signal has no log channel and no classifier token

Report: `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/plan-reviews/design/89939aa7d477-1790150256/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Design followed. The containment mechanism was replaced twice by review, and ended as `CWF::DirWalk` (a walk from the git root, checking identity at each level). The first-second rule (`:253`) was briefly regressed in round 3 and restored in round 4.

## Lessons Learned
State how a containment rule is enforced against a concurrent same-uid swap, not only what it contains.
