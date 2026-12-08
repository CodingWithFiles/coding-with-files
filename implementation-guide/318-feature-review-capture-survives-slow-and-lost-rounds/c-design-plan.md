# review capture survives slow and lost rounds - Design
**Task**: 318 (feature)

## Task Reference
- **Tracker ID**: internal-318
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/318-review-capture-survives-slow-and-lost-rounds
- **Template Version**: 2.2
- **Review Anchor**: a0b624e62451e6a7377c25ffb201611c5475c498
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
A real reviewer's verdict is neither lost nor credited to the wrong round, however long
the reviewer runs (b- Goal). Owner decisions at plan review (2026-12-07): one task, not
subtasks; a-'s scope of eleven folded entries stands; and the informed-writer residual of
D1 is accepted and stated (Constraints).

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `RUN_MARKER_TTL` (`Common.pm`): **stays, renamed in meaning only.** It becomes the
  **join limit** (b- Terms): it bounds when a reviewer may *join* a round, never whether a
  reviewer that joined is captured. Value unchanged (7200 s). Name kept: its call sites and
  tests use it, and a rename buys nothing.
- `read_run_marker` (`Common.pm`): **changes, by one option.** It gains `path =>`, so an
  archived marker (D2) is read by the same function with every protection it applies today
  (bounded read, O_NOFOLLOW, regular file, grammar, family, future-date refusal). Its
  `ttl => 'exempt'` mode gains callers (the capture path and `run_attribution`).
- Launch ledger (`ledger_entry_text`, `read_ledger`, `read_ledger_entry`): **stays.** No new
  field: the run id is the key to the archived marker, which carries task and phase (D2).
- `_compact_ledger` (`ArtefactHelpers.pm`): **changes.** It drops by the retention bound
  (`REVIEW_RETENTION`), not by `RUN_MARKER_TTL`, never drops a line younger than retention,
  and runs under the ledger lock; a boundary that cannot take the lock skips compaction (D5).
  Deleting an unreadable ledger now logs that in-flight reviewers of earlier rounds will read
  `unledgered`. Trade-off: Correct over Efficient: a longer-lived ledger, still bounded (NFR5).
- `begin_review_run` (`ArtefactHelpers.pm`): **changes.**
  - It archives each marker by run id before writing it (D2); a failed archive fails the
    boundary.
  - It compacts the family's capture record rather than resetting it (D3), and removes run
    directories past retention (D2).
  - A failed marker write no longer unlinks the capture record. That unlink existed because
    the record had just been emptied; a compacted record is still valid and holds held
    reports' evidence (robustness, round 2).
  - It takes the locks of D5, and logs when it replaces a symlink at the marker path (FR14
    item 3).
- `CWF::ReviewCapture::belongs_to_run`: **changes, stays where it is.** It is widened from a
  boolean to the membership answer (D1), beside the fail-open reasoning that governs it; it
  has one caller, the capture path. `capture_report` **changes**: a late report is held, not
  refused (D2), and the decision and the write happen in one lock hold (D5).
- `subagentstop-changeset-review-capture`, `pretooluse-changeset-review-capture`,
  `subagentstart-changeset-review-ledger`: **stay** in behaviour. The ledger hook's append
  takes the ledger lock (D5). Its join-limit refusal stays: an expired marker is not
  ledgered, and that is logged. It is the NFR4 stale-marker control.
- `CWF::ReportPreserve` (`preserved_run_dir`, `preserve_round`): **changes.**
  `preserved_run_dir` already accepts a marker passed in; refresh passes the archived one.
  `preserve_round` gains the one permitted replacement of a round file, by the refresh (D4).
  The module also becomes the one owner of the run-directory layout and the held-report
  classifier (D2, D6).
- `review-report-preserve`: **changes.** Summary only from bytes judged this round (FR6);
  held-report notice (FR4); `--refresh` (FR3); holds its shared capture lock from classify
  until the round file is written (D5).
- `CWF::TaskState` (closure gate): **changes.**
  - `_lens_corroborated` binds a pointer to its round (FR7), behind a configurable cutover.
  - `_collect_review_states` returns the `**State**:` lines it rejected (FR11).
  - The round record grammar gains a `refreshed` field (D4).
- `security-review-classify`: **changes.** Checked stdout with its own exit status (FR10).
- Exec skills' classify step and `.cwf/docs/skills/security-review.md`: **change** (FR10,
  FR13, refresh route).
- `.cwf/docs/conventions/tmp-paths.md`: **changes** (FR12).
- Tests under `t/` and `.cwf/security/script-hashes.json`: **change** with the code.
- Added, not named by a-:
  - `CWF::SecurityReview`: `run_attribution` reads the marker TTL-exempt (NFR3).
    `classify_dir`'s existing `copy` field (`[path, octets]`, today filled only for a
    preserved source) is filled for scratch-sourced lenses too, so the summary comes from
    the octets judged (FR6); no parallel field.
  - `cwf-checkpoint-commit`: prints the FR4 and FR11 notices.
  - `CWF::TaskStack::with_lock`: its lock steps move into a shared primitive and it
    delegates to it (D5).
  - `CWF::TaskState` cutover helpers (`_configured_cutover`, `_preserve_cutover`,
    `_reset_cutover_cache`, `preserve_cutover_unconfigured`) and `cwf-manage validate`'s
    cutover note: take the config key as a parameter, so the FR7 key reuses them (D7).
  - `.cwf/docs/glossary.md`: run marker, launch ledger and capture record entries amended;
    join limit, late report, held report and refresh added (D9).
  - `append_diagnostic`: FR14 item 5, fixed or shown fixed.
  
  Each **changes**, for the FR named.

No security control goes. The age bound moves from capture to launch: the Task 273 case (a
reviewer launched under an abandoned marker) is still refused at the ledger hook, and an
unledgered reviewer still meets the age bound at capture (D1). The capture record stops
being reset but keeps its per-run keying, which is what its check relies on (D3). What does
change, the trust placed in a ledger line past the join limit, is stated with its residual
under Constraints and was accepted by the owner (2026-12-07).

### Architecture Choice
- **Decision**: **Membership by launch record; age only at the door.**
  - A reviewer belongs to the run its ledger entry names.
  - Age decides only whether it may join: the join limit, applied at launch.
  - Whether its run is still **open** is decided by two facts that are not age: the family's
    current marker still names that run, and that run's round file does not yet exist.
  - A report from a run that is not open is a **late report**. It is held beside its run's
    archived marker and provenance-recorded like any capture. Only an explicit, checked
    refresh of that round takes it in.
- **Rationale**: the ledger already records, at launch, the one fact that tells a straggler
  from a stale-marker capture; Task 273 built it for that. Using it for slowness too adds
  no second notion of membership (NFR3). Holding rather than refusing keeps the verdict
  (Goal); holding rather than recording keeps every committed record, gate and anchor
  exactly what it was (FR2, security's round-1 position in b-).
- **Trade-offs**: Correct over Simple, large: three membership answers (current, late,
  unledgered) where there were two, and a directory per run for its archived marker and
  held reports. Simple
  over Efficient, small: two lock files, one directory per run, and a 72-hour retention
  instead of a 2-hour one.
- **Rejected**:
  - (a) *Raise the TTL* (e.g. to 24 h): moves the cliff, re-opens a wider stale window, and
    leaves FR2 and FR5–FR11 untouched.
  - (b) *Refresh the marker on each hand-back (keepalive)*: the marker is the thing being
    trusted; letting the capture path extend it lets a reviewer keep its own round alive.
  - (c) *Record a late report straight into its round*: changes a committed record with no
    one deciding to; b- FR2 forbids it.
  - (d) *A `task=` field in the ledger* to find the held store: the archived marker, keyed by
    run id, already carries task and phase, so the ledger format and its parse stay as they
    are (improvements, round 1).

### Technology Stack
- **Language**: Perl 5, core modules only (`Fcntl` `flock` for locks), `use utf8;`.
- **Storage**: files in the CwF scratch tree and the task tree. No new tool or dependency.
  - Scratch parent: the marker, the ledger, the capture records, the lock files, and one
    directory per run holding its archived marker and any held reports.
  - Task tree: preserved reports, round files and phase files.

## System Design
### Component Overview
- **D1 — Membership (`CWF::ReviewCapture::belongs_to_run`, widened)**: the one answer to
  "which run does this reviewer belong to, and is that run open?". Inputs: family, the
  marker read TTL-exempt, `agent_id`, now. Output one of:
  - `current`: the ledger names the family's current run, and that run's round file does
    not exist. No age test. A task directory that cannot be resolved from the hook falls to
    `current`, logged, which is today's behaviour.
  - `late` + archived marker: the ledger names another run, or the current run's round file
    exists.
  - `unledgered`: no entry, or the ledger cannot be read (today's fail-open), and the
    current marker is within the join limit. The round-file test applies here too: if the
    current run's round file exists, the answer is `late` against the current run
    (robustness, round 2).
  - A refusal with a token, logged:
    - `expired`: unledgered and past the join limit, Task 273's case;
    - `late-unplaceable`: a late report whose archived marker is missing or fails its checks;
    - every existing marker refusal (`malformed`, `legacy`, future-dated, …).
  
  `run_attribution` (classify) and `preserved_run_dir` read the same marker TTL-exempt, and
  compaction uses the same retention constant, so every component reaches the same answer
  from one marker, ledger and clock (NFR3).
- **D2 — One directory per run: archive and held store** (improvements, round 2):
  - **Layout**: `<scratch parent>/review-runs/<run-id>/` holds `marker` (the archived marker)
    and any held reports, `<lens>-review-output-<phase>.out`. A held report's path is the
    ledger's grammar-checked run id plus the lens and the archived marker's phase, so no
    directory is built from a field read back out of a file other than the marker (NFR4).
  - **Archive**: `begin_review_run` writes the run's directory and `marker` before writing
    the live marker. A failed archive fails the boundary, as a bad marker text does today.
  - **Archive read**: through `read_run_marker(path => …, ttl => 'exempt')`, plus one added
    check: the run id inside must equal the directory name.
  - **Held writes**: they go through the existing monotonic gate and the capture-record
    append, unchanged, against the held path. They never touch the round's scratch slot or
    the task tree, so no `findings` copy is placed at capture.
  - **Retention**: the boundary removes run directories older than `REVIEW_RETENTION`,
    logging each held report removed. A run directory's age is its run id's epoch, never an
    mtime: the same clock as the ledger and the capture-record lines (D3), so a report held
    late in its run cannot outlive its record line (robustness, round 3). This is a deliberate exception to Task 277's
    no-reaper posture (`begin_review_run`'s header), whose comment changes with it. A held
    report and its capture-record line expire together, so neither outlives the other
    (D3).
  - **Path discipline** (security, round 1; misalignment, rounds 2–3):
    - every write, read, listing and delete in `review-runs/` goes through
      `CWF::DirWalk::in_dir(<scratch parent>, "review-runs/<run-id>", $code, create => …)`.
      Its anchor is the scratch parent `_scratch_levels` has already checked. It walks one
      real directory at a time, creates missing levels 0700, compares dev:ino, and runs
      `$code` with the cwd inside, the walk the unsandboxed capture hook already uses for
      preserved reports. No hand-rolled lstat step; the task leaf is not involved.
    - inside `$code`, files are written, opened and unlinked by bare name, never recursively;
    - every component passes its grammar first: run id `$RUN_ID_RE`, lens the closed roster,
      phase from the validated marker.
    - a non-directory at `review-runs/` or `review-runs/<run-id>/` is replaced by the run
      boundary through the guarded unlink path and logged, as D5 does for lock files, so one
      planted entry cannot halt every round (robustness, round 3).
  - **One owner** (best-practice, improvements, misalignment, round 3): `CWF::ReportPreserve`
    owns the run-directory layout, as it already owns the preserved-report layout ("the one
    derivation of a review round's preserved-report directory"). It provides:
    - the path, the walk, the archive write and the archived-marker read with its run-id
      check;
    - the held write, the listing, removal by name and the retention sweep;
    - `held_reports` and its classifier (D6).
    
    `ArtefactHelpers`, `ReviewCapture`, `review-report-preserve` and `cwf-checkpoint-commit`
    call it. `ReviewCapture` and `review-report-preserve` already import it; the other two
    load it with `require`, as `ReportPreserve` itself loads `TaskState`.
  - **Finding held reports**: `held_reports` lists `review-runs/`, reads each run's marker,
    and keeps those of the task and phase. That is at most about 45 runs within retention.
- **D3 — Capture record, compacted not reset**: one file per family, as today. Lines are
  keyed by run id, as today, so a line can admit bytes only for its own run.
  - The run boundary drops lines older than `REVIEW_RETENTION`, under the exclusive capture
    lock, and never a younger line.
  - It no longer empties the file, so a held report's line survives later boundaries (FR2).
  - Held reports are removed by the same retention, so a report and its line go together:
    eviction cannot make a held report read as untrusted (robustness, round 1). Nothing
    else removes the record: a failed marker write leaves it in place (Existing code).
  - A file that is absent is created empty, as today.
- **D4 — Refresh (`review-report-preserve --refresh`)**: the existing same-run re-run, pointed
  at archived runs instead of the current marker. Steps:
  1. Enumerate the phase's held reports (`held_reports`). None: exit 0, `nothing held`.
  2. Read the phase's latest round (`previous_round`) and the phase file's `Run key:`.
     Refuse `refresh-finished` if the phase is Finished.
  3. Each held report whose run is older than the latest round: refuse it
     `refresh-superseded`, naming it, and leave it held. One whose run is newer than the
     latest recorded round (held on a lock timeout before its round was recorded): refuse
     it `refresh-not-recorded`, naming the next step, which is to run the record step first
     (robustness, round 3).
  4. For the latest round's held reports:
     - `classify_dir` that round's held directory with the archived run, so dating and the
       capture-record check are the ordinary ones;
     - for each lens the round file records `capture-absent` that holds an admitted report:
       `preserve_lens`, stage, then rewrite the round file and the `## Review:` block for
       that lens only.
  
  Rules:
  - The refresh holds its family's capture lock exclusive from the enumeration to the last
    held-file removal; on timeout it refuses `capture-busy` (robustness, round 2).
  - A held report whose lens already has a verdict is refused `refresh-has-verdict`, named,
    and stays held. An unadmitted held report is refused `source-untrusted`, logged, and
    stays held.
  - The round file's only permitted replacement is this one:
    - every lens state is unchanged, except `capture-absent` → a verdict;
    - a `refreshed: <lens>[,<lens>…]` field is added;
    - the replacement is checked by a TaskState function beside the round parser;
    - the file on disk must be byte-equal to the record that was read.
  - Taken-in held files are removed and logged.
  - Exit status: 0 when something was taken in and nothing was refused; 3 when anything was
    refused. Every refusal leaves the report held and names it (FR3).
- **D5 — Locks**: one shared primitive, extracted from `CWF::TaskStack::with_lock`.
  - **Primitive**: it takes a path, a mode (shared or exclusive) and a bound, and returns
    `locked`, `timeout` or `unlockable` rather than dying. It opens with the flags of the
    code it is extracted from, `O_RDWR|O_CREAT|O_NOFOLLOW|O_NONBLOCK`, 0600, in both modes,
    so a FIFO at the lock path cannot hang the open (security note, round 3). It then checks
    for a regular file and polls `LOCK_NB`. `unlockable` (a symlink, FIFO or other
    non-regular file at the lock path) is logged with the path. The run boundary replaces
    such a file through the guarded unlink path, as `_compact_ledger` does for an unreadable
    ledger, and logs it (robustness, round 2).
  - **Home**: `CWF::IO`, the module the Perl I/O convention routes through. It is exempt from
    the io-boundary row as a whole, so no `%IO_BYTES_EXEMPT` entry is added. `TaskStack`'s
    `with_lock` entry is removed, and that exemption comment is rewritten: it says CWF::IO
    does not hold locks, which stops being true (misalignment, round 2).
  - **Task stack**: `TaskStack::with_lock` becomes a thin wrapper keeping its exclusive,
    die-on-timeout contract. `cwf-manage`'s `acquire_update_lock` is left alone, out of
    scope.
  - **Two lock files** in the scratch parent:
    - `review-ledger.lock`: the ledger hook's append takes it shared, bound 2 s; compaction
      takes it exclusive, bound 5 s.
    - `review-capture-<family>.lock`: a capture takes it exclusive, bound 2 s, for the
      membership decision (including the round-file test) and the write together. The
      record step takes it shared, bound 10 s, from its classify until the round file is
      written. Capture-record compaction takes it exclusive.
  - **On timeout or `unlockable`**:
    - A capture still runs `belongs_to_run`, unlocked; only the round-file test needed the
      lock. Every refusal stays a refusal and is logged. A `current` or `unledgered` answer
      holds the report as late under the run it names, instead of writing the scratch slot;
      `late` holds it as always. A held report can never corrupt a record, and the refresh
      takes it in if the lens was recorded `capture-absent`. The hook stays fail-open
      (NFR4; security, round 2).
    - The ledger hook appends unlocked and logs that the entry may be lost (FR5).
    - A run boundary skips compaction and logs it; it never rewrites unlocked.
    - The record step refuses `capture-busy`, writing nothing; re-run.
  - **Why the single hold** (robustness, round 1): with the capture's decision and write in
    one hold, and the record step's read and round-file write in one hold, a capture either
    lands before the record (and is classified) or sees the round file and is held. FR9's
    in-progress capture cannot be lost between them.
- **D6 — Record-step fixes (`review-report-preserve`, normal run)**:
  - **Summaries (FR6)**: a lens's summary comes only from the octets `classify_dir` judged
    for it this round (returned in its result), and never for `capture-absent`.
  - **Notice (FR4)**: after recording, one line per held report for this task and phase,
    printing only grammar-checked fields (lens, run key, held path). There are two classes,
    told apart by the same checks the refresh makes:
    - one the refresh can take in: `held: <lens> (round <run-key>) — not recorded; take it
      in with review-report-preserve … --refresh` (the full command, short enough not to
      wrap);
    - one it cannot (superseded round, Finished phase, lens already has a verdict):
      `held: <lens> (round <run-key>) — not recorded (<cause>); read it at <path>; it is
      removed at retention`.
    
    One classifier decides each held report's cause (`takeable`, `superseded`,
    `not-recorded`, `finished`, `has-verdict`). It lives in `CWF::ReportPreserve`, which can
    reach TaskState's round and status checks; `CWF::Common` cannot without a module cycle.
    D4's refusals, this notice and `cwf-checkpoint-commit` all read that one cause, and one
    formatter keyed on it produces every `held:` line. So the notice cannot call a report
    takeable that the refresh would refuse (best-practice, robustness, round 2;
    improvements, misalignment, round 3). It is
    scoped to the phase, as FR4 says. A report held for an already-Finished phase is listed
    in D9 rather than widening that scope.
- **D7 — Closure gate (`CWF::TaskState`)**:
  - **FR7**: `_collect_review_states` also returns the record's `Run key:`.
    `_lens_corroborated` requires a post-cutover pointer's key segment to equal it, using
    the `$REPORT_TAIL_RE` match `_round_agrees` already makes. The cutover reuses the
    preserve cutover's mechanism whole (misalignment, round 2):
    - a new key, `workflow.closure.round-binding-cutover-task`, default 318;
    - the existing cutover helpers, given the key as a parameter rather than copied;
    - `cwf-manage validate`'s "gate is OFF for tasks numbered below N" note, extended to
      this key;
    - the key documented beside `preserve-cutover-task` in `security-review.md`.
    
    A project below its cutover keeps today's check and is told so by validate. The closure
    verdicts of Tasks 310–317 cannot change (NFR5).
  - **FR11**: `_collect_review_states` returns each line it saw starting `**State**`
    (case-insensitive) inside a lens section that `$STATE_LINE_RE` does not match, or whose
    token is not in `@ROUND_LENS_STATES`. The report and the gate therefore come from one
    parser pass and cannot disagree. `cwf-checkpoint-commit` prints each as a warning
    `state line not read: <file>:<line> (malformed|unknown-token) — …`, naming the next step
    and never echoing the line's text. It is a report, not a refusal: the gate already reads
    such a lens as unreviewed (the safe direction), and a refusal would leave a
    helper-written block with no route to closure but a new round.
- **D8 — Classify output (FR10)**: `security-review-classify` writes each line through
  `CWF::IO::print_bytes`, which reports a failed write or flush. Any failure, or a failed
  close of STDOUT at exit, exits **3** (`output-incomplete`). The stderr line says the
  verdict lines were cut short, names the directory, and tells the reader to re-run. 0 and 1
  keep their meanings. The exec skills' classify step names exit 3: record nothing, re-run
  the classify.
- **D9 — Docs (FR12, FR13)**:
  - **`tmp-paths.md`**: its exception list gains the run marker, the ledger, the capture
    records, the two lock files and `review-runs/`, each with its forcing constraint.
  - **`security-review.md`**: gains "When a reviewer's report is discarded", listing every
    path that drops a real report, with its reason:
    - unledgered past the join limit;
    - captured unledgered into the current round after the ledger was lost;
    - `late-unplaceable`;
    - monotonic refusal;
    - provenance move-aside;
    - unencodable message;
    - held removal at retention;
    - held for a superseded round, a Finished phase or a lens with a verdict, and removed at
      retention without being recorded;
    - every capture held, because a lock file is `unlockable`, until the boundary replaces it;
    - task directory unresolvable at capture, so a report arriving after the round was
      recorded is captured into the slot (logged) and overwritten by the next round;
    - scratch cleared by a reboot or tmp cleaning, unlogged;
    - and any others d- finds.
    
    Its wording no longer calls a verdict-losing path "fail-open".
  - **`glossary.md`**: run marker (its lifetime is the join limit), launch ledger (a
    mismatch is held, not refused) and capture record (compacted, not reset) amended; join
    limit, late report, held report and refresh added.
- **D10 — Capture hardening (FR14)**: d- confirms each item against the code; one found to
  need more than this is carried to a new entry with its reason.
  - Item 1: shown fixed (`read_text`'s bounded reader).
  - Item 2: shown fixed (`_scratch_levels` lstat-checks base and parent before the marker
    read).
  - Item 3: fixed (`begin_review_run` logs a symlink it replaces).
  - Item 4: a test for item 3.
  - Item 5: `append_diagnostic` neutralises interior newlines (fixed or shown fixed).
  - Item 6: `write_bytes`'s directory creation checked and commented (fixed or shown fixed);
    D2's new levels do not rely on it.
- **FR8**: no design change expected: v2.2's helper-written `Summary:` line and the
  producer's carry-forward should already meet it. d- writes the end-to-end pinning test
  first; a gap it finds is fixed in the carrier, with the free-text rule unchanged.

### Data Flow
1. **Launch**: SubagentStart → ledger hook reads the marker (join limit applies) → appends
   `agent_id=… run=…` under the shared ledger lock.
2. **Hand-back**: PreToolUse (or the SubagentStop fallback) → `capture_report` → exclusive
   capture lock → `belongs_to_run`:
   - `current`/`unledgered` → today's capture into the scratch slot (+ `findings` copy);
   - `late`, or a lock timeout with a non-refusal answer → the run's directory, record line
     first;
   - refusal → logged, nothing written.
3. **Record step**: `review-report-preserve` → shared capture lock → classify → preserve,
   round file → lock released → `## Review:` block (summaries from judged octets) →
   held-report notice.
4. **Next run boundary**: `begin_review_run`:
   - compact the ledger (exclusive ledger lock) and the capture record (exclusive capture
     lock) by retention;
   - remove run directories past retention, logging each held report removed;
   - archive the new marker in its run directory, then write the live marker.
   
   The other family's ledger entries and every younger held report are untouched.
5. **Refresh** (the author's choice, prompted by the notice): `review-report-preserve
   --refresh` → exclusive capture lock → per held report: superseded, Finished or
   lens-has-verdict (refused, named) or latest round → provenance →
   preserve, stage, round file replaced, block updated → held file removed.
6. **Checkpoint**: `cwf-checkpoint-commit` → FR11 warnings and held-report notice → closure
   gate (FR7 binding) → commit.

## Interface Design
### Commands and functions
- `review-report-preserve … --refresh`: same required options as today. New causes:
  `refresh-superseded`, `refresh-not-recorded`, `refresh-finished`, `refresh-has-verdict`,
  `capture-busy`;
  `source-untrusted` as today. An ordinary run gains the `capture-busy` cause and the
  `held:` notice lines.
- `security-review-classify`: new exit 3 `output-incomplete`.
- `cwf-checkpoint-commit`: new stderr warnings: `state line not read: …` and the D6 `held:`
  lines from the shared formatter. No new refusal.
- **Every new refusal or notice line (NFR2)** names:
  - the file or report concerned;
  - the round (run key);
  - the next step, in plain words.
  
  A token, where there is one, is a prefix to that line, never the whole message. Only
  grammar-checked fields are interpolated, never model-written text.
- `CWF::ReviewCapture::belongs_to_run(...)` → `($kind, \%marker)` / `(undef, $token)`.
- `CWF::ReportPreserve::held_reports($task, phase => …)` →
  `[{run, key, lens, path, cause}]`, the one `held:` line formatter keyed on `cause`, and
  the run-directory operations of D2.
- The lock primitive in `CWF::IO` (name settled in d-) →
  `('locked' | 'timeout' | 'unlockable', @code_result)`.

### Data Models
- Ledger line: unchanged (`agent_id=<id> run=<run-id>`).
- Capture-record line: unchanged (`run=… phase=… reviewer=… sha256=…`).
- Run directory: `<scratch parent>/review-runs/<run-id>/`, mode 0700, holding:
  - `marker`: the marker's text, byte for byte;
  - held reports: the reviewer's message octets, at `<lens>-review-output-<phase>.out`,
    mode 0600.
- Round file: gains an optional `refreshed: <lens>[,<lens>]` field. Its absence is today's
  record; its presence is valid only with every listed lens holding a verdict.
- Constants:
  - `RUN_MARKER_TTL`: the join limit, 7200 s.
  - `REVIEW_RETENTION`: 259200 s. Assumption: the longest realistic gap between a round
    and its refresh is a weekend away from a session. Longer than that, the session that
    launched the reviewer is gone, and a new round is the cheaper recovery.
  - `$RECORD_MAX_BYTES`: raised from 64 KiB to 256 KiB. The worst case within retention is
    about 15 rounds a day × 6 lenses × 2 capture lines × 3 days ≈ 540 lines of at most ~140
    bytes, about 76 KiB. 256 KiB gives over 3× that.
    - Over the bound, the reader refuses `oversize`, as today: the ledger fails open, and the
      record reads as provenance unknown.
    - Compaction never drops a line younger than retention to stay under it; the boundary
      logs the size instead.

## Constraints
- **Security signals**: surfaced, never smoothed.
  - Every refusal logged today stays logged.
  - The capture hook stays fail-open.
  - Capture paths stay derived from the marker and payload; the ledger is not a path input.
- **Threat boundary, with the one change stated** (owner decision, 2026-12-07):
  - The scratch files detect an uninformed writer. An informed same-uid writer can forge the
    marker and a report today, and can forge an archived marker, a ledger line and a
    capture-record line together under this design. Not defended, as now.
  - **The change**: a ledger line now admits a report past the join limit (D1 `current`,
    `late`). A planted line works only for a reviewer that was never ledgered. A line for a
    ledgered reviewer duplicates its id, makes the ledger `malformed`, and falls back to
    today's age check.
  - It also needs that reviewer's harness-assigned `agent_id`, which an uninformed writer
    cannot know. So it is reachable only by an informed writer.
  - b- NFR4's last bullet ("one planted line … cannot get a report attributed that is
    refused today") holds for uninformed writers, and is read that way by the owner's
    decision.
- **Closure verdicts of committed phases unchanged**: FR7's binding is behind its cutover,
  and FR11 is a warning.
- Hash-tracked files refresh their sha256 in the same commit. Perl core only; `use utf8;`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes (membership, attribution,
  record completeness).
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Partly: D6–D10 are independent
  of D1–D5.

Two signals; the owner decided on 2026-12-07 to keep one task.

## Validation
- [ ] Design review completed
- [ ] Every FR and NFR in b- is met by a decision above:

  | Requirement | Decision |
  |---|---|
  | FR1 | D1 |
  | FR2 | D2, D3 |
  | FR3 | D4 |
  | FR4 | D6, D7 |
  | FR5 | D5 |
  | FR6 | D6 |
  | FR7 | D7 |
  | FR8 | pinned by a test |
  | FR9 | D5 |
  | FR10 | D8 |
  | FR11 | D7 |
  | FR12, FR13 | D9 |
  | FR14 | D10 |
  | FR15 | retirement at close |
  | NFR1 | record bound |
  | NFR2 | Interface Design |
  | NFR3 | D1 |
  | NFR4 | D1, D2, D5, Constraints |
  | NFR5 | D2, D3, D7 |
- [ ] Integration points verified against the code in d-

## Review: design

Run key: `89c75f0806a6-1796639754`

### Improvements Review

**State**: findings

Summary: the check deciding whether a held late report can be taken in is needed by the refresh, the record-step notice and the checkpoint commit, but the design gives it no shared home and puts the listing in a module that cannot see round or phase state, inviting two or three copies that can disagree

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/design/89c75f0806a6-1796639754/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new safe walk into the per-run held-report folders re-implements the existing directory-walk helper, which already creates, checks and enters each level and is what other unsandboxed writers use; the held-report finder and notice formatter are put in the shared base module, which cannot call the task-state checks they need without a module cycle

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/design/89c75f0806a6-1796639754/misalignment.md`

### Robustness Review

**State**: findings

Summary: run-folder expiry may use a different clock from the capture record so a held report can outlive its record line and read as tampered; one planted file at the run-folder path halts every review round with no repair route; a refresh before the record step calls a still-open held report superseded; the discard list omits the unresolvable-task-folder fallback

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/design/89c75f0806a6-1796639754/robustness.md`

### Security Review

**State**: no findings

Summary: lock-timeout captures now go through the same membership check, the refresh keeps capture provenance and fills only lenses no hook captured, and the per-run archive and held-report directories are permission- and link-checked with every path part grammar-checked

### Privacy Review

**State**: no findings

Summary: the design plan and its changeset name no people, hosts, accounts, private services or internal URLs, and hold no output copied from a local tool

### Best-Practice Review

**State**: findings

Summary: the new per-run folder holding archived markers and late reviewer reports is created, written, listed and deleted by four different modules with no one module owning its layout and safety checks, so each may grow its own copy of the path and symlink checks

Report: `implementation-guide/318-feature-review-capture-survives-slow-and-lost-rounds/plan-reviews/design/89c75f0806a6-1796639754/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed: run-bound capture by launch ledger, held reports and refresh.

## Lessons Learned
None.
