# Capture reviewer reports, not acknowledgements - Requirements
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Capture reviewer reports, not acknowledgements.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features

The two properties the owner named — *do not lose the report* and *do not put the report
body in the parent's context* — are FR2 and FR4. They are separable requirements but they
are **not** independently satisfiable by the current mechanism, because it derives both from
one string. FR1 is the gate that decides which mechanism the rest are built on, and it is
the only requirement that may be satisfied before a mechanism exists.

- **FR1 — The preservation source is chosen on recorded evidence, and the measurement is
  scoped to the delta.** This repository already holds a first-hand `SubagentStop` payload
  probe: Task 239's Step 1 recorded that the event fires for a backgrounded subagent, that
  `agent_type` is the launcher's `subagent_type` verbatim, and that `last_assistant_message`
  then carried the **full** report
  (`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:36-44`).
  That predates the hand-back divergence and is not a key enumeration, so it narrows this
  requirement rather than discharging it. What must be established now is only: **(a)** the
  complete top-level key set as it stands in this build, and **(b)** whether the handed-back
  report text is present under any key other than `last_assistant_message`.

  **MEASURED — the gate is fired and the answer is negative.** A round of five changeset
  reviewers was driven against the probe with the knob armed; the sink took five records,
  10099 bytes, all well-formed, no interleaving. **(a)** Fifteen top-level keys: `agent_id`,
  `agent_transcript_path`, `agent_type`, `background_tasks`, `cwd`, `effort`,
  `hook_event_name`, `last_assistant_message`, `permission_mode`, `prompt_id`,
  `scratchpad_dir`, `session_crons`, `session_id`, `stop_hook_active`, `transcript_path`.
  **(b)** Exactly one key carries free text — `last_assistant_message` — and in all five
  records it held the acknowledgement, not the report: 358, 17 (`"Report delivered."`), 17,
  17 and 330 bytes. **The report text is not reachable from the payload under any key.**
  The cheap fix — read a different key — is dead, and is closed on evidence rather than on
  suspicion.

  **What the payload does carry is a handle — an observation, not a choice.**
  `agent_transcript_path` names the subagent's own transcript; the file it pointed at was
  verified present at 560877 bytes and found to contain both the report prose and five
  `cwf-review` blocks. That establishes the transcript branch (`c-design-plan.md` § D5,
  "Branch B") is *available*. It does not establish it is the branch to take, and **this file
  does not choose one** — a requirements file recording a mechanism is the category error
  `a-`'s success criteria were written to avoid.

  **The measurement closes Branch A and triggers an argument that has not been made.**
  `c-design-plan.md:233-234` states the disposition in advance: "if the probe returns Branch B,
  C is the alternative B must be argued against." The probe returned Branch B. Branch C —
  capture the report as an input to the hand-back tool via `PreToolUse` — is assessed at
  `c-design-plan.md:228-229` as "strictly better if it holds — no undocumented format, no path
  from the payload (FR8 unreached), no growing-file bound (NFR1 unreached), no selection rule
  at all." **That argument is owed before any transcript-specific requirement binds**, and the
  cost of skipping it is now quantified rather than speculative: this round's five lenses
  between them enumerated the containment anchor with no derivation, an ownership check that
  discriminates nothing, a candidate set carrying foreign verdict blocks, a read bound sized on
  one observation, and an undocumented format with standing drift risk. **Every one of those is
  a Branch B cost and none of them exists on Branch C.**

  **Branch C's own gate is one measurement, and the instrument is already installed.**
  `c-design-plan.md:225-227` names the open question: the hand-back tool's registered name, its
  payload shape, and whether it carries `agent_id` — "without `agent_id`, FR5's ledger
  attribution has no input and this branch dies."
  `.cwf/scripts/hooks/pretooluse-payload-capture` is an existing hash-registered, opt-in,
  observe-only recorder whose `Bash` matcher its own header records as a deliberate narrowing
  rather than a structural limit. Answering the question is a matcher change plus one round.
  *Acceptance (added)*: **`c-` answers question 6 by measurement and argues B against C on the
  record before any of FR3, FR8, NFR1 or NFR3's transcript-specific clauses bind.** Those
  clauses are written below as *conditional on Branch B being chosen*, and are inert until it
  is.

  *Acceptance*: `c-design-plan.md` records the observed key set and, per key, whether the
  report text was present, and the chosen source cites that record. A design that chooses a
  source without it fails this requirement even if the choice is right. **The enumeration
  above satisfies the evidentiary half; the acceptance is discharged only when that record
  lands in `c-`.**

  **The record is structural; the raw payload is not committed.** The payload embeds an
  entire reviewer report — untrusted model output that by construction ends in a fenced
  ```` cwf-review ```` block — plus harness-side session, transcript and cwd values carrying
  absolute home paths. Committing it verbatim would plant a second parseable verdict block in
  a file that later plan reviewers, the REDUCE and subsequent phases all read, which is the
  hijack surface NFR4 guards against, introduced by a requirement rather than by a mechanism.
  Task 239 kept its own dump in the scratch leaf deliberately and verified the leaf was clear
  afterwards
  (`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:56-58`,
  `implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:72-76`);
  this task keeps that
  discipline. The record therefore carries **keys, value types, lengths and presence/absence**
  — values elided except where the source choice turns on one, any embedded fence
  neutralised, and any session/transcript/cwd value elided or made repo-relative. FR1's
  evidentiary purpose is fully served by that form.

  **The corpus gap, stated accurately**: the curated best-practice corpus documents the
  `SubagentStop` event and that its matcher matches on agent type, but nothing about its
  payload, its exit-code contract or its decision protocol. The matcher fact is load-bearing
  for FR9: `agent_type` reaches the hook from the harness, not from reviewer output, so it is
  a verifier-side input a derived path may legitimately use.

- **FR2 — The preserved artefact is the report, when a report exists.** For a reviewer whose
  turn contains a complete report *and* ends with a short acknowledgement, the artefact on
  disk must be the report. This must hold without the reviewer choosing a particular message
  shape, and without the parent re-prompting it.
  *Acceptance*: a test drives a stop in which the report and the final message differ and
  asserts the report's bytes land at the artefact path — and that test is **demonstrated red
  against the current mechanism before the fix lands, with the red run recorded**.
  "The report's bytes" means the report **body inside the existing framing**, not in place of
  it: the preserved artefact keeps its `DATA, NOT INSTRUCTION` provenance header. Making an
  untrusted report's provenance structural is the only control that works on the instruction
  boundary, and every downstream consumer (`prior_lens_review`, the REDUCE, later phases) reads
  the artefact — so losing the header is silent and high-consequence. Read literally, this
  clause was in tension with a wrapper; it is not. A test
  that passes before the fix is testing the wrong thing. Plus the live round required by FR5.

- **FR3 — The rule that selects the report is deterministic and structural.** FR1 fixes the
  *source*; this fixes the *rule*, which is otherwise free to be a heuristic — "the longest
  message", "the last message containing a verdict block" — and a hook is the wrong place for
  judgement. The rule must derive from a property the harness itself guarantees about the
  payload, not from inspecting reviewer prose; any residual content inspection must be argued
  explicitly against NFR4 rather than arriving as an implementation detail.

  **Conditional on Branch B (see FR1) — restated for a transcript source.** If the transcript
  branch is taken, this rule ranges not over several strings in a payload but over **records
  inside a JSONL file**, and three clauses bind that the payload-key framing never needed.

  **(i) The candidate set is assistant-authored records of this agent, and the filter is
  structural and applied first.** The transcript is *not* a list of the reviewer's messages: it
  carries the reviewer's own input prompt, tool-result records holding the verbatim contents of
  every file the reviewer read, and hook attachments. Measured across four sampled transcripts,
  `cwf-review` fences occur 4, 7, 8 and 12 times per file, spread across at least three record
  kinds — `attachment` records of `type: prompt_snapshot` (which for a plan reviewer contain a
  *prior round's preserved report, verdict block and all*), an `attachment` of
  `type: hook_blocking_error` (the capture-then-block path's own text), and assistant `message`
  records. **A "most recent verdict-bearing candidate" rule over the raw record stream
  therefore preserves the parent's prompt or the hook's own block message**, and the existing
  case (c) does not describe this: the contamination sits in records the reviewer never
  authored. Non-assistant records are excluded **by record shape, before any content is
  examined**. Case (c) extends to name prompt-echo and hook-attachment records explicitly.

  **(ii) The selected record is tied to the agent under stop.** Records carry `agentId` and
  `isSidechain`; the payload carries `agent_id`. The selected record's `agentId` must equal the
  payload's `agent_id`, with a named refusal when it does not. Without this, a mis-derived path
  fails as a *wrong-but-plausible report* rather than as a refusal — which inverts NFR5's
  stated degradation order and defeats FR6's artefact-level attribution by operating beneath
  it.

  **(iii) `agent_transcript_path` is the sole permitted source; `transcript_path` is never a
  fallback.** FR1's enumeration contains both. `transcript_path` is the **parent session**
  file — measured at 4–28 MB — and holds every reviewer's output for the session. Under FR7's
  fail-open discipline, treating a missing or unusable `agent_transcript_path` by reaching for
  `transcript_path` is locally reasonable and globally catastrophic: cross-reviewer capture
  carrying correct run attribution. Absence is a named reported condition, never a substitution
  trigger.

  **What this buys and what it costs.** Structural selection becomes *possible* here in a way
  it was not over payload keys, which is the one respect in which this branch helps FR3. But
  the structure is **observed in this build, not documented** — the best-practice corpus covers
  `SubagentStop` and its matcher and nothing about transcript record schemas — so per NFR3's
  own third bullet it may not be called harness-guaranteed. FR1's record names the build it was
  observed on, and NFR3's assertion (ii) is what carries the claim at runtime.
  Three cases need a stated answer, because the existing block path creates the first on every
  changeset round: **(a)** two or more verdict-bearing candidates — Task 162's correction
  block legitimately produces an original and a correction, and picking the wrong one silently
  preserves the superseded report; **(b)** zero verdict-bearing candidates; **(c)** a verdict
  block quoted inside reviewer prose, which last-block-wins handles *within* a message and
  says nothing about *across* messages.
  *Acceptance*: the design states the rule and its answer to (a)–(c); the most recent
  verdict-bearing candidate is the defensible default, matching the existing upgrade
  semantics. A test drives the two-candidate case and asserts which one is preserved.

- **FR4 — Parent-visible cost: an absolute turn clause and a budgeted byte clause.** The two
  halves are ranked differently on purpose.
  - **Turns (absolute)**: the number of **sampled reviewer turns** per report must not exceed
    today's. A turn is the expensive unit.
  - **Bytes (budgeted)**: the per-reviewer parent-visible result stays bounded and small — not
    the report body. This is an R4 concern and does **not** outrank R3: a simpler correct
    mechanism that costs more bytes is not excluded by this clause, it is scored against the
    budget. The budget and its precedence are stated numerically in the design.
  - **"Parent-visible" is defined, because leaving it undefined makes AC4 passable while the
    property fails.** It means **every byte the parent's context receives for that reviewer**:
    the hand-back message *and* the tool result, not the acknowledgement line alone.
    `c-design-plan.md:357-358` currently reads it the narrow way and claims "≤ 512 bytes"
    against a baseline of "today's acknowledgement line (~80–120 bytes)" — a figure the
    measured ~47 KB per round refutes, and which AC4 as written would nonetheless pass. That
    correction is owed in `c-`.
  - **No branch in play reduces this.** Branches A, B and C all change what lands *on disk*;
    none changes what hand-back carries into the parent. If no in-scope mechanism can move the
    measured 19× overshoot, that is an **owner decision** to take explicitly, not a gap for the
    plan to leave implicit — it is one of the two properties the owner named.
  *Acceptance*: **the current baseline is recorded first, as a numbered step before any
  mechanism change** — acknowledgement-line bytes and sampled turns per report, measured, not
  estimated. The post-change measurement is then compared against that recorded baseline
  against a stated numeric threshold. "Same order" is not a threshold.

  Binds the **changeset** family; see Scope below for why the plan family's byte clause is
  different in kind.

- **FR5 — The three properties the current mechanism guarantees survive, and the live round
  is gated.** Each is pinned by a test today, so "the suite stays green" carries most of this;
  what is *not* carried is the prose the design owes and the live-round evidence.
  - **Run attribution**: a straggler from another run is still refused
    (`t/subagentstop-changeset-review-capture.t:659-667`), and obtaining a report must not
    require a resume producing `attribution unavailable (malformed)` /
    `run-attribution: ledger-absent` — reproducing the workaround's cost in the fix is failure.
  - **Absence stays detectable**: a launched-but-unproduced reviewer still yields a `missing:`
    line, and "unreadable" stays `error` rather than also `missing:`
    (`t/security-review-classify.t:307,343-344,428-430,662-663`). The design must **restate in
    prose what a missing artefact means** under the chosen mechanism and how the closure gate
    reads it — if the producer moves, that meaning moves with it.
  - **Monotonicity**: an existing artefact is replaced only by a genuine improvement
    (`t/subagentstop-changeset-review-capture.t:507`; hook `:382-397`). A mechanism that can
    overwrite a complete report with a weaker one trades this task's bug for Task 277's.
  *Acceptance*: those tests pass unchanged, or their replacements assert the same three named
  properties in the new mechanism's terms; the design carries the missing-artefact prose; and
  a live round shows `run-attribution: ok`.
  **The live round is gated, not anecdotal**: one round of five sampled agents is not
  repeatable evidence. Pass condition is **all five reviewers terminal on a named round**. A
  partial round is re-run **once**; a second partial is a failure, with the shortfall recorded
  rather than reworded.

- **FR6 — No new attribution, location or run-identity mechanism, and both consumers are
  named.** The artefact location stays spelled in one place
  (`CWF::Common::review_report_path`); run identity stays the ledger + run-marker vocabulary
  of Tasks 273/277; classification stays with `CWF::SecurityReview::classify_message` read by
  the parent-side classifier. The scratch artefact has **two** consumers, and the second is
  `.cwf/scripts/command-helpers/review-report-preserve` — the sole producer of the committed
  preserved report, which reads through the same `review_report_path`, is byte-exact, and
  depends on a TTL-exempt run-marker read. If production moves, that helper's assumptions
  (source path, `0600`, dating, closed cause vocabulary, exit 3) move with it.
  *Acceptance*: no second run-identity scheme, no second anchored artefact pattern, no caller
  constructing the path from parts; and `review-report-preserve`'s contract is shown preserved
  or updated in step.

  **Conditional on Branch B: the transcript read and the selection rule live in a testable
  `CWF::` module, not in the hook body.** Before this task the hook read four stdin fields and
  wrote one. Branch B would have it canonicalise a payload path, derive and apply a containment
  anchor, correlate record identity, open `O_NOFOLLOW`, iterate a JSONL file under bounds,
  select structurally with stated answers for three cases, and emit distinct diagnostics for
  two assertion classes — all fail-open, inside a hash-registered `0500` control. The
  best-practice corpus lists "the automation is complex enough to warrant a skill or command
  instead" as a case where a hook is *not* the right home. The **trigger** must remain the hook
  (nothing else fires at subagent stop), so this is not an argument to move the mechanism; it
  is an argument about where the code lives. The hook body stays thin dispatch, mirroring this
  requirement's existing one-place-per-concept discipline, and `c-` states in one line why the
  hook remains the right trigger under that test. This is also a direct R3 consideration: the
  step change in hook complexity is itself part of what Branch B must be argued against.

- **FR7 — Fail-open is preserved, and the loop bound is re-derived rather than inherited.**
  No failure path may trap a reviewer subagent: every one allows the stop and exits 0. If the
  chosen mechanism alters either coupled loop guarantee — `stop_hook_active`, or the monotonic
  "block only behind a write that happened" rule — the terminating bound must be re-derived in
  the design and pinned by a test, not assumed to carry over.
  *Acceptance*: the design states the bound and its argument; a test drives the worst-case
  chain with `stop_hook_active` never set and shows it terminates
  (today's equivalent is TC-M5).

- **FR8 — Every path the hook opens is the hook's own, and no environment variable gains path
  authority.** Today the hook takes four stdin fields, none of which is a path, and reads no
  environment variable at all. If the chosen source is a file named in the payload, that is a
  hook-input path becoming load-bearing for the first time: it must be canonicalised,
  containment-checked (`CWF::Common::path_contained`) and opened `O_NOFOLLOW` before any read.
  The scratch base stays EUID-derived per `.cwf/docs/conventions/tmp-paths.md`; no `$TMPDIR`
  or other environment value may steer it (FR4(d)).
  *Acceptance*: a test feeds a payload path pointing outside the run directory and shows it is
  refused, not read; no new environment read appears in the changeset.

  **Conditional on Branch B (see FR1).** If the transcript branch is taken, the clause above
  stops being hypothetical and four things bind that are not yet settled. Branch C reaches none
  of them, which is part of what FR1 requires be argued.

  **(i) The anchor's derivation is named, because the only permitted one has no in-tree
  precedent.** `path_contained` is not missing a primitive — it takes any base
  (`.cwf/lib/CWF/Common.pm:196-205`) — it is missing a *derivation*. The layout is already
  recorded in this repository and `c-` starts from it rather than rediscovering it:
  `.cwf/docs/fork-prompt-cache.md:59-60` records one JSONL transcript per session plus one per
  subagent under a `subagents/` subdirectory of the session directory. The root is
  `<home>/.claude/projects/<dashified-cwd>`, which leaves three candidate sources for `<home>`
  and this requirement rules out two: the payload's own `cwd` or `transcript_path` (circular —
  the value under check cannot supply its own anchor), and `$ENV{HOME}` (an environment value
  gaining path authority, forbidden above under FR4(d)). **The passwd database via
  `getpwuid($>)` is therefore required** — euid-derived, consistent with
  `.cwf/docs/conventions/tmp-paths.md`. This is stated here rather than left to `c-` because
  **every existing home-derivation site in this tree uses the forbidden one**:
  `.cwf/scripts/hooks/pretooluse-bash-tool-check:107`,
  `.cwf/scripts/command-helpers/tool-check-seed:303`,
  `.cwf/scripts/command-helpers/tool-check-seed:382`,
  `.cwf/scripts/command-helpers/best-practice-resolve:130-131`. The sibling a designer reaches
  for is precisely the one this requirement prohibits — the same clone-the-sibling failure this
  task already committed once against FR8, recorded in Lessons Learned below.
  **The anchor is narrowed to this project's own transcript directory**, not
  `.claude/projects/` at large: the wider base admits every project's and every session's
  transcripts, which is the "wide enough to admit any path" case AC1b refuses. The
  project segment derives from `find_git_root()`, never from the payload's `cwd`.

  **(ii) Containment and `O_NOFOLLOW` do not compose for free.** `path_contained` resolves its
  candidate through `Cwd::abs_path`, so containment is decided on the **symlink-resolved
  target** — and the file is then opened again, where `O_NOFOLLOW` guards only the final
  component. Resolve-then-open is check-then-use unless the design states the ordering that
  closes it. It may not be assumed to follow from using both primitives.

  **(iii) `owned_and_private` is necessary but NOT sufficient here, and its own contract says
  so.** The measured anchor is `drwx------ matt matt` with every `*.jsonl` inside it
  `-rw------- matt matt` under a `0077` umask — so the check passes for **every** transcript in
  the tree: every other session, every other agent type, and equally any `0600` file the
  parent's own model wrote there. It is uniformly true across the entire candidate space and
  therefore discriminates nothing. Worse, `CWF::Common::owned_and_private`'s header states
  outright: *"NOT SUITABLE FOR $HOME OR ANY PATH THE PROGRAM DID NOT CREATE"*
  (`.cwf/lib/CWF/Common.pm:234-237`) — and a harness-written transcript is exactly a path this
  program did not create. Citing it as the provenance control is contrary to the function's
  documented contract. It stays as a **precondition**; the property actually wanted — *this
  file is this reviewer's turn* — is carried by FR3(ii)'s identity correlation against
  `agent_id`, plus the existing ledger. AC6's provenance clause is not dischargeable by
  `owned_and_private` alone.

  **(iv) Provenance, not just location.** The hook becomes a reader of a file it did not
  create, the same inversion FR9 flags for the producer branch arriving by another route:
  existence at a payload-named path must not stand as proof of authorship. A file failing the
  combined check is a named reported condition, not a consumed one. FR5's "missing means it did
  not produce" depends on this holding.

- **FR9 — Reviewer-as-producer is a closed branch, not an open option.** It was investigated
  and ruled out on the record:
  `implementation-guide/243-feature-reviewer-writes-its-own-report/c-design-plan.md` § D0
  records three verified in-tree findings — `CWF::ToolCheck`'s 64 KiB command cap makes an
  allow-on-match AgentScope **deny** exactly the largest reports; rules carry no `agent_type`,
  so a grant cannot be scoped to one reviewer; and a checked-in narrowing layer is capped at
  `observe`, so the grant would be live with its narrowing inert. § D3 already fixes the
  "writer owns the path, reviewer supplies no component" rule. The mechanism that shipped
  instead — capture-then-block re-emit — is the one now failing.
  **The read-only reviewer is therefore the preferred mechanism.** Taking the producer branch
  requires (i) a **recorded owner decision**, not the design's own judgement that a blast
  radius is acceptable, and (ii) all three D0 findings discharged explicitly, plus
  reconciliation with `.cwf/docs/conventions/subagent-tool-selection.md` for the grant itself.
  Should that branch ever be taken, two properties bind and they are **different** properties:
  - **Location** — no stdin-derived or reviewer-derived component reaches the artefact path;
    `agent_type` from the harness matcher is a legitimate verifier-side input, reviewer-supplied
    lens identity is not. *Testable, and this is what the acceptance covers.*
  - **Provenance** — the hook becomes a reader of a file it did not create, so existence at a
    predictable path must not become proof of authorship. The read-back asserts owner and mode
    (`CWF::Common::owned_and_private`), and a file failing that check is reported as a named
    condition, not consumed. Otherwise FR5's "missing means it did not produce" inverts into
    "present means it did".
  - **Verdict** — classification stays with the parent-side classifier reading the artefact. No
    reviewer-supplied disposition token is read from the stop payload. Stated as its own clause
    because a path test cannot establish it.
  *Acceptance*: reviewer-derived path data shown inert by test; ownership/mode asserted on
  read-back with a named refusal; no disposition token read from reviewer output.

- **FR10 — The contract's documentation homes are updated in the same commit.** The capture /
  re-emit contract is single-sourced in three places that a source change falsifies, and none
  is covered by manifest registration:
  - `.cwf/docs/workflow/stop-hooks-framework.md` § "SubagentStop hooks" — states in prose that
    the hook writes `last_assistant_message` verbatim, plus the monotonic rule, the
    capture-above-block ordering and the block-gated-on-write rule.
  - `.cwf/docs/glossary.md` §§ `acknowledgement`, `preserved report` — whose own text warns
    that a second name for it anywhere is how a contract drifts.
  - `.cwf/docs/glossary.md` § `launch ledger` (`:505-510`) — **conditional on Branch B**. It
    records that "parsing the session transcript depends on an undocumented file format" was
    one of two alternatives *rejected on their merits* when run attribution was designed.
    Taking the transcript branch does not silently reverse that: the rejection was about the
    **session** transcript as a source of **run identity**, where this would use the
    **per-agent** transcript as a source of **content**, with run identity still coming from
    the ledger per FR6. **The format-risk half of the rejection still applies and is accepted
    rather than answered**, priced by NFR3(ii)'s content-shape assertion. That reconciliation
    is recorded in this file so the decision is reopened explicitly, not by omission — and the
    glossary section is updated in step.
  - `.cwf/docs/fork-prompt-cache.md` — **conditional on Branch B**, on two counts. `:59-60`
    records the transcript-tree layout FR8's anchor derives from, so the fix makes this file
    load-bearing. `:81-92` is a standing fence aimed squarely at this case: *"This method is
    for a human to run, not an agent"*, and "Any automation must emit only the numeric `usage`
    counters — **never transcript text**, headings, prompts, or paths from inside the corpus".
    A hook reading transcript text and writing it to disk collides with that head-on. The
    narrowing that may make it admissible — a **per-agent** transcript, **this project only**,
    bytes going to a `0600` artefact rather than into any agent's context — must be stated in
    the requirement and the fence updated to match. It may not be left to read as an oversight.
  - `.cwf/docs/skills/cwf-agent-shared-rules.md` §§ "What happens to your report" / "If you are
    asked to re-emit" — linked by every reviewer agent definition.
  Plus the hook's own header comments, which carry the coupled-loop-bound argument.
  *Acceptance*: each file named above is either updated in the changeset or shown unaffected,
  explicitly. This is the `docs/conventions/design-alignment.md` audit.

### Scope — the plan family

The defect and its fix live in **one** hook, shared by both reviewer families, so FR2, FR3 and
FR5–FR8 bind both: preservation is a shared mechanism and fixing it for one family only would
be an artificial split.

FR4 binds the **changeset** family only, and this is what is achievable, not a convenience.
The plan REDUCE synthesises findings from the report bodies, so those bodies enter the
parent's context through a `Read` whatever happens; the property available there is not paying
for them *twice*. Stated so a later reader does not read FR4's silence as an oversight.

**Out of scope, and named**: whether the plan family should also get the block-and-re-emit
correction the changeset family has. That is the sibling BACKLOG entry ("Plan-family review
capture has no re-emit…", Very High), and it is a different question — it asks what to do when
a reviewer produced *no* report, where this task asks which of several existing strings is the
report. It also loses on its own terms: it re-reads the same string the hook already reads, so
it does not converge when the divergence is hand-back versus final message, and a re-emitted
report *becomes* the final message the parent is handed, buying FR2 by failing FR4. If FR1's
evidence makes the sibling entry moot, that is recorded as a finding for it, not folded in here
without an owner decision.

### Measured instances

The defect reproduced **during this task's own requirements review**, on the plan family, with
`run-attribution: ok`: of five reviewers that each delivered a complete multi-finding report,
`misalignment` captured **17 bytes** and `robustness` **49 bytes**, both classifying `error`;
the other three captured full reports (4.4–8.4 KB). Run key `8297181456d5-1789925550`. Two of
five lost, in the round whose subject is the loss. Earlier instances: Tasks 275.1
(requirements + design), 275.2 (requirements; design 4 of 5 lost), 275.3 (requirements, 5 of 5).

**Instances #9–#13 — the probe round, and the first with the payload recorded beside them.**
Five changeset reviewers, all five terminal, all five capturing an acknowledgement rather than
a report: 358, 17, 17, 17 and 330 bytes. These differ from every earlier instance in
evidentiary weight, because the stop payload was recorded alongside each one and shows no
other key held the report. Earlier instances establish that capture takes the wrong string;
these establish that **no right string was on offer**.

**Instances #14–#17 — this round's own requirements review, and the worst ratio recorded.**
Five plan reviewers, all five returning complete multi-finding reports, `run-attribution: ok`,
run key `abc73575927b-1789980012`: **four of five captured an acknowledgement** (411, 413, 415,
415 bytes — header plus acknowledgement) and classified `error`. Only `best-practice` preserved
its report (9320 bytes). The four lost reports are the ones that produced the findings this
very revision applies: the containment-anchor derivation, the vacuous ownership check, the
contaminated candidate set, the undefined byte budget, and the unargued branch choice.
**The evidence for the fix survives only in the session context and the agent transcripts** —
which is precisely the disk-side failure FR2 exists to stop, demonstrated against the document
specifying it. Hand-copying is refused here as everywhere in this task: it carries no run
attribution.

**FR4's parent-visible cost, measured in the same round, and it is failing.** Roughly 47 KB of
report prose entered the parent's context by hand-back across the five reviewers — against an
intent of the order of 512 bytes per reviewer, about **19× over**. This is the second of the
owner's two named properties, and it is measurably red today rather than merely unfixed. AC4's
baseline is therefore already partly taken; `d-` records it as a numbered step regardless,
because a number gathered in passing is not a controlled measurement.

### User Stories
- **As a task author** I want a review round I actually ran to close its phase **so that** the
  closure gate refuses rounds that did not happen, rather than rounds whose evidence the
  capture path mislaid.
- **As a task author** I want five reviewers' reports preserved without their bodies landing in
  my session **so that** the subagent pattern's "leaves behind: only its report" claim is true
  of the session as well as of the disk.
- **As a reader of the archaeological record** I want the preserved artefact to be the
  reviewer's reasoning, not "report written to …" **so that** the next phase's reviewer
  receives a `prior_lens_review` that teaches it something.
- **As the maintainer** I want the artefact to stop depending on which message shape a model
  chose **so that** this fix does not have to be re-litigated the next time a harness build
  changes how subagents hand back.

## Non-Functional Requirements
Stated here only where they add something the FRs do not. Properties already fixed above
(one capture rule in one file, monotonicity, fail-open, symlink discipline, the permission
ceiling) are not restated: a requirement stated twice can be satisfied in one place and drift
in the other.

### Performance (NFR1)
- The hook stays a bounded per-stop operation, with no scan whose cost grows with session
  length.
- A source being appended to concurrently must tolerate a truncated trailing record by
  failing open, not by mis-capturing it.

**Conditional on Branch B (see FR1) — reading a transcript.** An earlier revision of this
section required a **whole-file byte cap** sized to "exceed the largest observed report by a
stated margin — reports run 40–60k characters". That framing is superseded on three counts and
is recorded here only so a later reader does not reinstate it:

- **The number was wrong.** The file to be read is the transcript, not the report: measured at
  **560877 bytes** for one reviewer, with a four-file sample spanning **333490 to 958771
  bytes**. Sizing against report length understates it by an order of magnitude.
- **A whole-file cap re-creates this task's own bug at a threshold.** The report sits near the
  **end** of the transcript — in the sampled files, the verdict-bearing assistant records are
  at lines 110–121 of 124. A cap applied from the front loses the report outright; one applied
  from the end can cut a long report mid-body. Since hitting the bound is fail-open, the
  consequence of an undersized cap is a lost report: the very defect under repair, differing
  only in that it is loud. Any retained cap must state **which end it applies from** and size
  itself against a distribution, never a single observation — the standard FR5 already imposes
  elsewhere in this file ("one round of five sampled agents is not repeatable evidence").
- **Record-wise reading removes the cliff entirely.** JSONL is the ideal case for
  `while (my $line = <$fh>)`; slurping is reserved for known-small input. The requirement is
  therefore **bounded resident memory, not a bounded file read**: a streaming scan is O(file)
  in time but O(record) in memory, and no transcript size can lose a report. Bound the
  **per-record length** and the **record count**; keep "hitting a bound is a reported
  condition" (diagnostic, fail-open, never a silent partial capture) for the per-record case.

**The growth is better-behaved than this section feared, and that is worth stating so the
bound is not over-built.** `agent_transcript_path` is per-agent — verified: one file per
subagent turn, not appended to across the session. The prohibited case, a scan whose cost grows
with session length, does not arise on this source. What grows is with one reviewer's own turn.

### Usability (NFR2)
- A failure to preserve stays visible in the turn it happens: `[CWF] WARNING:` on STDERR for
  the non-write and destructive classes, `.cwf/changeset-review-capture.log` for the record.
  Fail-open must not become fail-silent.
- The diagnostic names *why* preservation did not happen in terms the owner can act on,
  keeping the per-cause tokens Task 273 introduced (`absent`, `expired`, `legacy`,
  `malformed`, `foreign-run`) rather than collapsing them.

### Maintainability (NFR3)
- **The chosen source is pinned by an assertion, not by recorded evidence.** Recorded evidence
  pins what was true once and cannot detect drift — which is the whole reason FR1 exists. The
  assertion must fail loudly and diagnosably when what it names is absent or renamed, while
  still failing open per FR7. Recorded evidence remains acceptable only for surrounding
  behaviours no assertion can reach.
- **Conditional on Branch B (see FR1): that becomes two assertions of different kinds.** The
  source is then not a payload key but a **file at a path named by** one, and one assertion no
  longer covers it: **(i)** `agent_transcript_path` is present and is a path — a key-shape
  assertion; and **(ii)** the report is locatable within the file it names — a *content-shape*
  assertion the original wording does not reach at all. Both fail loudly and diagnosably, both
  still fail open per FR7, and **they must not be collapsed into one diagnostic**: (i) red
  means the harness renamed a key; (ii) red means the transcript format changed underneath us.
  A single "could not get the report" token tells the maintainer nothing about which happened,
  and NFR2's per-cause discipline applies here as it does to the existing vocabulary.
  **(ii) is also where this branch's format risk is priced** — see the reconciliation in FR3.
- No behaviour of the harness is claimed on the authority of documentation that does not cover
  it. **This binds FR3's structural-selection argument directly**: the transcript record schema
  is undocumented in the corpus, so it is "observed in this build", never "guaranteed".
- No behaviour of the harness is claimed on the authority of documentation that does not cover
  it.

### Security (NFR4)
- **FR4(c) prompt injection**: reviewer output is untrusted. It may not reach a path, a shell,
  or a block-decision `reason` other than as the existing fixed literals. Any widening of how
  much reviewer-adjacent text is scanned for a verdict block must be argued against the
  standing quoted-verdict-block hijack entry, not adopted silently — and this is what FR3's
  "structural, not content-sniffing" clause exists to bound.
- If reviewers were ever to gain a write capability, the grant's blast radius is stated — but
  per FR9 that is a disclosure duty *on top of* an owner decision, never a substitute for one.

### Reliability (NFR5)
- Degradation order on failure: preserve nothing and say so loudly, rather than preserve
  something unattributable quietly.
- No round's evidence is manufactured to get past the closure gate. The refusal is the feature.

## Constraints
- POSIX, core Perl only; `use utf8;`; `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`.
- **The hook and any contract file the fix relies on are hash-registered**, and
  `.cwf/security/script-hashes.json` is refreshed in the same commit. Recorded permissions are
  a ceiling and stay owner-bit-only; artefacts stay `0600`. The rule and its rationale live in
  `.cwf/docs/conventions/hash-updates.md` — cited, not restated.
- **Registrations, not scripts, load at session start.** Hook *registrations* in
  `settings.json` and agent definitions are fixed for a session; hook *scripts* are re-read
  from disk at execution time, which is why Task 239 probed by instrumenting an
  already-registered hook with no session boundary
  (`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:46-54`).
  The hook under change here is already
  registered, so FR1's probe plausibly needs no fresh session. **The bill for that technique is
  stated with it**: it ran a hash-recorded `0500` security control in modified form, turning
  `cwf-manage validate` red for the probe window, and nothing verified the instrumented guard
  still blocked. `d-` chooses between the session boundary and that integrity-signal cost
  explicitly; neither is inherited by default.
  **Vindicated, and it was ignored.** "FR1's probe plausibly needs no fresh session" was
  correct: the probe fired in the session that registered it, and the fresh-session blocker
  recorded in `f-` and `g-` never existed. A constraint stated here, in this file, was not
  read by the phases downstream of it — which is a process finding, not a requirements one,
  and is recorded as such in Lessons Learned. The constraint itself stands unchanged.
- Tests must not write into the live scratch dir (Task 272 destroyed five real reports that
  way); `$CWF::Common::SCRATCH_BASE` is localised.
- Hand-copying a report into the run directory is refused as a recovery at any point in this
  task: it carries no run attribution.
- Single-developer project; no multi-writer or backward-transition handling is in scope.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — **No.** One hook, its tests, and its contract prose.
- [ ] **People**: >2 people on different parts? — **No.** Single-developer by design.
- [ ] **Complexity**: 3+ distinct concerns? — **Borderline**, unchanged from `a-`: three
      properties of one mechanism, not three deliverables.
- [ ] **Risk**: High-risk components needing isolation? — **Yes**, and FR1 is the isolation.
- [ ] **Independence**: Can parts be worked separately? — **No.** Everything is downstream of
      FR1's outcome.

**Verdict**: unchanged from `a-` — 1 clear signal, 1 borderline, below the 2+ threshold.
Proceed undivided. FR9's closure of the producer branch narrows the task rather than widening
it, so the "revisit if FR1 returns absent" caveat from `a-` now reads: revisit only if the
owner reopens the D0 branch.

## Acceptance Criteria
- [ ] **AC1** (FR1): The structural payload record is in `c-design-plan.md` — key set, value
      shapes, presence/absence per key, fences neutralised, session/transcript/cwd elided — the
      raw payload stays in scratch, and the chosen source cites the record. **The evidence
      exists (FR1, measured); this criterion is met only when it is written into `c-`.**
- [ ] **AC1a** (FR1): `c-` answers `c-design-plan.md`'s question 6 by measurement — the
      hand-back tool's registered name, payload shape, and whether it carries `agent_id` — and
      argues Branch B against Branch C on the record. **AC1b–AC1e below are conditional on
      Branch B being chosen and are inert otherwise.**
- [ ] **AC1b** (FR8): `c-` names the containment anchor and its derivation —
      `getpwuid($>)`-derived home, project segment from `find_git_root()`, never `$ENV{HOME}`
      and never the payload's `cwd`. Tests show: a payload path outside the anchor refused; a
      hostile `$HOME` leaving both the anchor and the refusal decision unmoved; and the
      resolve-then-open ordering stated rather than assumed. An anchor wide enough to admit
      another project's or another session's transcripts does not satisfy this.
- [ ] **AC1c** (NFR3): Both assertions exist and fail **separately**, each with its own
      diagnostic token, each failing open — key-shape (`agent_transcript_path` present and a
      path) and content-shape (the report is locatable in the file).
- [ ] **AC1d** (FR3, FR8): Provenance is evidenced by **identity correlation**, not by
      `owned_and_private` alone — the selected record's `agentId` equals the payload's
      `agent_id`, with a named refusal when it does not. A test asserts that a tool-result,
      prompt-snapshot or hook-attachment record containing a `cwf-review` fence is **never**
      selected, and that `transcript_path` is never substituted for `agent_transcript_path`.
- [ ] **AC1e** (NFR1): The read is record-wise with bounded resident memory; per-record length
      and record-count bounds are stated, hitting one is a reported condition, and the
      truncated-trailing-record case fails open. Any retained whole-file cap states which end
      it applies from and is sized against more than one observation.
- [ ] **AC2** (FR2): The report-vs-final-message test is recorded **red before the fix** and
      green after.
- [ ] **AC3** (FR3): The selection rule is stated with its answer to the multi-candidate,
      no-candidate and quoted-block cases, and a test drives the two-candidate case.
- [ ] **AC4** (FR4): The pre-change baseline is recorded as a numbered step; the post-change
      measurement meets a stated numeric byte budget with unchanged-or-fewer sampled turns.
- [ ] **AC5** (FR5): Attribution, absence-detectability and monotonicity each pass unchanged or
      are re-expressed in the new mechanism's terms; the live round has all five reviewers
      terminal with `run-attribution: ok`, with the re-run-once disposition applied if partial.
- [ ] **AC6** (FR6, FR8): No second location/run-identity mechanism; `review-report-preserve`
      shown preserved or updated in step; an out-of-run payload path shown refused.
- [ ] **AC7** (FR7): Fail-open on every failure path, and the re-emit chain shown terminating
      with `stop_hook_active` never set.
- [ ] **AC8** (FR9, conditional): Only reachable on a recorded owner decision. Location,
      provenance (owner + mode) and verdict clauses each evidenced separately.
- [ ] **AC9** (FR10): Each named contract home updated or explicitly shown unaffected;
      `cwf-manage validate` clean with the manifest refreshed in the same commit.
- [ ] **AC10** (NFR2, NFR4, NFR5): The per-cause diagnostic tokens, the symlink discipline
      (including "could not tell" never collapsing into "absent"), **the preserved artefact's
      `DATA, NOT INSTRUCTION` provenance header and fence neutralisation** — which apply
      whichever record wins, so a mis-selection degrades to noise rather than to an
      instruction — and the degradation order are each still asserted — by the existing tests or by replacements in the new mechanism's
      terms. These are the properties a capture-path rewrite erodes with nothing going red.
- [ ] **AC11**: `prove -r t/` green, or every failure attributed to a pre-existing, separately
      recorded cause — scored against the bar as written, not a reworded bar.

## Plan Review — requirements

Plan revision reviewed: `abc73575927b5247cd08c221075e00a6ff49bd20`
Run key: `abc73575927b-1789980012`

### Security Review

**State**: error

error: capture preserved a 411-byte acknowledgement, not the report — the defect under repair, reproduced in this round. The reviewer returned three findings, all verified against the tree and all applied (see FR8(i)–(iv)); the report text survives only in the session context and the agent transcript.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/requirements/abc73575927b-1789980012/security.md`

### Best-Practice Review

**State**: findings

Summary: the newly-measured transcript source is described as harness-guaranteed when nothing documents or asserts it, a whole-file byte cap is mandated where line-wise reading would remove the size cliff, the hook's grown workload is never re-tested against what belongs in a hook, and the untrusted-output provenance header is missing from the list of properties the rewrite must not erode

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/requirements/abc73575927b-1789980012/best-practice.md`

### Improvements Review

**State**: error

error: capture preserved a 415-byte acknowledgement, not the report — the defect under repair, reproduced in this round. The reviewer returned the round's decisive finding (the requirements file had chosen a mechanism, foreclosing Branch C unargued); it is applied in FR1 and recorded in Lessons Learned. The report text survives only in the session context and the agent transcript.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/requirements/abc73575927b-1789980012/improvements.md`

### Robustness Review

**State**: error

error: capture preserved a 413-byte acknowledgement, not the report — the defect under repair, reproduced in this round. The reviewer returned six findings, five applied and one resolved against the security lens (see FR3(i)–(iii), NFR1, AC1e); the report text survives only in the session context and the agent transcript.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/requirements/abc73575927b-1789980012/robustness.md`

### Misalignment Review

**State**: error

error: capture preserved a 415-byte acknowledgement, not the report — the defect under repair, reproduced in this round. The reviewer returned three findings, all verified and applied (FR8(i), FR10's two added contract homes, the citation repairs); the report text survives only in the session context and the agent transcript.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/requirements/abc73575927b-1789980012/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**First pass** (superseded): no functional requirement discharged — all downstream of the
unfired evidence gate. The one requirement exercised in anger was **FR8** (no `$TMPDIR`
read), and this task's own first hook revision **breached it**, by cloning the PreToolUse
sibling's `state_dir`. Four of five lenses caught it independently; the fix switched to
`find_git_root()` + `scratch_parent($root)` and removed a third copy of the derivation.

**Second pass, after the probe fired.** FR1's evidentiary half is **discharged**: fifteen keys
enumerated, the report absent from all of them, the acknowledgement present in the one
text-bearing key in five of five records. The edits that followed are in the clauses
themselves (FR3, FR4, FR6, FR8, FR10, NFR1, NFR3, AC1a–AC1e) and are not restated here.

Two results are worth recording at this level because they are about the *task*, not about a
requirement:

- **FR4 moved from unverified to measured red** — ~19× the intended parent-visible bytes — and
  no branch in play reduces it. That is one of the two properties the owner named, and it now
  needs an explicit owner decision rather than an implicit gap.
- **This round's first draft chose a mechanism in a requirements file.** The probe's answer was
  written up as "the preservation source is therefore a file named in the payload", which
  silently settled a decision `c-design-plan.md:233-234` had already reserved ("if the probe
  returns Branch B, C is the alternative B must be argued against"). Four lenses then spent
  their budget enumerating that branch's costs — an anchor with no derivation, a vacuous
  ownership check, a contaminated candidate set, a bound sized on n=1, an undocumented format —
  and a fifth pointed out that none of them exists on the branch that was never argued against.
  The clauses are now conditional on Branch B and the argument is owed in `c-`.

## Lessons Learned
A requirement written against a known hazard still needs a test or a lens to hold it:
FR8 was stated here, read during implementation, and violated anyway, because the
violation arrived as inherited code rather than as new code. Cloning a sibling clones
its assumptions — review the clone against the *task's* requirements, not the
sibling's precedent.

**Requirements written against a branch that has not been taken yet are worth the words.**
FR8's file-named-in-the-payload clause and NFR1's growing-file clause were both written
speculatively, and both turned out to describe the actual design. Neither needed rewriting
when the branch was taken — one needed a gap closed, the other a number corrected. The cost
of writing them was low and the alternative was discovering both during implementation.

**A measurement answers a question; it does not choose a mechanism.** The probe was built to
settle one thing — is the report reachable from the payload — and it settled it. The drafting
error was to carry the answer one step further and write the successor mechanism into the
requirements, which both exceeded what the evidence supported and pre-empted a comparison the
design phase had explicitly deferred. The tell was available before any reviewer ran: `c-`
already contained the sentence reserving the decision. **When a gate fires, re-read what the
next phase said it would do with each outcome before writing anything down.**

**Reviewer convergence is a signal about the branch, not just about the prose.** Four
independent lenses producing four different objections that all turn out to be costs of the
*same* unargued choice is stronger evidence than any one of them. Findings that cluster on one
decision are worth reading as a verdict on the decision.

**The requirements file knew the blocker was false and nobody read it back.** The Constraints
section states that the hook under change is already registered and so needs no fresh
session. `f-` and `g-` recorded the opposite, closed thirteen test cases behind it, and the
retrospective repeated it. A constraint is only load-bearing if a later phase reads it;
nothing in the workflow made `d-` or `f-` re-read `b-`, and the phases that contradicted it
closed `Finished` regardless. This is the process defect, not a requirements defect, and it
belongs in the backlog rather than here.
