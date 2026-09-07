# Give the run marker identity and a lifetime - Design
**Task**: 273 (bugfix)

## Task Reference
- **Task ID**: internal-273
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/273-give-the-run-marker-identity-and-a-lifetime
- **Template Version**: 2.1
- **Review Anchor**: 7131790f2aaf63cc4b46542c0ac5ccf9925c57ba
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Decide how the run marker carries identity and a lifetime, where that contract
lives, and how a captured report is attributed to the run that asked for it.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## The correction this round made, stated before the decisions it changed

The first draft of this design put attribution in a marker nonce alone. The
improvements reviewer showed that does **not** close the case the task exists to
close, and the demonstration is worth restating rather than citing, because every
decision below is shaped by it:

> In the Task 239 scenario a reviewer from run N stops *during* run N+1. Nothing in
> the `SubagentStop` payload names the run that launched it, and FR2 forbids taking
> one from the reviewer's text. So the hook reads whatever marker is current, gets
> N+1, and stamps the stale report with it. The stamp agrees with the marker, the
> report is counted, and — because it lands first — the monotonic gate then refuses
> the genuine N+1 reviewer's report as a non-upgrade.

A marker nonce therefore catches sweep-survivors and rotated or stale markers, and
is blind to the straggler. **Owner decision** (taken this round, on that evidence):
add a launch ledger so the straggler is detectable — D8. The nonce is kept; it is
what the ledger records *against*.

**And the write door does not "check" anything** — it stamps. The earlier
"attribution at both doors" framing is withdrawn: enforcement is at the stop
(against the ledger, D8) and at the read (against the marker, D4).

## Key Decisions

### D1 — The marker *contract* is one family table in `CWF::Common`; the *writing* stays with the helpers
- **Decision**: `CWF::Common` gains a private `%RUN_MARKER` family table (one row per
  family: marker basename, admitted phase set), `use constant RUN_MARKER_TTL`, and:
  `run_marker_path($family)`, `run_marker_family_for_phase($phase)`,
  `run_marker_text($task, $phase, $run_id)` (the serialiser),
  `parse_run_marker($text)` (the parser), `read_run_marker($family)`,
  `mint_run_id()`, `review_sidecar_path($dir, $reviewer, $phase)`.
  The two run boundaries keep calling `atomic_write_text` themselves.
- **Why the write stays out**: `CWF::Common` is core-only and depends on no CWF
  module; `atomic_write_text` lives in `CWF::ArtefactHelpers`, which pulls
  `Digest::SHA`, `JSON::PP` and `File::Temp`. Importing it into `Common` would load
  all three into every `Common` consumer — including two hooks that run on every
  subagent stop — and re-implementing same-dir-temp + rename inside `Common` is the
  parallel-implementation case `.cwf/docs/dead-code-audit.md` names. Serialiser in
  `Common`, writer at the call site: the grammar still has exactly one home, and the
  layering is unchanged.
- **`atomic_write_text` already delivers the whole-or-absent property** and is
  reused rather than restated: `.cwf/lib/CWF/ArtefactHelpers.pm:167-186` writes,
  **checks `close`**, chmods, then renames, unlinking the temp on any failure. That
  was read, not assumed. Nothing in this task re-implements it.
- **`run_marker_family_for_phase` is load-bearing**: it lets
  `security-review-classify` derive the family from the `--phase` it already holds,
  so read-time attribution costs no new agent-facing argument.
- **Invariant recorded at the table**: the two families' admitted phase sets are
  **pairwise disjoint**. `run_marker_family_for_phase` is a total function only
  because they are, and AC5's disjointness is asserted at the report-path level, not
  here. A phase added to both families would silently pick one — the D5 collision,
  re-entering through the resolver. A test asserts the disjointness directly.
- **Uniform failure shape across all new subs** — `($result, undef)` on success,
  `(undef, $reason)` on failure, reason always in slot 2, `$result` a hashref where
  more than one value is returned. `read_run_marker` therefore returns
  `({task, phase, run}, undef)`, **not** `($task, $phase, $run)`: with the tuple
  form, slot 2 holds a phase on success and a reason token on failure, the
  two-element failure list is *true* in list context, and in scalar context success
  and failure both yield a non-empty string. One shape, one slot to test.
- **`Common.pm` citation form**: `.cwf/lib/CWF/Common.pm:565`, repo-relative per
  `docs/conventions/cross-doc-references.md`.

### D2 — The identity is a distinct token, not the plan-review `run key`
- **Decision**: the marker carries `run=<epoch>-<pid>-<8 hex>`, minted at the run
  boundary by `mint_run_id()`. It is **not** the `run key` of
  `.cwf/docs/glossary.md`.
- **Rationale**: they name different things at different times. The run key names a
  *review round's preserved artefact directory*, is produced at plan-review step 0e
  after the marker is already written at 0b, and its ordinal is only settled at
  preservation. The marker names a *capture window* and must exist before any
  reviewer starts. Deriving one from the other forces 0e's hash to be computed at 0b,
  over a plan file the author still edits in between — the "one identifier with two
  derivation points" failure `plan-review.md` already warns about. The changeset
  family has no run key at all.
- **One construction, no fallback branch**: `<epoch seconds>-<pid>-<8 lowercase hex
  from `rand`>`, core-only. The `/dev/urandom`-with-fallback of the first draft is
  dropped: NFR4 says the identity is an anti-confusion token and explicitly not a
  secret, the marker is 0600 under the same uid so anyone who could exploit
  predictability can simply read it, and the fallback was an untestable branch on a
  fail-closed path.
- **`started=` is deleted.** The first draft carried both `run=<epoch>-…` and
  `started=<epoch>` — the same number, written by the same call, with no stated rule
  for disagreement, in a file the threat model assumes an adversary can append to.
  The TTL is computed from the run id's leading field. This is the R3 reading, and
  the coupling it creates (a change to the id format re-derives expiry) is cheap
  because both live in one table in one file.
- **Charset**: `\A[0-9]+-[0-9]+-[0-9a-f]{8}\z` under `/aa`.

### D3 — Lifetime is derived from the run id, compared to the reader's clock
- **Decision**: `expired` when `now - <epoch field of run> > RUN_MARKER_TTL`, and
  also when that field is unparseable or greater than `now` (clock step, foreign
  clock, planted value). `mtime` was rejected: any same-uid process can set it with
  `utime`, and it does not travel with the atomic rename.
- **The bound**: `use constant RUN_MARKER_TTL => 7200` (2 hours) — a **constant, not
  an `our` variable**. D3 argues the bound is deliberately not configurable, and an
  exported package variable is an in-process knob: anything loaded into the same
  interpreter could set it huge (expiry disabled) or zero (every capture becomes the
  fail-open no-op this design names as the failure direction). A constant makes
  "not configurable" a property rather than a convention.
- **The invariant, stated over the right interval**: the TTL must exceed the
  worst-case **run boundary → last capture** window — *not* the MAP's wall time.
  That window is strictly larger: for the plan family the marker is written at step
  0b and the MAP launches later, and either family can sit behind an owner decision,
  a re-emit round trip, or a context compaction. Datum: this task's own
  requirements MAP ran ~180 s of reviewer wall time, and its design round crossed
  an owner decision. 7200 s covers both with wide margin. Anyone re-deriving the
  constant measures *that* window, or they will set it below the real one and
  reinstate the evidence-free round.
- **Expiry is recoverable and visible**: an expired round yields `missing:` lines
  plus `expired` diagnostics, and the maintainer re-runs the run boundary. It is
  never a silent state.

### D4 — Read-time attribution, scoped to the run it is actually about
- **Decision**: the capture hook writes a **sidecar** beside each report —
  `review_sidecar_path()` → `<reviewer>-review-output-<phase>.run`, mode 0600,
  containing the run id and nothing else. `security-review-classify` reads the
  marker (family from `--phase`, D1) and classifies a report only if its sidecar
  agrees.
- **The sidecar filename gets one authority**, `review_sidecar_path` in
  `CWF::Common`, beside `review_report_path` and with the same reviewer-roster and
  phase validation. The first draft would have had the `.run` shape spelled
  independently at four sites (hook, two sweeps, classifier) while arguing against
  filename-carried identity precisely because a second shape has many spellings.
- **Attribution applies only when the marker is about this classification**: the
  marker's `task` and `phase` must match the ones being classified. A marker naming
  another task, another phase, an unmapped `--phase`, an unreadable marker, or an
  expired one all yield **attribution unavailable** — verdicts printed as today,
  plus a stated line — never a blanket `foreign-run`. `security-review-classify`
  was a pure function of its `--dir`; after this it also depends on one global
  marker, so re-running it after another task's run boundary, or after the TTL, must
  degrade rather than delete a good round's evidence.
  Each of those five conditions gets its own diagnostic text; they are not one token.
- **The residual is deliberate**: marker-unreadable falls open. Discarding every
  report instead would let an adversary who can only *delete* the marker destroy a
  whole round's evidence. Stated, not smoothed.
- **A missing sidecar is `unattributed`, not `foreign-run`.** This is the migration
  rule and it is load-bearing: hooks load at session start, so the first round after
  this lands runs the **old** hook (report, no sidecar) against the **new**
  classifier. Treating "no sidecar" as foreign would report every reviewer in a real
  round as producing nothing — the evidence-free shape this task exists to remove,
  reintroduced by its own fix. Only a sidecar that *names another run* is
  `foreign-run`. An **unreadable** sidecar is distinct from an absent one, per FR6's
  own refusal to conflate "cannot tell" with "absent".
- **The sidecar read is validated like every other untrusted read**: `O_NOFOLLOW`; a
  symlinked, non-regular (a fifo at that path would block the reconcile
  indefinitely — the one non-fail-soft failure here), over-a-small-byte-cap, or
  charset-invalid sidecar is refused by rule with its own reason, never compared as
  arbitrary bytes.
- **Rejected carriers**: the report filename (spelled in `CWF::Common`, two sweeps,
  the classifier twice, the hook header, four `.cwf/docs` files and two shipped
  `SKILL.md` files outside every hash-derived corpus check); an in-report header
  line (the preserved-report contract is verbatim bytes); a run-scoped subdirectory
  (changes what `<scratch>` denotes for the agent-facing `--dir`).
- **The sweeps extend to sidecars**: `\A[a-z-]+-review-output-\Q$phase\E\.(?:out|run)\z`,
  derived through `review_sidecar_path`'s shape rather than re-spelled.

### D5 — Which side of the phase-set divergence moves
- **Decision**: the reader's per-family sets are authoritative and stay narrow. The
  changeset helper keeps its ten-value `%WF_STEP` CLI allowlist (it names the
  changeset output file; `t/security-review-changeset.t` covers
  `--wf-step=design-plan`). The marker-writing step writes a marker only when the
  step is in the changeset family's admitted set; otherwise it writes none, emits one
  diagnostic, and **continues** — a non-run-boundary invocation is not a
  run-boundary failure and must not take the fail-closed `exit 1` path.
- **A non-run-boundary invocation leaves any previous marker in place** — it neither
  writes nor removes one. Stated because it is a choice: removing it would let an
  unrelated invocation silently disarm a live capture window, which is worse than
  the stale-marker case D3's TTL already bounds.
- **Rationale**: both families write into one scratch directory through one
  `review_report_path` shape, so widening the reader would let a changeset marker at
  phase `implementation` and a plan marker at phase `implementation` form the same
  report filename. Narrowing `%WF_STEP` instead breaks a tested contract.

### D6 — The parent-level symlink re-check is shared with `scratch_dir`, not copied
- **Decision**: factor `scratch_dir`'s base-then-parent mkdir/lstat/`-d` triad into
  one private sub taking a "create" flag; `scratch_dir` calls it with creation on,
  the new read path with creation off. **Not** a second copy — the *order* of that
  triad is load-bearing (Task 229) and two copies are two things to drift.
- **Kept private**: its only caller is `read_run_marker`, in the same module. It is
  tested through `read_run_marker`'s `symlink_parent` token, which the refusal-token
  list already requires a case for. An exported name is a name every future reader of
  `CWF::Common` must place.
- **Rationale**: `O_NOFOLLOW` guards the final component only, and the hook composes
  the marker path from the pure-string `scratch_parent()`. A symlinked intermediate
  level redirects the read while every field check passes — and this task makes that
  read carry more trust. No creation on the read path: absence is a legitimate answer.

### D7 — Diagnostics name the token and the reviewer, and nothing else
- **Decision**: every refusal emits `capture skipped: <token> for <reviewer>` plus
  the derived marker path. No marker-derived value is echoed.
- **Rationale**: `append_diagnostic` only `chomp`s a trailing newline, so an embedded
  newline in interpolated text forges lines in a file an agent reads at the closure
  gate.

### D8 — The launch ledger: a `SubagentStart` hook keyed on `agent_id` (owner decision)
- **Decision**: a new `subagentstart-changeset-review-ledger` hook, matching the same
  reviewer agent types as the capture hook, records `agent_id → run id` (plus family,
  task, phase) at reviewer **start**, in a ledger file beside the marker. At stop,
  the capture hook looks up the stopping `agent_id`: if the ledger's run id differs
  from the current marker's, the reviewer is a straggler from an earlier run and its
  report is refused as `foreign-run` — the case the nonce alone cannot see.
- **Why `SubagentStart`, not `PreToolUse` on the Agent tool**: `PreToolUse` fires in
  the *parent's* context and carries `tool_use_id`, not an agent identifier;
  `SubagentStart` and `SubagentStop` both carry `agent_id`, which is what makes the
  pair correlatable without transcript parsing and without putting anything in the
  reviewer's prompt. That last point matters: a prompt-carried token would be read
  back out of the reviewer's own text, which FR2 prohibits outright.
- **Dependency on an unverified harness fact, stated as a gate rather than an
  assumption**: the documentation says `agent_id` is "present when running in a
  subagent" but does **not** state that it is stable across Start and Stop, and CWF's
  own Task 241 records that caller-identity fields in hook payloads are undocumented
  and shift between builds. So: the implementation phase verifies, in a **fresh
  session** (hooks load at session start), that a reviewer's `SubagentStart` and
  `SubagentStop` carry the same `agent_id`, and records the evidence. If they do not,
  D8 is not implementable as designed and the task returns to the owner with that
  evidence — it does not silently fall back.
- **Fail-open on an unledgered stop**: an `agent_id` with no ledger entry is
  `unledgered`, and behaves as today (capture proceeds, one diagnostic). The
  session-start caching guarantees this occurs — the round in which the ledger hook
  first exists has reviewers that started before it did — and it is the same
  migration reasoning as D4's missing sidecar.
- **Ledger lifetime**: swept and rewritten at the run boundary alongside the marker,
  bounded by the same TTL, same 0600, same atomic write, same untrusted-input stance
  on every field.
- **Cost, recorded honestly**: this is a second hook, a new registration in
  `cwf-claude-settings-merge`, and a harness dependency. It roughly doubles the
  task's changeset. The owner took that trade knowingly against the alternative of
  accepting the straggler as a documented limitation.

## System Design

### Component Overview
- **`CWF::Common`** — the contract: `%RUN_MARKER`, `RUN_MARKER_TTL`,
  `run_marker_path`, `run_marker_family_for_phase`, `run_marker_text`,
  `parse_run_marker`, `read_run_marker`, `mint_run_id`, `review_sidecar_path`,
  beside the existing `review_report_path`.
- **`security-review-changeset`** / **`plan-mechanical-check`** (run boundaries) —
  sweep `.out` + `.run` for the phase, sweep the ledger, mint a run id, write the
  marker via `atomic_write_text` (fail-closed).
- **`subagentstart-changeset-review-ledger`** (new) — records `agent_id → run id`.
- **`subagentstop-changeset-review-capture`** — reads the marker and the ledger,
  refuses a straggler, writes sidecar then report.
- **`security-review-classify`** — family from `--phase`, marker scoped to this
  task/phase, sidecar comparison, `foreign-run` / `unattributed` dispositions.

### Data Flow
1. Run boundary: sweep reports, sidecars and ledger → `mint_run_id` →
   `run_marker_text` → `atomic_write_text` (0600).
2. Reviewer starts → ledger hook → current marker's run id recorded under `agent_id`.
3. Reviewer stops → capture hook → marker + ledger lookup → straggler refused;
   otherwise **sidecar written first, then the report**.
4. Reconcile: `security-review-classify` → family from phase → marker scoped to this
   task/phase → per report, sidecar vs marker → verdict, `foreign-run`, or
   `unattributed`.

**Write ordering and the partial-failure rule (step 3)**: the sidecar is written
**before** the report, and a sidecar failure **aborts the capture** — no report, one
diagnostic, fail-open no-op. The reverse order is unrecoverable: a report with no
sidecar classifies unattributed, and the monotonic gate refuses any re-emit of the
identical report, so the reviewer's genuine verdict is destroyed with only a log line
to show for it. "Nothing captured, re-runnable" beats "captured, uncountable". On the
monotonic **upgrade** path the sidecar is rewritten with the report, in the same order.

## Interface Design

### `CWF::Common` additions
```
run_marker_path($family)               -> ($abs_path, undef) | (undef, $reason)
run_marker_family_for_phase($phase)    -> ($family, undef)   | (undef, $reason)
run_marker_text($task, $phase, $run)   -> ($text, undef)     | (undef, $reason)
parse_run_marker($text)                -> ($hashref, undef)  | (undef, $token)
read_run_marker($family)               -> ($hashref, undef)  | (undef, $token)
mint_run_id()                          -> ($run_id, undef)   | (undef, $reason)
review_sidecar_path($dir, $rev, $phase)-> ($abs_path, undef) | (undef, $reason)
use constant RUN_MARKER_TTL => 7200;   # derivation + invariant recorded here
```
`$hashref` is `{ task, phase, run }`. Reason always in slot 2; success never puts a
data value there.

### Marker grammar (one definition, stated once)
```
task=<num>            [0-9]+(?:\.[0-9]+)*
phase=<phase>         member of this family's admitted set
run=<id>              [0-9]+-[0-9]+-[0-9a-f]{8}
```
Whole-string anchored under `/aa`; non-capturing groups (nothing is captured, and a
capturing group here is `ProhibitUnusedCapture`). An **unrecognised key is ignored**
— today's behaviour, and what lets an old hook read a new marker and degrade rather
than fail. A **repeated key is `malformed`**, not last-wins: appending a second
`run=` line is the cheapest in-place identity swap against a file at a predictable
path under world-writable `/tmp`.

### Token vocabularies, and where each is documented
- **Capture refusals** (diagnostics log): `absent`, `malformed`, `legacy`, `expired`,
  `symlink_parent`, `unledgered`, `foreign-run`.
- **Classifier stdout** gains `foreign-run` and `unattributed` beside the existing
  verdict and `missing:` lines. This is a **fourth and fifth line shape** on a
  contract that `.cwf/docs/skills/security-review.md`, `plan-review.md`, and the two
  shipped exec `SKILL.md` files describe as having three — and consumers map that
  position straight into a wf file `**State**:`. So both tokens are recorded as
  **non-terminal**: never `no findings`, they do not advance the review anchor, and
  they do not satisfy the closure gate. Each foreign or unattributed report also
  emits `missing: <reviewer>`, because for *this* run that reviewer produced nothing
  and `capture-absent` is the state the consumers already understand.

## Constraints
- Perl core modules only; `use utf8;`; `\A`/`\z` with `/aa` on every validated field.
- Recorded permissions are a ceiling — helpers chmod back to 0500, docs to 0400,
  hashes refreshed in the same commit; a sha256 violation is surfaced.
- **The test seam is `our $SCRATCH_BASE` localisation** in `CWF::Common`
  (`.cwf/lib/CWF/Common.pm:31`, package-scoped for exactly this reason) — process-local,
  never read from the environment, never an argument on the marker subs. The first
  draft promised a "test-only argument" its own interface did not contain; this
  names the seam that exists. AC9 — no test writes into the live scratch parent — is
  the requirement Task 272 wrote in blood.
- Hooks and skills load at session start: the producing session cannot prove the live
  capture path, and **D8's `agent_id` correlation is a merge gate**, verified in a
  fresh session with recorded evidence.
- **FR8's update set, widened by this round**: `.cwf/docs/glossary.md` § "run marker"
  (field content), § "run key" (relationship to the new identity) **and § "writer
  marker"** — which currently asserts these markers "carry nothing about the report's
  origin — the report does not exist yet when the marker is written", a sentence this
  design falsifies; `.cwf/docs/skills/plan-review.md`; and the four documents
  describing classifier output (`security-review.md`, `plan-review.md`, and the two
  exec `SKILL.md` files, which are outside every hash-derived corpus check and must
  be updated by hand). The `docs/conventions/design-alignment.md` § 3 audit runs over
  the **token vocabulary** as well as the marker name.

## Decomposition Check
- [ ] **Time**: >1 week? No — 2-3 days after D8.
- [x] **Complexity**: 3+ distinct concerns? **Borderline, and recorded rather than
      waved through**: the marker contract, the sidecar, and the ledger hook are
      arguably three. They are kept together because the ledger is meaningless
      without the run id the contract mints, and the sidecar and ledger are two ends
      of one attribution story. A split would have three subtasks editing
      `%RUN_MARKER` and the capture hook.
- [ ] **People**: >2? No.  **Risk**: needs isolation? No.  **Independence**: separable? No.

**1 of 5 signals — no decomposition**, but the reviewability note now matters: D8
adds a hook, a registration and its tests, so the changeset is expected around
600–800 lines against the 1000-line cap. If the implementation plan's file list
projects past it, that is the moment to split, not later.

## Validation
- [ ] Design review completed (round 1: 5/5 reviewers, all findings, applied below)
- [ ] `agent_id` Start/Stop correlation verified in a fresh session — **gate on merge**
- [ ] Integration points: both run boundaries, both hooks, the classifier
- [ ] FR8 doc set identified, including § "writer marker" and the classifier-output docs

## Plan Review — design

Plan revision reviewed: `83dd73410d15734de790a78eb261bae44668780a`
Run key: `83dd73410d15`

### Security Review

**State**: findings

Summary: the new attribution control is specified only at the classifier — a report whose sidecar is missing is discarded with no stated non-terminal state, which the old-hook/new-classifier session-start window makes fire for a whole round of real findings; the sidecar's own write and read lack the symlink, atomicity and non-regular-file rules the report path beside them carries

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/design/83dd73410d15/security.md`

### Best-Practice Review

**State**: findings

Summary: the expiry bound is published as a settable package variable, which quietly restores the tunable the design says it refuses; the four new library subs use three different failure-return shapes whose failure value is true in list context and indistinguishable in scalar; the classifier's two new output tokens have no documentation home named; and the whole-or-absent marker write never states the checked-close-before-rename ordering that would deliver it

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/design/83dd73410d15/best-practice.md`

### Improvements Review

**State**: findings

Summary: the sidecar in D4 cannot discriminate the Task 239 run-N/run-N+1 case FR3 names — the hook stamps the current marker's id either way — and the sweep-survivor case it does catch is reachable by comparing report mtime to the started= field D3 already adds; run= and started= duplicate one epoch with no stated rule for disagreement; the /dev/urandom fallback is an untestable branch on a fail-closed path for a token NFR4 says is not a secret; scratch_parent_checked is exported for one caller

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/design/83dd73410d15/improvements.md`

### Robustness Review

**State**: findings

Summary: the report and its run-attribution sidecar are two unordered writes whose half-state is unrecoverable behind the monotonic gate, silently destroying a real verdict; the new foreign-run token adds a fourth line shape to a stdout contract five consumer documents describe as having three, none of them in the update set; and read-time attribution makes classification depend on a global wall-clock-bounded marker without comparing its task and phase to the directory being classified, so a re-run or an unrelated task flips a good round to no evidence

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/design/83dd73410d15/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new attribution sidecar filename would be spelled independently at four sites although one function is already the sole authority for the report filename; the atomic-write utility the new library sub needs lives in a different module and the layering is left undecided; and a glossary entry stating that these markers carry nothing about a report's origin is falsified but not on the update list

Report: `implementation-guide/273-bugfix-give-the-run-marker-identity-and-a-lifetime/plan-reviews/design/83dd73410d15/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every decision here shipped as designed **except D4**, and one was corrected.

- **D4 is superseded.** The sidecar was dropped by owner decision at
  `d-implementation-plan.md` § "Two owner decisions and one verified fact". Once
  D8's ledger refuses a late reviewer at write time, the sidecar's remaining job
  is "is this report older than the current run?", which the discovery scan gets
  from one `stat` per report against the epoch already inside `run=`. Dropping it
  removed `review_sidecar_path`, `.run` from both sweeps, the write-ordering rule,
  the abort-on-sidecar-failure path, the monotonic-upgrade rewrite and four
  classifier validation rules. **This section is left standing rather than
  rewritten**: the reasoning that made the sidecar look right is the part a later
  reader needs, and a task that edits its own design to look prescient loses it.
  The residual is one case — a stale report *copied* in gets a fresh mtime.
- **D8's ledger is compacted at a run boundary, never truncated.** The correction
  came at `d`: wiping it there would have erased the start-time record that is the
  only thing distinguishing a run-A straggler whose stop reads run B's marker.

## Lessons Learned
Two rounds of design review are what surfaced the sidecar's weak case — the
summary at the foot of this file names it directly. The decision to drop it was
still the owner's and came a phase later, which is the right place for it: the
design's job was to state the option and its cost honestly enough that the choice
could be made against it.
