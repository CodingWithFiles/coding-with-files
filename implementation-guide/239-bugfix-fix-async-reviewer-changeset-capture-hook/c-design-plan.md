# Fix async reviewer changeset capture hook - Design
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Template Version**: 2.1

## Goal
Define the capture mechanism that survives asynchronous reviewer launch, the loud
reconciliation that makes a capture shortfall impossible to miss, and the State
vocabulary for "reviewer completed, capture path absent".

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Evidence (observed, not assumed)

All findings below come from this repo's own session transcripts under
`~/.claude/projects/-home-matt-repo-coding-with-files/*.jsonl`, scanned with a
throwaway script in this task's scratch dir. They are **observations of recorded
sessions**, not vendor statements.

**E1 — the Agent call returns before the reviewer runs.** Every changeset-reviewer
Agent call in the Task 238 exec MAP (session `b94494d1`, 2026-08-15 16:38 and 17:02)
returned a 1059-character stub beginning `Async agent launched successfully.` The same
shape appears for Task 236's MAP (`7a1af101`) and earlier (`a9d9c228`, 2026-07-16).
The Task 234 hook gates on `tool_response.status eq 'completed'`
(`posttooluse-changeset-review-capture:59`), so on this path it passes through by
design — it is doing exactly what it was written to do, and the result is no capture.

**E2 — the reviewer's report arrives as a `<task-notification>` user message, not as a
tool result.** The notification carries `<tool-use-id>`, `<status>completed</status>`,
a `<result>` element with the agent's full text, and an `<output-file>` naming a
harness-written file:
`/tmp/claude-1000/<project-slug>/<session-id>/tasks/<task-id>.output`.
Two consequences: (a) the full report reaches the parent inside the notification, so
**redaction is not achievable by any hook on this path** — the flood happens in a user
message, not a tool result; (b) **the harness already writes the full output to disk**,
so a verbatim artefact exists — under a session-scoped path, with a task-id name that
carries no reviewer or phase.

**E3 — redaction has never been observed in effect, even on the synchronous path.**
Task 237's exec MAP (session `61371886`, 2026-08-15 13:05–13:30) returned reviewer
results *synchronously* — full reports of 6.6k–13.8k characters — and those results are
recorded in the transcript as the full report, not as the hook's two-line
`disposition:`/`report:` shape. No reviewer result of the redacted shape (~120 chars)
appears anywhere in the corpus. This is **weaker evidence than E1/E2**: the transcript
may record the pre-hook tool result, so it cannot by itself distinguish "the hook did
not fire", "the hook fired and passed through", and "the hook fired, emitted the
rewrite, and the harness did not honour `updatedToolOutput`". It is enough to say the
redaction is unconfirmed on every path, which is why D1 below starts with instrumentation
rather than a fix.

**E4 — neither the vendor reference nor this project's own best-practice corpus
documents the event D2 depends on.** The vendor hooks reference does not document an
async-completion event and does not list `updatedToolOutput` among PostToolUse's honoured
fields (fetched `code.claude.com/docs/en/hooks`, 2026-08-15); the curated
`claude-code-best-practice` corpus documents four hook events and does not mention
SubagentStop at all. Two silences, not a contradiction — which strengthens D1's
probe-first stance rather than undermining it. Recorded as **vendor-stated and
unverified**: the fetch was summarised from a partial page, it contradicts the premise
Task 234 was built on, and a doc omission is not a behaviour. Re-check trigger: D1's
probe settles it empirically; if the probe and the doc disagree, the probe wins and the
doc note is corrected.

**E5 — SubagentStop already receives the full reviewer text.** The existing guard
(`subagentstop-security-verdict-guard:52`) reads `last_assistant_message` and classifies
it. Whether that hook fires for a *backgrounded* subagent is exactly the open question;
its matcher is `cwf-security-reviewer-changeset`, so its firing history is observable
from the same probe.

## Key Decisions

### D1 — Evidence before remedy: a disposable probe hook, run in a fresh session
- **Decision**: The first implementation step registers a temporary, capture-only probe
  hook on `PostToolUse` **and** `SubagentStop` that appends its stdin JSON to a file and
  exits 0, changing nothing. A fresh session then launches **one** backgrounded reviewer
  against a trivial changeset — not a full five-reviewer MAP, which costs far more and
  answers nothing extra. The probe answers: does PostToolUse fire a second time on async
  completion; does SubagentStop fire for a backgrounded subagent; and what fields
  (`agent_type`, `last_assistant_message`, any prompt, tool_use_id or agent id) its
  payload carries.
- **One probe, one event.** Only the SubagentStop question is load-bearing: E1 plus the
  existing hook's `status eq 'completed'` gate already settle what PostToolUse does on
  the async path. `read_hook_directives` returns exactly one `(event, matcher)` per file,
  so a two-event probe would need two files for a question that does not need asking.
- **Registration is a temporary hand edit to `.claude/settings.json`, reverted.**
  `cwf-claude-settings-merge` cannot register it: `partition_manifest` builds hook
  entries only from manifest-recorded paths matching `^\.cwf/scripts/hooks/[^/]+$`, so a
  throwaway would have to be recorded in the integrity manifest to be registerable — the
  wrong precedent for that file. Hand-adding one entry and removing it is the smaller
  compromise, and the removal is grep-asserted.
- **Probe constraints** (it handles untrusted text and runs inside the measurement it is
  taking):
  - Probe script and its dump live under `scratch_dir` (0700, outside the worktree and
    outside git's view). The dump's name must not match `*-review-output-<phase>.out`, or
    it could be classified as a reviewer report by the very discovery it is measuring.
  - Capped per append; it must not slurp unbounded payloads.
  - The dump contains full reviewer text and session paths — read once, then delete. It
    is evidence, not an artefact to keep.
  - Removal is asserted, not assumed: grep `.claude/settings.json` for the registration
    **and** `git status --porcelain` clean. `cwf-manage validate` is allowlist-based and
    cannot see an unrecorded file, so validate passing is not evidence of removal.
- **What the probe cannot answer.** It sees only its own stdin, so it cannot observe
  whether the harness honoured *another* hook's `updatedToolOutput`; and it launches a
  backgrounded reviewer, so it cannot exercise the synchronous path at all. The earlier
  revision made a conditional deletion step depend on exactly that — an unsatisfiable
  gate. E3's question ("has the redaction ever been honoured?") therefore leaves this
  task as a **backlog item with its own evidence step**, and the redaction machinery
  stays as-is rather than being deleted on a guess.
- **Rationale**: Every remaining decision is gated on behaviour no reading of the code
  or the vendor docs can settle (E3, E4). Task 238's own lesson — verify the vendor
  claim before editing anything — applies directly. A probe is cheap, reversible, and
  produces the artefact that makes the rest of this design falsifiable.
- **Trade-offs**: Costs a session boundary and one full MAP. The probe must be removed
  before the task lands (it is not a shipped artefact), which is a step that can be
  forgotten — so it is written to the scratch dir and registered in a way that leaves a
  visible diff.

### D2 — Capture moves to SubagentStop, in the hook that is already there
- **Decision** (**conditional on D1 confirming SubagentStop fires for async
  subagents**): the **existing** `subagentstop-security-verdict-guard` gains the capture
  responsibility rather than a second hook being created, and is **renamed** to
  `subagentstop-changeset-review-capture` in the same change. Its registration widens
  from the single security reviewer to a pipe-alternation of all five changeset
  reviewers; it writes the verbatim `.out` for whichever reviewer it matched, and its
  **block decision stays gated on `agent_type eq 'cwf-security-reviewer-changeset'`** so
  the guard's blast radius does not widen with its matcher.
- **Rename, not a header note.** An earlier revision kept the old filename and paid for
  the mismatch with a comment. `docs/conventions/design-alignment.md` §4 says in-repo
  renames carry no deprecation cost and belong in one task, and the reference set is
  small and already inside this change: the hook file, `script-hashes.json`, the
  regenerated `.claude/settings.json`, `.cwf/docs/workflow/stop-hooks-framework.md`, and
  the test file. The stale-registration risk that argued for keeping the name is real but
  is **the same problem D8 has to solve anyway** — a rename and a matcher change both
  need a registration that can be superseded.
- **Rationale**: that hook already slurps SubagentStop JSON, reads
  `last_assistant_message`, and calls `classify_message` — a separate capture hook would
  fork all three, doubling the files, registrations and hash entries, and would fire
  *alongside* the guard for the security reviewer. It is also the only place where the
  block/re-emit interaction below can be reasoned about coherently, because one hook sees
  both stops.
- **Last stop wins, atomically.** The guard can block and force a re-emit, so a reviewer
  can stop twice: first with a verdict-less report, then with a good one. The write must
  therefore **overwrite**, not skip — skipping would permanently store the bad report and
  record `error` for a review that succeeded. Write via
  `CWF::ArtefactHelpers::atomic_write_text` (same-dir temp + `rename`, `mode => 0600`),
  which is atomic against five concurrently-finishing reviewers and replaces a
  pre-planted symlink rather than writing through it.
- **Capture must not sit behind the `stop_hook_active` return.** That flag is set on
  exactly the re-emit stop — the one carrying the *corrected* report. The existing early
  return at `.cwf/scripts/hooks/subagentstop-security-verdict-guard:50` therefore has to
  be split: capture runs on **every** matched stop; `stop_hook_active` gates only the
  block decision. The same applies to the other two early returns (missing message,
  classifier failure) — they are block-path checks, not capture-path checks. Left
  unsplit, "last stop wins" would be silently false and the verdict-less report would be
  the one that persists.
- **`atomic_write_text` dies on failure** (`.cwf/lib/CWF/ArtefactHelpers.pm:54-87`), so
  the call is wrapped: a failure becomes one diagnostics line and a fail-open exit 0,
  never a die-through that would skip the block decision or surface a hook error on every
  reviewer stop. `scratch_dir($task)` is called first so the directory exists at 0700 —
  the helper's own `make_path` fallback would create it at umask default.
- **Trade-offs**: SubagentStop cannot rewrite a tool result, so **it restores capture
  and classification but not redaction** (E2 makes redaction unreachable on the async
  path regardless of mechanism). That cost is stated here rather than discovered later.
- **Fallback if D1 refutes it**: D3's reconciliation plus a SKILL-side copy from the
  notification's `<output-file>` path — the file already exists on disk, so the SKILL
  copies rather than transcribes, which keeps "verbatim" true. That path is
  message-supplied, so before any read it must validate against the expected
  session-scoped prefix and a plain `.output` leaf; anything else is a no-op that D3
  then reports as `missing:`. Moving capture into the model is the last resort, and if
  taken it must be labelled in the contract as a transcription.

### D2a — Stale reports must not read as this run's reports
- **Decision**: `security-review-changeset` unlinks the phase's
  `*-review-output-<phase>.out` targets in `scratch_dir($task)` when it writes a new
  changeset for that phase. Only those: the run marker is rewritten rather than
  accumulated (D7) and the diagnostics log lives outside the scratch tree (D10), so
  neither needs sweeping — which also removes the cross-task deletion hazard a
  parent-level sweep would have carried.
- The sweep uses `opendir`/`readdir` with a `\A…\z`-anchored `/a` pattern — never `glob`,
  whose csh word-splitting mis-expands a scratch path containing a space (the Task 238
  defect class, in a deleter this time), and `\A`/`\z` specifically because `^…$` would
  admit a trailing newline in a pattern that decides what gets deleted.
- It ignores **only** `ENOENT`. Any other `unlink` errno is `warn` + `exit 1`, matching
  this helper's existing failure convention
  (`.cwf/scripts/command-helpers/security-review-changeset:289`): silence would leave a
  stale report that reads as fresh, the exact false-pass this decision exists to close.
- **Rationale**: the scratch dir is per-task, not per-run. Re-running
  implementation-exec after a fix would otherwise leave the previous run's reports in
  place, and D3's reconciliation would report them present — the one silent false-pass
  the rest of this design does not close. The changeset helper already owns the run
  boundary, so it is the natural place; no new state owner.
- **Trade-offs**: a helper that constructs a changeset now also deletes files. Scoped to
  the exact phase-suffixed report names it does not otherwise touch, and to the scratch
  dir only.

### D3 — Reconciliation is loud, and compares against reviewers *actually launched*
- **Decision**: `security-review-classify` gains `--expect <reviewer>[,<reviewer>…]`
  (repeatable, and comma-separated) in discovery mode, naming the reviewers the MAP
  launched. It prints the existing one-token-per-discovered-file lines, then one
  `missing: <reviewer>` line per expected-but-absent report. `--expect` is **required**
  in discovery mode: omitting it is a usage error (exit 1), not a silent revert to
  today's behaviour. Each name is validated against the known reviewer set — an unknown
  name is a usage error (exit 1), never an unclearable `missing:`.
- **Exit codes unchanged.** The proposed outcome-bearing `exit 3` is **withdrawn**. The
  helper's own header states "0 always. The token (including `error`) is the signal, not
  the exit code", non-zero is reserved for usage errors, and inverting that in the file
  being edited would leave two contradictory contracts in one helper. The `missing:`
  lines carry the signal; making `--expect` mandatory is what removes the model's
  freedom to skip the check.
- **Rationale**: The helper knows what it found and cannot know what was launched; the
  SKILL knows what it launched and must not be the thing that decides silence is
  success. Passing the expectation in makes the shortfall a helper-computed fact rather
  than a model judgement — the same "move deterministic work out of the model" move
  Task 238 made for `next-num`. The reviewer set is conditional (0–5 launched, docs-only
  deferral, best-practice gated on a resolver), so a fixed `N == 5` check would fire on
  legitimate paths (Risk 5).
- **Trade-offs**: a required flag is a breaking change to the helper's discovery mode.
  Both call sites are in this repo and change in this task, and
  `.cwf/docs/skills/best-practice-review.md` (the second documented consumer of
  `--dir`) must be updated in the same change or state that it never passes `--expect`.
  The helper's own header contract and `--help` output change with it, so the interface
  and its documentation cannot drift.

### D4 — A first-class State for "reviewer fine, capture absent"
- **Decision**: add `**State**: capture-absent` as a skill-authored State, alongside the
  existing skill-authored `deferred`. It is recorded when a reviewer was launched, the
  MAP completed, and no report was captured for it. The classifier's token set
  (`no findings` | `findings` | `error`) is **unchanged** — `capture-absent` is written
  by the SKILL, never emitted by the parser.
- **Rationale**: The BACKLOG entry names precisely this gap: the absent-disposition rule
  says record `error`, which is right when a review is *broken* and wrong when five
  reviews completed correctly and the plumbing lost them. Conflating the two teaches the
  reader to discount `error`. `deferred` is the existing precedent for a State that is
  neither a verdict nor a failure.
- **Trade-offs**: A third non-verdict State to explain, and a reader keyed on the
  classifier's three tokens must learn it. Mitigated by putting it in the same section
  of `security-review.md` that already defines `deferred`, and by keeping the rule that
  an ambiguous disposition is still `error`.
- **Explicitly not chosen**: reusing `error` (loses the distinction the entry asks for),
  or a qualifier appended to `disposition:` (would make the exact-shape read in
  `cwf-implementation-exec/SKILL.md:124` ambiguous, which is the one place forgery
  resistance matters).

### D5 — Scope: both exec SKILLs, not the plan-review MAP
- **Decision**: the capture hook, the reconciliation and the new State apply to
  `cwf-implementation-exec` (five reviewers) and `cwf-testing-exec` (two). Plan-phase
  reviewers are **out of scope**.
- **Rationale**: the plan reviewers report prose into a reduce step and have no capture
  contract to break — there is nothing there that is silently failing. The request names
  changeset reviewers. Widening now would be scope creep; the observation that plan
  reviewers are also backgrounded is recorded for the backlog instead.

### D6 — Inherited constraints, restated as design constraints
- FAIL-OPEN: neither hook may trap a subagent or a tool call. Any parse failure,
  underivable path, or write failure exits 0 having done nothing **to the harness** —
  but see the trace rule below.
- **Fail-open still leaves a trace.** A silent no-op makes a `missing:` line
  undiagnosable — the reconciliation can then report *that* a report is absent, never
  *why*. Every fail-open exit appends one line (reason + reviewer, no payload) to a
  diagnostics file in the same scratch dir. Stdout stays empty, so the hook contract is
  untouched.
- **Payload never steers the path.** The write target is derived only from
  parent-authored fields (`agent_type`, and the launch-time sidecar of D7).
  `last_assistant_message` is reviewer-authored model output: it is written to the file
  and is never parsed for a phase, task number, or any path component.
- **The matcher is routing, not validation.** `agent_type` reaches a filename, so the
  hook re-validates it in-file against an anchored `\Acwf-([a-z-]+?)-reviewer-changeset\z`
  with the `/a` flag, exactly as `posttooluse-changeset-review-capture:69` does — a
  settings matcher is merge-generated and can be widened. `--expect` names are validated
  to the same charset before any filename is formed, with `/` and `..` rejected.
- `error` remains the conservative default for an ambiguous verdict; no new path may
  produce `no findings` from an absent one.
- One classifier: `CWF::SecurityReview::classify_message` stays the only parser.
- No diagnostic may be quieted: the reconciliation adds output on failure, never
  suppresses it.

### D7 — A **run marker**, written by the helper that already owns the run
- **Decision**: no new hook. `security-review-changeset` — which already takes
  `--wf-step` (the phase enum), resolves the task number, calls `scratch_dir($task)`
  (`.cwf/scripts/command-helpers/security-review-changeset:286`), and runs **before every
  reviewer launch on both paths** — writes a single run marker recording `task` and
  `phase`. The SubagentStop hook reads it, and does no prompt parsing at all.
- **Why this replaces the PreToolUse hook of the previous revision**: the reviewer
  identity comes from `agent_type` on the stop, not from the marker, so the marker only
  ever contributed two facts — task and phase — and the changeset helper already owns
  both, with the same ordering guarantee that made PreToolUse attractive. Dropping the
  hook deletes a new file, a registration, a hash entry, a test file, and a second copy of
  the prompt parse. It also **retires the entire "the prompt is model-authored" hazard**:
  the marker's contents are helper-authored and never touched a prompt, so
  "payload never steers the path" holds by construction rather than by validation.
- **Contents are tokens, never a path**: `task` (`\A[0-9]+(?:\.[0-9]+)*\z`) and `phase`
  (the two-value enum). The reader re-derives
  `"$scratch/$reviewer-review-output-$phase.out"` from `scratch_dir($task)` itself.
- **Location and mode.** The marker sits at `<scratch-parent>/changeset-review-run`,
  because the reader has no task number with which to address a per-task directory.
  `scratch_parent()` is pure string arithmetic with **none** of `scratch_dir()`'s
  defences (`CWF::Common.pm:109-115` vs `:133`), and `$SCRATCH_BASE` is under
  world-writable `/tmp` — so the writer calls `scratch_dir($task)` first (forcing the
  base+parent triad and the 0700 creation) and then writes the marker with
  `atomic_write_text(…, mode => 0600)` — a `File::Temp` same-dir `O_EXCL` temp plus
  `rename`. The reader opens it `sysopen … O_RDONLY|O_NOFOLLOW`. Predictable path plus
  plantable symlink is the whole risk here, and the two sides answer it by
  **deliberately different** mechanisms: `rename` *replaces* a planted symlink or an
  attacker-owned regular file rather than writing through it, where the reader — which
  must not create anything — refuses to traverse one. Do not "restore symmetry" by
  reverting the writer to `sysopen`.

  *(Amended post-implementation, Pass 2. This paragraph specified the hand-rolled
  `sysopen … O_TRUNC|O_NOFOLLOW` writer that round-2 fix 6 replaced; the shipped
  mechanism is stronger, since `O_CREAT|O_NOFOLLOW` without `O_EXCL` would have written
  into a pre-planted regular file with the mode argument ignored.)*
- **Last run wins, and that is the correct semantics.** The marker names *the current
  run*; a second exec starting in the same checkout supersedes it. Two concurrent exec
  MAPs in one working tree would interleave — recorded as a stated limitation, not
  defended against. The failure direction is a report landing under the wrong task's
  scratch dir, so it is **not** benign; it is bounded by the fact that CWF runs one exec
  phase at a time per checkout. No stale-marker sweep is needed: the marker is rewritten,
  never accumulated.

### D7a — Both hooks may write; there is no sole writer
- **Decision**: the PostToolUse interceptor keeps writing the report on the synchronous
  path exactly as today. The SubagentStop hook adds the write for the async path. Both
  derive the same path and write the same bytes; a later write overwrites an earlier one.
- **Why the previous revision's "sole writer" rule was wrong**: it would have removed the
  PostToolUse write at commit time while the new SubagentStop registration does not load
  until the next session — opening a window in which sync-path capture works today and is
  captured by nobody afterwards. Making the change purely **additive** closes that window
  and makes the rename's dangling registration harmless rather than load-bearing.

### D8 — The registration must be able to supersede itself
- **Decision**: `cwf-claude-settings-merge` gains the ability to replace an existing
  registration for a CWF-owned hook when its **name or matcher** changes: dedupe keyed on
  `(command, matcher)` rather than command alone, plus a prune of CWF-owned entries whose
  script no longer exists. The prune must cover **`permissions.allow` as well as the
  hooks block** — `merge_allow` (`.cwf/scripts/command-helpers/cwf-claude-settings-merge:226-239`)
  is strictly additive, so `.claude/settings.json:98` would otherwise keep naming a
  deleted script for good. Both mechanisms are needed and neither subsumes the other: a
  rename leaves an entry whose command is unique-but-dead, a matcher change leaves one
  whose command is identical-but-live.
- **Why this is not optional**: `merge_hooks` currently skips any command already seen
  for the event (`cwf-claude-settings-merge:296`), so re-running the merge after widening
  the matcher is a **no-op** — the old single-reviewer group survives and capture
  silently keeps working for the security reviewer alone, which is this task's own bug
  reintroduced by its own fix. The existing prune only covers bare-relative commands, so
  a renamed hook registered as `${CLAUDE_PROJECT_DIR}/…` would leave a registration
  pointing at a deleted script, firing on every reviewer stop.
- **Scope note**: this is an upgrade-path change affecting every existing install, not
  just this repo. It is in scope because without it neither the rename (D2) nor the
  matcher widening takes effect anywhere.

### D9 — One owner for the roster and the path formula — in `CWF::Common`, not the classifier's wrapper
- **Decision**: `CWF::Common` owns the five-name reviewer roster, the name validator, and
  the `<reviewer>-review-output-<phase>.out` path formula. Consumers: both hooks and
  `security-review-changeset` (all three already load `CWF::Common`).
  `security-review-classify` **stays dependency-free** — it keeps its own discovery regex
  and validates `--expect` names by charset only (`\A[a-z-]+\z`, `/` and `..` rejected).
- **Why not `CWF::SecurityReview`**: that module *forks and execs* `security-review-classify`
  (`.cwf/lib/CWF/SecurityReview.pm:40-65`), and the classifier deliberately carries no
  `use lib` and no `CWF::*` dependency. Putting the roster there would make the exec'd
  script `use` the module that execs it, and would add module-load cost to the
  security-critical classifier on every invocation.
- **Why charset-only validation in the classifier is sufficient**: a typo'd or unknown
  `--expect` name simply appears as `missing:`, which is the loud direction the design
  wants anyway. Roster membership would buy an earlier error at the cost of a third
  encoding of the list — the exact duplication D9 exists to prevent.
- **Also repointed**: `posttooluse-changeset-review-capture:69` keeps a third copy of the
  reviewer pattern, and it still forms a filename. It moves to the shared validator in
  this change. Its lazy quantifier (`[a-z-]+?`) accepts
  `cwf-a-reviewer-changeset-reviewer-changeset` — safe today only because the agent
  registry constrains `subagent_type`, which is a callsite invariant, not a property of
  the pattern.

### D10 — Diagnostics reuse the existing hook-log mechanism
- **Decision**: the fail-open trace goes to `.cwf/changeset-review-capture.log`, written
  through a new `CWF::Common` helper that both existing inline appenders
  (`pretooluse-planning-write-guard:95`, `pretooluse-sandbox-logging:58`) are migrated
  onto in the same change. `sysopen … O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW, 0600`, one
  single `print` per line (five reviewers can stop at once), open/print failure
  deliberately swallowed.
- **Rationale**: two inline copies of this already exist; a third in a third format is
  the parallel-implementation smell. The log is repo-anchored via `FindBin` and
  gitignored, following `.cwf/sandbox-violations.log` — which also means it is **not** in
  the scratch tree, so it needs no run-boundary sweep and cannot be mistaken for a
  reviewer report by `--dir` discovery.
- **Bound**: the same policy the existing log has. No size cap is invented here; if the
  existing policy is "unbounded and gitignored", this inherits it rather than acquiring a
  cap nothing else in the repo has.
- **Consumer**: the operator, when a `missing:` line needs explaining. Never re-fed into
  LLM context — the same rule `pretooluse-sandbox-logging` states.
- **Scope**: only fail-open exits **after** the target is derivable. A line per
  non-reviewer Agent call would be noise, not diagnosis.

## System Design

### Component Overview
- **`subagentstop-changeset-review-capture`** (the renamed verdict guard): registration
  widens to all five changeset reviewers; it writes
  `<reviewer>-review-output-<phase>.out` on the async path (last stop wins, via
  `CWF::ArtefactHelpers::atomic_write_text`, mode 0600, text encoded to UTF-8 octets
  first since that helper writes `:raw`), re-validates `agent_type` in-file, and keeps
  its **block** decision gated on the security reviewer alone and behind
  `stop_hook_active`. Fail-open with a traced reason.
- **`security-review-changeset`** (existing, modified): writes the run marker (D7) and
  sweeps the phase's stale reports (D2a). **No new hook** — this task ships no new file.
- **`posttooluse-changeset-review-capture`** (existing, modified): keeps its write and
  its classify+redact on the synchronous path (D7a); its reviewer pattern moves to the
  shared validator (D9).
- **`cwf-claude-settings-merge`** (existing, modified): registration supersession, hooks
  and `permissions.allow` (D8).
- **`CWF::Common`** (existing, extended): roster, name validator, path formula (D9), and
  the shared diagnostics appender (D10).
- **`CWF::SecurityReview`** (existing, unchanged): still the single parser.
- **`security-review-classify`** (existing, extended): `--expect` required in discovery
  mode, charset-validated names, `missing:` lines, exit codes unchanged, no new
  dependency.
- **Exec SKILLs** (`cwf-implementation-exec`, `cwf-testing-exec`): pass `--expect` with
  the reviewers they launched; record `capture-absent` per the helper's `missing:` lines.
- **`.cwf/docs/skills/security-review.md`**: contract owner — documents the two capture
  paths, the redaction limitation under async launch, and `capture-absent`.
  `.cwf/docs/skills/best-practice-review.md` reuses `--dir` and is updated in the same
  change.

### Data Flow (async path, after the fix)
1. Exec SKILL runs `security-review-changeset`, then launches N reviewers in one MAP.
2. Each Agent call returns `async_launched`; PostToolUse fires and passes through.
3. Each reviewer finishes → SubagentStop → capture hook writes
   `<reviewer>-review-output-<phase>.out` verbatim.
4. Reviewer results arrive as `<task-notification>`s (full text in context — the stated
   unavoidable cost, E2).
5. SKILL runs `security-review-classify --dir <scratch> --phase <phase> --expect <list>`.
6. SKILL records `**State**: <token>` per reviewer from the helper's output, and
   `**State**: capture-absent` for any `missing:` line.

## Interface Design

### `security-review-classify` (discovery mode, extended)
```
security-review-classify --dir <DIR> --phase <PHASE> --expect <r1>[,<r2>…]

stdout (unchanged for discovered files, lexical order):
  <reviewer>: <no findings|findings|error>
stdout (new, after the token lines):
  missing: <reviewer>
exit: 0 = ran (with or without a shortfall — the lines are the signal)
      1 = usage error: --expect absent in discovery mode, or a name failing the charset
```
**Comma-separated only** — not also repeatable. Both call sites are SKILL-authored
literal lists that emit one flag; a second syntax buys nothing and costs parsing branches
and test cases in a script that hand-parses `@ARGV`. Hand-parsing is itself kept rather
than adopting `Getopt::Long` for one option in a script that hand-parses the other two —
a consistency choice, made explicitly rather than by default, and paid for by naming the
grammar cases as tests (`--expect=a,b`, `--expect a,b`, empty element, trailing comma,
absent value).

**A usage error stops the line.** If the helper exits 1, the exec SKILL must not read the
empty stdout as "no reports found" and record five `capture-absent` states. That rule
belongs in both SKILLs and in `security-review.md`.
The single-file stdin form is untouched. The helper's in-file contract block and its
`--help` text change with the interface, so usage and documentation cannot drift.

### `subagentstop-changeset-review-capture` (the renamed guard, widened)
```
stdin : SubagentStop hook JSON (agent_type, last_assistant_message, stop_hook_active, …)
stdout: block-JSON only for cwf-security-reviewer-changeset with an `error` verdict
        (unchanged); nothing for any other reviewer
exit  : always 0
effect: writes <scratch>/<reviewer>-review-output-<phase>.out via
        atomic_write_text (same-dir temp + rename), overwriting a previous stop's
        report; target re-derived from the D7 run marker's tokens, never from
        last_assistant_message and never from a stored path
```

### Run marker (D7)
```
path   : <scratch-parent>/changeset-review-run
writer : security-review-changeset, after scratch_dir($task) has forced the 0700
         creation of the base and parent levels
open   : writer atomic_write_text (File::Temp same-dir O_EXCL temp + rename), 0600
         reader sysopen O_RDONLY|O_NOFOLLOW
         asymmetric on purpose: rename REPLACES a planted symlink, O_NOFOLLOW
         REFUSES one — see the Interface Design note (amended Pass 2)
content: task=<decimal-hierarchical>  phase=<implementation-exec|testing-exec>
         tokens only, helper-authored, never prompt-derived, never a path
reader : re-derives scratch_dir(task) itself and forms the report path from the
         shared formula
```
Text I/O is encoded on **both** sides — `:encoding(UTF-8)` on every read of the marker
and of a report, matching the write side. An asymmetric round trip is the silent
corruption case.

### Diagnostics log (D10)
```
path   : .cwf/changeset-review-capture.log   (FindBin-anchored, gitignored, NOT in the
         scratch tree — so no run-boundary sweep, and discovery cannot mistake it for
         a reviewer report)
open   : sysopen O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW, 0600
writes : one single print per line; open/print failure deliberately swallowed
scope  : only fail-open exits AFTER the target is derivable
content: a reason from a fixed literal set + the validated reviewer name. Never $!,
         never marker- or payload-derived text, never the report body.
bound  : inherits the existing .cwf/sandbox-violations.log policy; no new cap invented
```
When `scratch_dir` itself fails there is **no** trace and **no** hand-built `/tmp`
fallback — the diagnostic is lost and `missing:` is the only signal. That is the correct
direction, and it is stated so no implementer reaches for a fallback path.

Registration directive, per the grammar `cwf-claude-settings-merge:128` actually accepts
(a single token or a pipe-alternation of tokens — a regex char class is silently
discarded, which would register the hook matcher-less):
`cwf-hook-matcher: cwf-security-reviewer-changeset|cwf-best-practice-reviewer-changeset|cwf-improvements-reviewer-changeset|cwf-robustness-reviewer-changeset|cwf-misalignment-reviewer-changeset`.
Extending the matcher grammar is explicitly **not** in this task's scope.

## Constraints
- Perl core modules only; `use utf8;`; `#!/usr/bin/env perl`; hashed scripts keep their
  recorded permissions (0500 for hooks).
- Every edited hook and helper is re-recorded in `.cwf/security/script-hashes.json` in
  the same commit as the edit. **Not** `.cwf/install-manifest.json` — that file models
  three out-of-tree install surfaces and holds nothing under `.cwf/scripts/`; in-tree
  hooks ship via the tree copy.
- Any sidecar, diagnostics file or marker is placed via `CWF::Common::scratch_dir`,
  never a hand-built `/tmp` path.
- The probe hook (D1) must not ship: untracked in the worktree, registration reverted,
  and both facts asserted by grep before the exec phase closes.
- Behavioural verification requires a fresh session; nothing observed inside the
  authoring session counts as a pass.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Probe, capture hook, reconciliation +
      State — but they are strictly sequential and share one surface.
- [x] **Risk**: high-risk components needing isolation? Yes — D2 is conditional on D1's
      finding, and the fallback is materially different work.
- [ ] **Independence**: separable parts? No; everything is gated on D1.

**Verdict**: 2 signals — at the threshold. Not decomposed, because the second and third
concerns collapse to nothing if D1 refutes D2, and creating subtasks for work that may
not exist costs more than it saves. Revisit if D1's finding forces the SKILL-side
fallback, which is a genuinely different change.

## Validation
- [x] Design review completed (plan-review MAP — five reviewers, findings folded in
      below)
- [ ] D1 probe result recorded before D2 is implemented
- [ ] Integration points verified: hook registration (matcher grammar actually accepted
      by `cwf-claude-settings-merge`), both exec SKILLs, `best-practice-review.md`
- [ ] A deliberately-removed `.out` produces a `missing:` line (the visibility
      guarantee, tested directly)
- [ ] A re-emit after a guard block (`stop_hook_active: true`) leaves the **corrected**
      report on disk, not the verdict-less one
- [ ] A stale report from a previous run of the same phase does not read as present
- [ ] A widened-matcher stop for a non-security reviewer writes a report and emits **no**
      block JSON
- [ ] A write failure (non-writable scratch) yields exit 0, empty stdout, one
      diagnostics line
- [ ] The merge writes the five-name matcher into `.claude/settings.json` and leaves no
      entry — hook or `permissions.allow` — naming the old hook path
- [ ] Probe hook and its registration are gone (grep + clean `git status --porcelain`)

## Plan Review Disposition

### Third round (second implementation-plan MAP, folded back here)

The revised plan drew five more reviews, and they collapsed the design rather than
extending it. **The PreToolUse hook is gone**: `security-review-changeset` already takes
the phase, resolves the task, calls `scratch_dir`, and runs before every launch on both
paths, so it writes the run marker itself (D7). That deletes the only new file, its
registration, hash entry and test — and retires the "the prompt is model-authored"
hazard entirely, because the marker never touches a prompt. **The sole-writer rule is
gone** (D7a): removing the PostToolUse write at commit time while the new registration
only loads next session would have opened exactly the capture hole this task exists to
close, so the change is now purely additive.

Also folded in: capture must not sit behind the `stop_hook_active` early return, or "last
stop wins" is silently false and the verdict-less report is the one that persists (D2);
`atomic_write_text` dies, so the call is wrapped and `scratch_dir` must precede it (D2);
`scratch_parent()` has none of `scratch_dir()`'s filesystem defences and `$SCRATCH_BASE`
is under world-writable `/tmp`, so the marker and log use `O_NOFOLLOW` and explicit 0600
(D7, D10); the roster moves to `CWF::Common` rather than the module that *execs* the
classifier, and the classifier stays dependency-free with charset-only validation (D9);
the PostToolUse hook's own lazy-quantifier reviewer pattern is repointed too (D9); the
diagnostics log reuses the existing gitignored hook-log mechanism, extracted now that a
third copy would exist, and sits outside the scratch tree so no sweep can eat it (D10);
the settings prune must cover `permissions.allow`, which is strictly additive (D8);
`--expect` is comma-separated only; the sweep uses `\A…\z` and fails loudly on any errno
but `ENOENT` (D2a).

Not adopted: a size cap on the diagnostics log — the existing log has no such policy, and
inventing one here would be unmotivated machinery.

### Second round (findings raised against the implementation plan, folded back here)

The implementation-plan MAP found three defects in this design, all now fixed above:
the sidecar was written too late to serve the synchronous path (D7 moves it to
PreToolUse — the previous revision would have shipped a regression, turning
captured-today sync reviewers into captured-by-nobody); the matcher widening would have
been a silent no-op because the merge helper dedupes by command alone (new D8, which
also covers the rename's stale registration); and the same pattern was about to spread
to five sites with the roster in a third encoding (new D9, one owner in
`CWF::SecurityReview`). Also folded in: the sidecar carries validated tokens rather than
a path, keyed by reviewer only; the run-boundary sweep covers sidecars and diagnostics,
uses `readdir` not `glob`, and ignores only `ENOENT`; `atomic_write_text` is reused
instead of a hand-rolled temp+rename; the diagnostics file is named, bounded, append-only
and scoped to failures after the target is derivable; the probe drops to one event, is
registered by a reverted hand edit because the merge helper structurally cannot register
it, and no longer gates an unsatisfiable deletion step; and the hook is renamed rather
than carrying a header note about its own misleading name.

### First round (against this design)

Five reviewers ran. Accepted and folded in: the duplicate-hook finding (D2 now widens
the existing guard instead of adding a second hook); the block/re-emit interaction and
the withdrawal of "write iff absent" (D2, last-stop-wins); the ordering fact that made
the absence check point the wrong way (D2, sole writer); stale reports from a previous
run (new D2a); `--expect` made required and its names validated (D3); the exit-3
withdrawal (D3 — two reviewers against it, and it contradicted the helper's own header);
payload-never-steers-path, in-hook re-validation of `agent_type`, and atomic
temp+`rename` (D6); fail-open must leave a trace (D6); the launch-time sidecar that
dissolves the phase-derivation sub-problem entirely (new D7); the matcher grammar that
would have silently registered the hook matcher-less (Interface Design); the
`install-manifest.json` clause dropped (Constraints); `best-practice-review.md` named as
the second `--dir` consumer; the probe narrowed to one reviewer, moved out of the
scratch dir, scoped, capped and grep-asserted (D1); and the deletion branch if redaction
turns out never to have been honoured (D1).

Noted, not folded in: feeding the probe's findings back into the external
`claude-code-best-practice` corpus, which is another repo — a backlog item, not this
task's edit.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 239
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The design was implemented as amended, with no structural deviation. The two-path
model (Path A sync/PostToolUse, Path B async/SubagentStop, both writing the same
`.out` path) survived contact with the harness: the `g-` phase read a full report as
Path B's *expected* shape and reached for the `--dir … --expect` fallback rather
than recording an error, which is exactly what the design intended.

D2's trade-off — capture is the property that matters, redaction is the cost — held
operationally but was recorded too narrowly. The `g-` phase security review showed
the lost redaction is also an FR4(c) injection-surface widening, since Path A's
rewrite incidentally kept reviewer prose (which quotes the diff under review) out of
parent context. Backlogged.

D7's run-marker threat model was **amended in-task after a reviewer challenge** and
still understates the position: `CWF::Common:141` asserts mode 0700 only on
*creation* (`mkdir($dir, 0700) unless -d $dir`), with an explicit "Deliberately NO
chmod-clamp". Verified against source, backlogged.

## Lessons Learned

- **Designing two paths with one stated cost beat designing one hook with both
  properties.** PostToolUse can redact but cannot see an async result; SubagentStop
  can see it but has no `updatedToolOutput`. No single-hook design existed.
- **A stated cost is only as good as its statement.** Both D2 and D7 were accurate
  as far as they went and incomplete in the same way — each named the operational
  consequence and omitted the security one. Worth asking of every trade-off: what
  was this mechanism *incidentally* protecting?
- The amendment round after implementation-plan review was worth its 8 minutes; the
  D7 challenge originated there.
