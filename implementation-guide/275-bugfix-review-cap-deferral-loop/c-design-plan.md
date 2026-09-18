# Review cap deferral loop - Design
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.1
- **Review Anchor**: 75a8456733d9b2714a62368d3dfeb32546b35296
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define architecture and design decisions for Review cap deferral loop.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D0 — What is already built, and what this design still changes

**This design is being re-run after its own implementation landed** (`008d575c`), and the
first revision of this re-run did not say so — it presented shipped components as new work
and left the genuinely unbuilt changes indistinguishable from them. Read literally, `d-`
would have re-planned code that exists and missed the four decisions that are real. The
disposition below is the correction, and every D entry is to be read against it.

| Decision | State against `008d575c` |
|---|---|
| D1, D2, D2a — halt, provisional bar, breach identity | **landed** (helper + `--halt`) |
| D3, D4, D4a, D4b — routes, in-phase, cross-check | **landed** |
| D5 — waiver as sibling heading | **landed**; its validator half is **amended** below |
| D6 — window in the section, passed in | **landed**, with a halt exemption D6 omits |
| D7 — breach record in the context block | **landed** |
| D8, D9, D10 — enforcement, relocation, closure floor | **landed**; D10 **amended** (D2) |
| D11 — discharge predicate superseded | **landed** |
| **D2 — halt refuses closure unconditionally** | **pending** — new this round |
| **D11a — `--clear` rewrites rather than deletes** | **pending** |
| **D5/D12 — reason guards at the disposition sink** | **pending** |
| **D12 — one locator, record-scoped identity-bound digest** | **pending** |
| **D13 — Task 223 residue sweep** | **pending** |
| **D14 — one section-extent function** | **pending** |

**Named so `d-` does not re-derive them**: `cwf-record-code-review-disposition` exists and
is registered at `script-hashes.json:413`; `code_review_disposition_set`/`_get`/`_clear`
are at `TaskState.pm:1424/1546/1597`; `waived` is already in `%REFUSE_VOCABULARY`
(`:2192`) with its `closure_refusal` clause (`:1096`); the glossary and
`.cwf/docs/sandboxing.md` already carry their entries.

**Two symbols this design names no longer exist.** `_has_deferred_code_review` was split
into **`_has_unreviewed_code_marker`** (`:2603`, returning the qualifier) and
**`_has_waived_code_review`** (`:2592`); the old name survives only in a historical
comment at `:2565`. Where D1, D2, D5, D6 and § Data Flow name the retired function, they
mean those two — which matters precisely because D12 collapses both through one locator,
and an implementer needs to know which functions are being merged.

### D1 — The loop is broken at its source, not at the anchor

- **Decision**: **No change to the review-anchor machinery.** `anchor_set`,
  `record_review_anchor`, its write-once guard and its `%ANCHORABLE` allowlist are
  untouched. The loop is broken by making `deferred` a state the phase reaches only
  when a human deliberately chooses it, and by giving the other two outcomes records
  that do not bar completeness.
- **Rationale**: the loop is `deferred` → `_has_deferred_code_review` bars
  `ROUND_COMPLETE` → `review_complete` false → `record_review_anchor` inherits the
  stale anchor → next phase's window is wider → breaches again. Today the state is
  entered **automatically** on every breach, so the loop is automatic too. Once entry
  is a human decision, the loop only runs when a human chose the deferral — which is
  the correct behaviour, not a defect.
- **Trade-offs**: this does not give a *retroactive* discharge any power. That is
  D4, taken deliberately. In exchange the change stays out of the predicate with the
  widest blast radius in the codebase, which `b-requirements-plan.md` § Constraints
  names as the constraint with the widest silent-failure surface.
- **Consequence for FR1**: FR1's *Constraint on the mechanism* — the forward,
  write-once anchor — is satisfied by never needing a narrowing write. **The one
  narrowing write the existing guard forbids is still forbidden, and this design does
  not ask for an exception.**

### D2 — The breach records a provisional bar, then halts

- **Decision**: on exit 2 the exec skill writes **`## Changeset Review — Code
  (Halted)`** carrying `**State**: halted` and the window block (D6), then **stops**
  and presents the FR3 account and the FR4 routes. It records **no disposition** — the
  bar is the recorded *absence* of one. Each route then **replaces** that section:
  review removes it, waive rewrites it as `(Waived)`, defer rewrites it as
  `(Deferred)`.
- **`_has_deferred_code_review` is widened to `\b(Deferred|Halted)\b`.** This is the
  one predicate change in the design, and it is one alternation in one regex.
- **Correction — an earlier revision of this decision was fail-open, and the reviewer
  was right.** That revision said "records nothing" and claimed a halted phase could
  not close because `ROUND_EVIDENCE_FREE` would fire. With the automatic `(Deferred)`
  write removed and nothing put in its place, an ignored halt would have given
  `$full == $seen`, no deferred heading, `ROUND_COMPLETE`, and the anchor advancing
  over unreviewed code — **strictly worse than today's behaviour** and a direct breach
  of AC18/NFR4. The provisional bar is what closes that.
- **The argument that correction rested on has since inverted, and the conclusion
  survives it.** It read: the doc review runs *before* the halt, so `$members` is
  non-zero and the evidence-free floor cannot fire. FR2 withdrew the doc review
  entirely, so on a breach **no lens runs and `$members` is zero** — the round now *is*
  evidence-free and the floor *does* fire. The provisional bar is therefore no longer
  the only thing standing between an ignored halt and a closed phase. It is still
  required, for a reason the first argument did not need: **the floor fires only when
  `$members == 0`.** A phase that ran a round early, committed more work, then re-ran
  and breached still carries the earlier round's lens sections, so `$members > 0`, the
  round is `ROUND_PARTIAL`, and partial closes.
- **And on that path the phase closes with the halt unresolved. This is a live fail-open
  and D2 previously mis-stated it.** An earlier revision of this bullet called the bar
  "the whole defence" there. It is not a defence against closing at all: the bar
  withholds `ROUND_COMPLETE`, which holds the **anchor** —
  `closure_refusal` is a separate question, and `REFUSAL_CODE_REVIEW_HALTED` is returned
  **only inside the `ROUND_EVIDENCE_FREE` arm** (`TaskState.pm:1047-1054`). `halted` is
  deliberately absent from `%REFUSE_VOCABULARY` (`:1079-1083`), so a `(Halted)` marker on
  a partial round reaches the configured layer and fires only if the project set
  `deferred` — which D10 leaves a knob. Verified against the source, not inferred.
  The consequence is this task's own bug, re-entered through its own fix: the phase
  closes, the anchor is held, the next phase inherits the stale anchor, its window is
  wider, and it breaches again.
- **Decision: a `(Halted)` marker refuses closure unconditionally.** The halt clause moves
  out of the evidence-free arm and is answered before the round is classified. A halt is
  by definition an unresolved state awaiting a human route — there is no round shape in
  which closing over one is correct, and making the refusal conditional on the round's
  evidence is what produced the hole. This is the only change to `closure_refusal`'s
  structure in this design, and it is narrowing: it can refuse closure where the current
  code allows it, never the reverse.
- **D10 is amended with it.** D10 declined to add `halted` to the unconfigurable floor on
  the ground that it "is barred by the marker predicate already". That conflates barring
  *completeness* with refusing *closure*; the landed comment at `TaskState.pm:2188` makes
  the same conflation and is corrected in the same change. `halted` still does not enter
  `%REFUSE_VOCABULARY` — it is not a policy a project configures — but it is refused
  structurally, above the configured layer, which is where a transient unresolved state
  belongs.
- **FR2 is still satisfied.** `halted` is not a code-review disposition; it is the
  structural record that the phase reached a breach and no route has yet been taken.
  No route under FR4 has been chosen, and nothing about the code has been asserted.
- **Resume behaviour**: a resumed session finds the `(Halted)` section, which bars
  completeness on its own, and **re-halts**. Absence of a route record never reads as
  a route taken — now enforced structurally rather than by hoping absence is noticed.
- **Trade-off**: the halt *prompt* remains skill text and is advisory. The **bar** is
  not: it is a recorded section a heading-keyed predicate refuses to close over, which
  the agent cannot self-certify past. That is the strongest backing available under
  NFR4, and D8 says why nothing stronger ships.

### D2a — Breach identity, and why the halt does not re-raise

- **Decision**: breach identity is **anchor sha + phase letter + production count**,
  recorded in the window block of whichever section is present. It resolves the
  requirements-phase open decision, which offered "anchor sha + phase letter + run
  marker" as a candidate — the run marker is rejected because it changes across
  re-invocations within one phase, which is exactly the case that must resolve to
  *one* breach.
- **How the skill uses it (NFR1/AC19)**: before halting, read the phase's existing
  `## Changeset Review — Code (…)` section, if any.
  - A `(Waived)` or `(Deferred)` record with a **matching** identity → the route was
    already taken. Do not halt; proceed.
  - A `(Halted)` record with a matching identity → same breach, resumed. Re-present
    the routes; do not treat it as a new breach.
  - Any record with a **differing** identity → the changeset moved. This is a new
    breach: rewrite the section as `(Halted)` and halt.
- **This is what makes the review route answer the breach**, which the ordinary lens
  sections alone cannot do (an under-cap phase writes those too). The identity lives
  in the section the route removes or rewrites.

### D3 — Three routes, three records, one helper

| Route | **Choose it when** | What happens to the code | Record | Anchor advances? |
|---|---|---|---|---|
| **Review** (default) | almost always — including when the size is justified. A large *correct* changeset is still worth reviewing; size is not a reason to skip. | reviewed now, at this size | `(Halted)` removed; ordinary `## <Lens> Review` sections | **yes** |
| **Waive** | the code is genuinely unreviewable-by-agent at this size *and* the task will not be split — e.g. a mechanical relocation you have inspected yourself. An accepted risk on a named window. | not reviewed; risk accepted, permanently | `(Halted)` → `(Waived)` | **yes** |
| **Defer** | **only when the task will actually be split.** Deferring without splitting is how the loop this task fixes was entered. | not reviewed; reviewed later, under the cap | `(Halted)` → `(Deferred)` | no |
| *(Discuss)* | you need more than the ≤20-line account before choosing | nothing yet | `(Halted)` stands | no — returns to the halt |

- **Decision**: the review route is the named default and needs **no new helper** — it
  is the five reviewers the phase would have run anyway, invoked on the primary `.out`
  already written. The waive and defer routes go through **one** new helper,
  `cwf-record-code-review-disposition`, a thin CLI over a new `CWF::TaskState` writer.
- **The "choose it when" column is required, not decorative.** A table of mechanisms
  with a named default is still a menu: skill text can implement it faithfully and
  leave the human with three options and no criteria. Selection criteria are what make
  it a decision.
- **Rationale (NFR2)**: the right thing is the cheap thing *because it is the thing
  with no extra step*. Reviewing costs one already-documented Bash invocation.
  Waiving costs a distinct helper call with a mandatory reason. The asymmetry is
  structural, not exhortative.
- **Why the waiver advances the anchor**: a waiver is an accepted risk, taken once,
  on a named window. Holding the anchor after a waiver would re-charge every later
  phase for a decision already made — the same loop, re-entered through the other
  door.
- **Why one helper and not two**: both routes validate the same reason text, bind the
  same digest, refuse the same malformed inputs and write into the same section
  family. Two helpers would be two copies of that guard set. `--waive` and `--defer`
  are mutually exclusive required-one flags.
- **Considered and rejected: drop `--defer` and leave the deferral as skill prose**,
  on the grounds that only the waiver advances the anchor so only the waiver needs a
  deterministic writer. Rejected because after D2 the defer route is not an *append*
  but a **replacement** of the `(Halted)` section, and it must carry the same window
  block that the halt recorded — so leaving it as prose means the skill hand-edits a
  section whose exact shape three predicates key on. The marginal cost of the flag is
  one branch; the marginal cost of a second hand-written shape is a silent
  mis-keying. The asymmetry the argument rests on is real and is recorded: a forged
  deferral only ever restricts, so it costs the forger alone.

### D4 — A discharge is in-phase, or it is unavailable

- **Decision**: the routes are taken **while the phase is open**, before its
  checkpoint commit. A disposition offered *after* the phase's checkpoint has written
  the successor's anchor is **recorded, and reported as non-narrowing under its own
  exit code (`4`)** — not exit 0 with a warning, which is the silent-no-op shape AC4
  refuses. The helper writes the record, says the window will not narrow and why, and
  does not touch the successor's anchor.
- **How the successor is resolved**: from the wf file's own path and the task's
  per-type phase set, via the same `next_wf_file` logic `cwf-checkpoint-commit`
  already uses — **not** from `--phase`. See D4a: `--phase` is a cross-check, never a
  path source.
- **Rationale**: this is the stated rule AC4 asks for. It is also the reason D1 needs
  no anchor change: the halt precedes the checkpoint by construction, so the ordinary
  path never produces a late disposition.
- **Trade-off, stated**: a phase already checkpointed with a deferral cannot be
  narrowed retroactively. The remedy is the one the deferral already names — a
  smaller changeset — not a correction of history.

### D4a — `--file` and `--phase` are cross-checked, never independently trusted

- **Decision**: the phase letter is **derived from the wf file** (its basename, and
  its `## Task Reference`), and `--phase` is required only so a mismatch can be
  **refused**. A mismatch resolves to neither input. The file path is confined to the
  resolved task's own directory; anything outside it is refused.
- **Rationale**: with two independent inputs and no cross-check, `--phase=f` against
  `--file=g-testing-exec.md` writes the record into one phase while D4's
  non-narrowing check evaluates the other, silently — and mislabels the `phase` field
  of the window block. Under NFR4's stated adversary that is the cheapest way to get
  a disposition recorded without the D4 warning. The precedent helper,
  `cwf-mark-off-record-evidence`, checks only `-f $file` and does not reconcile the
  two; this design does not inherit that gap.
- **Same confinement point as FR5's pointer rule**, arriving at the other end of the
  same helper.

### D4b — Route transitions after a record exists

- **Decision**: exit `3` ("already recorded") refuses a second write **of the same
  kind only**. The permitted transitions are:
  - `(Halted)` → any route: allowed, this is the normal path.
  - `(Deferred)` → review: allowed. The deferral was honest and the code is now
    being reviewed; the `(Deferred)` section is removed and the anchor may advance.
  - `(Waived)` → review: allowed, and **the waiver is not removed.** FR6 requires a
    waiver to survive a later real review with the discharge recorded alongside it,
    so the lens sections are added and the `(Waived)` section stays. The waiver rate
    stays honest.
  - `(Waived)` → waive, `(Deferred)` → defer: exit `3`.
  - `(Waived)` → defer, or `(Deferred)` → waive: exit `3`. Changing an accepted risk
    into a postponement, or the reverse, is a decision that deserves a human looking
    at the record, not a flag.

### D5 — The waiver is a sibling heading, not the off-record marker

- **Decision**: the waiver is `## Changeset Review — Code (Waived)`, written by the
  helper. It is **not** `off_record_evidence_set` extended.
- **Rationale**: the marker's own guard refuses to record on a round that is not
  evidence-free — it exists to stop pre-planting on a healthy phase. A cap breach
  produces a round that is *otherwise healthy*, so the marker would refuse exactly
  the case the waiver is for. Extending it would mean removing that guard, which is
  a strict weakening of a shipped control for an unrelated purpose.
- **What is reused, and how it must be EXTENDED — the validator is sink-specific.**
  `off_record_evidence_set`'s guard set (control characters, `\x{2028}`/`\x{2029}`,
  a leading `- **`, blank, 200 characters) was derived for a value interpolated into
  a `- **Key**: <value>` line inside `## Task Reference`. That is why the only
  structural token it bans is `- **`. **The new sink has a different grammar**: the
  reason is written at column 0 as its own body line, so the tokens that matter are
  markdown *block* openers, and none of them is currently banned. Two reachable
  consequences, both on the fence-aware scan every `TaskState` judgement depends on:
  - a reason of `~~~ split for reviewability` opens a fence (`fence_map` matches
    `\A[ ]{0,3}(~{3,})`), so the helper's own ```` ```text ```` opener falls *inside*
    it and does not close it — the file ends with an unclosed fence,
    `review_round_state` becomes `undecidable` and `anchor_set` croaks. A phase
    repairable only by hand.
  - if a later `~~~` rebalances parity, every line between reads as fenced, which can
    hide `## Changeset Review — Code (Deferred)` from `_has_deferred_code_review` and
    the lens headings from `_collect_review_states`. **That direction makes an
    unreviewed phase read complete and the anchor advance — exactly what NFR4
    forbids.**
  - a reason of `## Security Review` is a well-formed lens heading under
    `_collect_review_states`.
- **Therefore**: the route-record sink additionally refuses a leading fence delimiter
  (``` ``` ``` or `~~~`, at indent 0–3), a leading `#`, and a leading `**`. D5's
  structural-invisibility invariant is stated as covering **the record's whole body**, not
  only its helper-written heading — FR6's "keys on structure, never on reason text" is
  only true once the reason cannot *be* structure.
- **Correction — the guards compose at the call site; `_validate_reason` takes no sink
  parameter.** D5 previously said the shared private takes the sink's grammar as an
  argument. The landed code deliberately does the opposite and carries a block comment
  saying so — the three extra refusals are composed at the disposition call site
  (`TaskState.pm:1472-1483`), leaving the shared guard shared. The guard *set* is
  equivalent either way, so this is a placement correction, not a reversal of the
  protection. **It binds D12**: D12's two new refusals (`\Awindow `, `\Adigest `) belong at
  the disposition call site too. Added to the shared guard they would silently bind
  `off_record_evidence_set`, whose sink has a different grammar and for which those
  prefixes mean nothing — the exact class of error D5 exists to prevent, inverted.
- **The digest is computed inside `CWF::TaskState`, never by the helper**, from the
  same normalised lines the write is about to produce. `off_record_evidence_set`'s POD
  states the rule and gives the reason: a caller-computed digest describes the file
  *before* terminator normalisation and is stale on a CRLF file the moment it is
  written. The digest is **carried in the record** (see § Interface Design) — a claim
  to bind a digest that the record shape omits would be no binding at all.
- **Why the heading shape**: `_collect_review_states` matches `^## (.+?) Review\s*$`,
  which none of the three qualified headings satisfies — so none joins the lens tally
  (correct: none is a lens). `_has_deferred_code_review`, widened per D2 to
  `\b(Deferred|Halted)\b`, matches two of them and not `(Waived)` — so the halt and
  the deferral bar completeness and the waiver does not, which is D3's table.
  **No new terminal token enters `%REVIEW_TERMINAL`** (NFR3).

### D6 — The window record lives in the section, and is passed in, not recomputed

- **Decision**: the machine-readable window — anchor sha, phase letter, production
  count, cap, counted file count — is written into a fenced block in the
  `(Halted)`/`(Waived)`/`(Deferred)` section. There is no separate breach-record file.
  **The values are passed in, in one validated `--window=` argument taken verbatim
  from the breach output; the helper never re-derives them.**
- **Why passed in**: none of the sha, `P`, `C` or `n` is otherwise reachable from
  `--file`/`--phase`. A helper that re-derived them would be a second implementation
  of the cap arithmetic that `security-review-changeset` already performs — a parallel
  implementation by the dead-code audit's own heuristic — and would breach AC17 ("no
  new numstat pass") and NFR1 ("nothing new is walked"). **The helper is a transcriber
  of facts computed once, not a second computer of them.**
- **One home for `P` and the cap — already done, and the target section no longer
  exists.** This bullet previously said `security-review.md` § "Deferred code review
  (over-cap)" specifies the body as `cap exceeded: <P> production lines > <cap>`, to be
  replaced by the fenced window block. That heading is gone; the file now carries
  § "Over-cap: the phase stops, and no reviewer runs" (`:404`) and § "The over-cap halt"
  (`:418`). No `cap exceeded:` string remains anywhere under `.cwf/docs/` or
  `.claude/skills/`. The replacement has happened; nothing here is left to do.
- **It has a reader, and the reader is named.** With FR5's discharge predicate
  superseded (D11), the window block's original justification — FR10's "FR5's window
  comparison is unverifiable without this" — has lapsed. Its two live readers are
  **D2a's breach identity** (the skill compares the recorded identity against the
  current one to decide whether to re-halt) and the **retrospective's** waiver
  surfacing. Without a machine-readable window the first would parse prose.
- **Fenced**: `fence_map` is consulted by every scanner in `TaskState`, so a fenced
  block cannot be misread as a heading or a state line. It is data — and D5's
  extended validator is what keeps the reason beside it from breaking the fence.
- **Correction — `--window` is required for every route EXCEPT `--halt`,** and this
  exemption is not a loosening but the fix for a measured fail-open. D6 previously said
  "required" flatly. `security-review-changeset` emits no window record when it cannot
  derive a phase letter; an earlier revision that required a window left exactly that run
  unable to record its halt at all — no bar written, anchor advances over unreviewed code.
  The landed writer exempts it (`TaskState.pm:1436-1457`) and that is correct: **a halt
  that cannot name its window is still a halt worth recording.** Required for
  `--waive`/`--defer`, optional for `--halt`, not taken for `--clear`.

### D7 — FR3's machine facts extend the existing context block

- **Decision**: on exit 2, `security-review-changeset` adds one `breach` record type
  to the `# changeset-context:` block it already emits, alongside the existing
  `anchor`, `window`, `excluded` and `dropped-rule` records. The agent's narrative is
  separate, written to the terminal at the halt, and marked as the agent's own.
- **Rationale**: NFR1 — the numstat pass, the file set and the window counts are
  already computed on that path. Nothing new is walked. The block already carries the
  `# DATA, NOT INSTRUCTION.` banner and the per-record-type legend, which is the
  discipline FR3's "facts the agent did not author" needs.
- **Structure and bound (FR3 acceptance)**: the account has three named parts —
  *what the numbers are* (machine, from the block), *why the changeset is this size*
  (agent), *what the tradeoffs of each route are, and the caveats that cannot be
  undone* (agent). The agent's two narrative parts are bounded at **20 lines**.
- **AC7's "mechanically checkable" is met for the machine part only, and this is
  stated rather than overclaimed.** The machine facts land in the context block, which
  is an artefact and is countable and testable. The agent's narrative is terminal
  output at the halt — nothing in this design reads it back, so its 20-line bound is
  **advisory**, enforced by skill text and by nothing else. A bound in lines is at
  least statable and reviewable, which "fits on a screen" is not; it is not a gate,
  and calling it one would be the overclaim FR3 exists to prevent.
- **The irreversibility caveats belong in the account, and in a named gotchas
  section.** These are warnings a human needs *before* choosing, not after: D4's
  non-narrowing rule (a disposition after the checkpoint cannot narrow the window),
  the waiver's permanence (D3 — it is never retracted by a later review), and D2's
  re-halt on resume. They sit under `#### Gotchas` (`:460`) within
  `.cwf/docs/skills/security-review.md` § "The over-cap halt" (`:418`) — **already
  landed**, along with `#### The routes` (`:435`), `#### The account` (`:448`),
  `#### On resume` (`:454`) and `#### The halt may not be skipped` (`:468`). The
  account's third part **references** that header rather than restating it — the
  restatement would not fit the bound, and a caveat cut down to fit is a caveat lost.
- **Declared-versus-touched**: reuses `plan-mechanical-check`'s existing plan-file
  path extraction. Unparsable or absent declaration degrades to **"not stated"**,
  never to "matches" (FR3).
- **Not collapsed (FR7)**: the block continues to report the diff-body count and the
  production count as two numbers with two meanings. The breach record states the
  relationship in one line. The **task-doc discount** depends on the two differing and
  is unchanged. (The doc-scoped over-cap review was the other dependant; FR2 withdrew
  it, and the discount alone still requires the split — so the conclusion holds on one
  leg where it used to stand on two.)

### D8 — Enforcement: what is claimed, and what is not

- **Decision**: the shipped posture is **detection, not prevention**. The waiver is
  agent-reachable and the installed docs say so (FR11).
- **This corrects `b-requirements-plan.md` NFR4, which said prevention was
  unavailable.** It is available, in one configuration: a `PreToolUse` hook that
  refuses edits to `settings.json`, `settings.local.json` **and its own script path**,
  with that script located where the Bash sandbox denies writes. Established by
  measurement on 2026-09-09, six results, all by direct test. The measurements are
  evidence and belong in the backlog entry they seed; the two that change how the rest
  of this plan reasons are restated here because a citation would read as permission:
  - **Hook registrations are NOT session-cached.** Registering and de-registering both
    took effect in the same session. The asymmetry NFR4 relied on does not exist.
  - **The `Edit` tool is not sandbox-constrained.** It wrote `.claude/settings.json`
    when Bash could not. Do not reason about agent write-reach from the Bash sandbox
    alone; it understates it.
- **Three remedies weighed, not one.**
  1. *Relocate the hook script outside the repo.* Would hold — it closes the measured
     hole (the script was Bash-writable). Rejected as an install-layout change binding
     every adopter, out of this task's scope. **Backlog candidate.**
  2. *A `permissions.deny` rule on the hook script path and on
     `.cwf/security/script-hashes.json`.* This is the remedy the security sources name
     as standard, and it is **not** an install-layout change. **Measured, and it does
     not hold**: a deny rule takes effect immediately but was defeated by wrapping the
     command in `sh -c` on the first attempt, and the `Edit` tool rewrote
     `.claude/settings.json` even though the Bash sandbox denied writes to it. It is a
     speed bump, and the honest description of a speed bump is not "prevention". A
     related caveat, noted rather than relied on: on Linux the sandbox deny list is
     built at launch, so a path created later is not covered.
  3. *Ship detection only.* **Chosen.** FR8 makes the detection surface itself
     tamper-evident, which is the property that stops a silent defeat.
- **What this changes in the plan**: NFR4's "what was not measured" clause is
  discharged. NFR2 keeps its justification, which was never the untested negative —
  it is the owner's principle that an agent offered a cheaper correct route takes it.

### D9 — Relocated code is not discounted (open decision AC20, resolved)

- **Decision**: **no relocation discount.** Whole-file renames are already free —
  measured: git reports zero churn for a rename under intent-to-add. Code moved
  *between existing files* stays charged twice.
- **Rationale**: identifying it needs `-C` similarity detection across the whole
  changeset, whose result depends on a threshold. A threshold that is too generous
  silently lowers the gate, and a gate that is silently lower is worse than one that
  is honestly high. The owner's intent — moved code should not be charged as new — is
  better served by the halt itself: the human is now *told* the changeset is large and
  can see that it is a move, which is the judgement the discount was a proxy for.
- **This is the recorded measurement AC20 permits in place of a discount.** Silence
  would not have resolved it; this does.

### D10 — The closure floor stays a project knob

- **Decision**: `workflow.closure.refuse-on-states` keeps `deferred` as a configurable
  member. The unconfigurable floor is not raised.
- **Rationale**: raising the floor binds every adopter to a refusal they did not
  choose, to protect against a state that — after D2 — is only ever entered by a
  deliberate human decision. An adopter who deliberately defers and configures their
  floor accordingly is not making a mistake.
- **`waived` and `halted` against `%REFUSE_VOCABULARY`**, which is a closed set
  (`findings`, `error`, `capture-absent`, `deferred`) that `carp`s and drops an
  unrecognised token:
  - **`waived` is added to the vocabulary, off by default.** A project that wants
    closure to refuse on a waived code review should have the knob; without the
    addition it would configure one and get a warning. The floor is unchanged, so no
    adopter's behaviour changes unless they ask for it.
  - **`halted` is not added.** It is barred by `_has_deferred_code_review` already
    (D2), and it is by construction a transient state no project should want to
    configure around — it means "a decision is pending", not "a decision was made".

### D11 — FR5's discharge predicate is superseded, not deferred

- **Decision**: **no discharge predicate is built.** There is no `Discharged-by:`
  field, no confined-pointer test, and no window comparison. **The review route *is*
  the discharge**: the ordinary `## <Lens> Review` sections it produces already run
  through `_lens_corroborated`'s post-cutover branch, which already enforces every
  confinement FR5 asks for — repo-relative, no upward traversal, under this task's
  reviews tree at a well-formed run key, and tracked.
- **Why this follows from D1**: if the routes are in-phase (D4), no deferral is ever
  discharged retroactively, so there is nothing for a pointer to point at.
- **What lapses, named so `d-` does not build it**: FR5, AC8 (its six not-discharged
  cases), AC9 (the pre-cutover unavailability case) and AC16 (discharging no costlier
  than waiving — subsumed: the review route is now *cheaper* than waiving, since it
  adds no record at all). This is a **larger cut than D6's**, and leaving it implicit
  was the defect a reviewer caught: an implementer reading FR5 as live would build a
  confined-pointer predicate inside `_judge_round` — precisely the highest-blast-radius
  change D1 exists to avoid — with nothing in the design authorising a refusal.
- **FR5's cutover exception survives** as the § Constraints bullet: a pre-cutover
  phase has no preserved report, so it has no corroborable review. Not reachable in
  this task's own work.
- **This is an owner-level retirement of a requirement and five acceptance criteria**,
  recorded here for the owner to accept or reverse — not a design-phase liberty taken
  quietly.
### D11a — The discharge record: `--clear` rewrites, it no longer deletes

Four lenses converged on this in one round: the AC19a amendment was written into D11's
rationale and Data Flow and into **none** of the places that specify a mechanism, while
D2, D3's route table and D4b all still said the review route removes the section. The
design asserted both behaviours and built neither. Specified here.

- **Decision: reuse `--clear`.** `code_review_disposition_clear` (`TaskState.pm:1597`)
  exists and deletes the section today. It is changed to **rewrite the qualifier** through
  the existing `_disposition_render` path. No new flag, no new CLI branch, no second write
  path, no new exit-code row. The `--clear` name now describes clearing the *bar* rather
  than deleting the *section*, and its POD carries that.
- **Rejected: a fourth flag** (`--reviewed`). It adds another mutually-exclusive branch,
  another exit row, and another kind to exactly the grammar D12 exists to consolidate.
- **The qualifier is `(Reviewed)`, and it must be a first-class member of the grammar** —
  this is the part that fails dangerously if left to `d-`. It joins `$DISPOSITION_HEAD_RE`
  and D12's locator return set, because a qualifier outside them is invisible to the
  locator, to the duplicate guard and to D12's verification at reliance: a record
  asserting the code *was* reviewed, checked by nothing, standing exactly where the bar
  used to be. Worse, the next write would not find it, would append a second section, and
  `_disposition_locate` would report `<duplicated>` → halted — so a phase whose code
  genuinely was reviewed could never close.
- **What it is not**: not added to `%REVIEW_TERMINAL` (it is not a lens), and not matched
  by `_has_unreviewed_code_marker`'s alternation (it is not a bar). `_has_waived_code_review`
  must not match it either — it is evidence of review, not a substitute for it, and the
  lens sections written beside it are what `_judge_round` actually counts.
- **`%DISPOSITION_TRANSITION` gains it**: `halted → reviewed` and `deferred → reviewed`
  are permitted; `reviewed → *` is not, on the same footing as `waived` and `deferred`.
- **`--reason` is optional for `--clear`** and omitted in the normal case: the discharge's
  evidence is the lens sections, not prose. When given it is validated by the same path.
- **D3's route table, D2's route sentence and D4b are corrected with it.** D3's NFR2
  rationale is corrected too: it argued the right thing is cheap *because it has no extra
  step*, which is no longer true. The residual asymmetry is that waiving requires an
  authored reason and reviewing does not — that is still an asymmetry in the right
  direction, and it is the honest one.

### D11 — FR5's discharge predicate is superseded, not deferred (continued)

- **AC16's subsumption no longer holds, and D11 is amended rather than reversed.** It
  read: the review route is cheaper than waiving *because it adds no record at all*.
  FR5's new acceptance (AC19a) requires the review route to **record the discharge**,
  for the reason security gave — the cheapest route out of a halt must not be the one
  that erases the evidence a breach happened, or the waiver rate stays honest while its
  denominator disappears. So the review route now writes one record, exactly as waiving
  does. AC16 is satisfied on equal terms (one helper call either way, and waiving
  additionally requires the operator to author a reason), not by the review route being
  free. Everything else in D11 stands: still no confined-pointer predicate, still no
  window comparison, still nothing new inside `_judge_round`.

### D12 — One locator, one answer; and the binding is specified by property

- **Decision**: the three transcriptions of the disposition heading grammar collapse to
  **one private routed through `_disposition_locate`'s soft mode**, returning
  `halted | waived | deferred | '<duplicated>' | undef`, with a guard for a heading
  carrying more than one qualifier. `_judge_round` and `closure_refusal` both consume
  it. `<duplicated>` and multi-qualified both map to **halted**, per the rule the
  skill doc already states: any unparsable, absent or duplicated record resolves to the
  safe answer.
- **Why the gate and not only the writer.** `_disposition_locate` already refuses a
  duplicate on the *write* path. The measured failure is on the *read* path: three
  independent first-match-wins scans gave three different answers to
  `## Changeset Review — Code (Halted) — Waived by owner`, and because `_judge_round`
  tests waived first, that heading closed the round and advanced the anchor. The writer
  cannot produce it; the file is hand-editable markdown, and the threat model says the
  adversary is the agent.
- **The grammar is transcribed four times, not three** — `TaskState.pm:1074`, `1386`,
  `2598`, `2610`, of which only `1386` is a shared constant. The fourth was found by
  review after the first count was recorded.
- **The binding (FR12) is specified as properties, and the mechanism is chosen here.**
  Requirements deliberately stopped picking a scope, because two drafts each picked one
  and each lost a property the other kept. The four properties are: edits to the record
  are detected; edits elsewhere in the document are not; the record does not verify in a
  document it was not written for; and verification at the point of reliance can pass
  for an honest record.
- **Mechanism**: digest **the record's own bytes, with the record's identity prepended
  into the hashed buffer** — task number, phase letter and anchor sha. Properties 1 and 2
  follow from the scope; property 3 from the identity prefix, which is what makes a
  section pasted into another file fail; property 4 from property 2.
- **The identity is read from the DOCUMENT under verification, never from the record's
  rendered text.** An earlier draft of this bullet claimed none of the three values appears
  in the record. **That was false**: the record renders
  `window <anchor-sha> phase <letter> …`, so two of the three are inside it. Taking them
  from there is the cheapest reading and it voids property 3 entirely — a `(Waived)`
  section carries its own identity with it and verifies wherever it is pasted, including
  into another phase's wf file, where it reads as a discharge and releases the anchor.
  So: **task number and phase letter from the resolved path** (per D4a's cross-check),
  **anchor sha from the document's own `**Review Anchor**` field**. Two consequences worth
  stating rather than discovering: a document whose anchor field has since changed fails
  verification rather than silently re-scoping, and the anchor field — which record-scoped
  digesting would otherwise push outside the binding — is back inside it.
  A `--halt` record may legitimately carry no window at all, so the record is not even a
  complete source of its own identity.
- **What each reliance point holds must be checked before this is planned.** `_judge_round`
  and `closure_refusal` today receive `\@lines` (and a phase letter) — not a path, not a
  task number. If the identity cannot be assembled at a reliance point, the signature
  changes or the verification does not belong there; `d-` decides which, but it may not
  quietly fall back to reading the record.
- **This binding is tamper-EVIDENCE, not authentication.** The recipe is documented, so an
  adversary who can edit the record can reseal it. Property 1's "edits to the record are
  detected" means *detected against a record nobody resealed* — hand edits, partial edits,
  transplants. The shipped helper's POD already says this plainly ("The waiver is a
  self-certification. Nothing here authenticates it."); stating it here keeps FR9 and NFR4
  from resting on more than the mechanism delivers.
  - The complement — hashing the file *minus* the section — is what the existing comment
    at `TaskState.pm:1686-1692` rejects, for a different and correct reason. Recorded so
    the two are not conflated again; they were, twice, during requirements.
  - **Whole-document scope is rejected** because property 4 is unreachable under it: the
    closure gate and the retrospective read the file long after the status line, the
    review round and `## Actual Results` are written, so verification there can never
    pass and every *honest* waiver would strand.
- **`_marker_digest` stays whole-file.** Its claim is "the evidence covers this file as
  it stands", which is a different claim from the disposition's, and narrowing it would
  weaken it. Two mechanisms because there are two claims, not by oversight.
- **An absent digest line stops being a pass.** `_disposition_verify_digest` currently
  returns success when there is no digest to check, so a hand-written waiver with no
  digest verifies. This is also what D14's fail-closed rule depends on, which fixes the
  order: **D12's absent-digest change lands no later than D14.**
- **Verification moves to the point of reliance** — `_judge_round`, `closure_refusal`
  and `..._get` — not only the write path. Writing is the moment the adversary controls;
  reliance is the moment that matters. Cost is one sha256 over a buffer
  `closure_refusal` already holds resident, so this is affordable at the gate.
- **The staleness allowance never reaches a laxer transition.** Today only halt→halt is
  exempt, on the ground that arriving at the strictest state cannot be a fail-open. Under
  record-scoped digesting the staleness problem largely dissolves — the edits that caused
  it were all outside the record — so no new exemption is introduced. An earlier draft
  proposed excusing a stale digest wherever the window matched; that would have reached
  `(Deferred)` and `(Waived)`, the two transitions that release the anchor, and is
  **rejected**.
- **`_validate_reason` gains two anchored refusals**: a reason may not begin `window ` or
  `digest `. Both fields are located by scanning the section for their shape, and the
  reason is rendered at column 0 ahead of the fenced block, so first-match-wins takes the
  reason. Without this, a crafted reason becomes the window the retrospective reports, or
  causes the sealer to overwrite the operator's reason with the real digest.

### D13 — The Task 223 residue is swept by class, following the removal convention

- **Decision**: FR13's sweep follows `docs/conventions/design-alignment.md` § 3 rather
  than a checklist restated here, and covers **all five artefact classes** — skills,
  helper scripts, templates, rules, docs.
- **Skills are where the residue actually is**, which the first residue list missed
  entirely: `.claude/skills/cwf-implementation-exec/SKILL.md` still instructs a reviewer
  to launch on "an exit-2 breach, a deferred doc `.out` with `D` > 0 (Task 223: the docs
  are reviewed…)" and still routes the alignment filter at the docs artefact;
  `.claude/skills/cwf-testing-exec/SKILL.md` carries the same.
- **§ 3 step 5 is the load-bearing step here** — re-run a representative skill and grep
  the *generated output*. FR13's headline defect is `review-report-preserve`'s `Over cap`
  header field, computed at runtime from the existence of the doc-scoped `.out` this task
  stopped writing; it now stamps "no" onto every preserved report, including over-cap
  ones. A source-level grep cannot catch it. The convention records this class as the
  Task 59/90 regression, and **this task's own preserved plan-review reports carry the
  wrong value right now** — a worked example sitting in the task directory.
- **Also in scope**: `security-review.md:429/431/433`, whose third passage is not merely
  stale but **inverted** — it argues `ROUND_EVIDENCE_FREE` would not have barred closure
  *because the doc review supplies terminal lens states*. With no doc review the round is
  evidence-free and the gate does bar it.
- **The sweep is widened from "Task 223 residue" to "every recorded argument that rests on
  the doc review".** The narrower scope misses the same inversion now sitting in the
  landed code: `TaskState.pm:1442-1445` gives the doc review as the *recorded reason* for
  the window-optional rule — "the doc review supplies terminal lens sections, so the round
  is not evidence-free, so an unrecorded halt reads `ROUND_COMPLETE`". **The rule survives
  and is correct** (D2's `$members > 0` path is its live justification); its stated reason
  does not. A comment that defends a safety rule with a false premise is how the rule gets
  deleted by the next reader who checks the premise — which is exactly what happened to
  D2's own first argument this round.
- **`TaskState.pm:1686-1692` is rewritten in the same change as D12.** It is a standing
  argument for whole-file digest scope. D12 accepts its objection as property 2 and answers
  it with the identity prefix rather than with scope — but left in place unamended, it is a
  documented case for restoring the old scope, and the next reader will find it more
  persuasive than a design file they are not reading.
- **`retrospective-extras.md` is registered in `script-hashes.json`.** It gained a
  mandatory behavioural step in this task and has zero entries, while seven siblings
  under `.cwf/docs/skills/` are registered. The project rule is that a document binding
  agent behaviour is in effect a script; this diff already registers `sandboxing.md` for
  exactly that reason.

### D14 — One section-extent function, and what converging on it retires

- **Decision**: one level-aware section-extent function in `CWF::MarkdownParser`, called
  by every reader. **Owner decision, taken at requirements against two reviewers'
  advice**; D14 records the mechanism and the consequences, not a re-argument.
- **The rule**: terminate at the next heading of *same or higher level*, fence-aware.
  This is `cwf-markdown-reader`'s existing rule and it is the correct one;
  `section_bounds`' hardcoded `/^## /` is wrong on its own terms, since a `#` cannot sit
  inside a `##` section.
- **The interface must supply a level, and today it cannot.** `section_bounds(\@lines,
  $section_re, $fence)` takes an opaque caller-owned regex; the module's contract is
  "caller owns the regexes, parser owns the scan". Design decision: **derive the level
  from the matched start line**, and **refuse** when the matched line is not an ATX
  heading — rather than defaulting. A default would be a permissive read, which is the
  class this whole task exists to close. That case is legal today with defined behaviour,
  so the refusal is a contract change and is stated as one.
- **Seven call sites**, all converging: `_disposition_locate`; `cwf-markdown-reader`;
  `WorkflowFiles.pm:507` and `TaskPath.pm:629` (a duplicated pair, both **fence-unaware**
  — a defect, not merely a divergence); `migrate-v2.1-file-order:93` (a third copy);
  `ContextInheritance::Core.pm:49` and `context-inheritance-v2.1:103` (a second
  level-aware parser, whose "out of scope, split to a follow-up" disposition the owner
  has **overridden**).
- **This is a parse-loop rewrite for the reader, not a call-site swap.** `section_bounds`
  takes a per-line fence array; `cwf-markdown-reader` has none, tracking fence state
  inline in `parse_headings`. Stated because a requirement that reads as a one-line change
  gets planned as one.
- **Two recorded properties are retired, deliberately**:
  1. The helper's documented self-containment (`:9-12` — "no FindBin, no `use lib`, no
     .cwf/lib dependency, so it works outside a CwF-configured session"; the only helper
     of ~18 without `use lib`). It gains the dependency and **stops working outside a
     CwF-configured session**.
  2. Its role as the independent oracle in `t/markdownparser.t` TC-3, which compares
     `fence_map` against this helper's heading set by subprocess precisely because an
     oracle sharing its subject's implementation checks nothing.
- **Decision on TC-3: the oracle is REPLACED, not retired.** An earlier draft offered
  "replace or retire with the loss stated" as equal branches and chose neither, leaving an
  implementer to pick the cheaper one. They are not equal. This is the change that makes
  the reader share the module's implementation *and* folds in three parsers whose
  fence-handling has never been independently checked — retiring the only independent check
  of fence-aware heading extent, in the commit that routes every reader through one
  function, is the branch that must not be available by default.
  **Mechanism**: freeze the reader's current heading-scan output as fixtures — expected
  heading sets over committed fixture documents — and assert the shared function against
  those. That stays independent precisely *because* it no longer shares code with the
  subject: the oracle becomes recorded past behaviour rather than a live second
  implementation. Cheap, and it survives the convergence that voids the subprocess form.

- **The shared function's interface, which D14's first draft omitted.** This is the widest
  blast radius in the design and was the one component given no signature. `d-` needs all
  four of:
  - **Name and return shape** — whether it replaces `section_bounds` or `section_bounds` is
    re-expressed in terms of it. Both are acceptable; leaving it unsaid is not, because
    `section_bounds` is `@EXPORT_OK` with a POD contract and the answer decides whether
    that contract survives.
  - **The fence-array question, which decides the size of the whole change.**
    `section_bounds` takes a caller-supplied per-line fence array; `cwf-markdown-reader`
    tracks fence state inline and has none. Whether the shared function takes `$fence`,
    computes it internally, or accepts either determines whether the other five sites are a
    call-site swap or a rewrite — and D14 already asserts "not a call-site swap" for the
    reader without having established it for anyone else.
  - **How the level is supplied** — derived from the matched start line (decided above),
    with the non-ATX match refused rather than defaulted.
  - **Whether the signature change reaches the reliance points D12 needs.** `_judge_round`
    and `closure_refusal` hold `\@lines` and no path; D12 needs task, phase and anchor
    there. The two interfaces are being changed in one task and should be settled together.
- **The narrowing must fail closed at the integrity boundary**, and this is the one place
  D14 could *introduce* a defect. The level-aware rule is strictly narrowing for a `##`
  section, and the disposition record's `window`/`digest` lines sit in a fenced block
  below the reason. One `# x` line inserted between the heading and that block closes the
  section early, puts the digest line outside the located extent, and — while an absent
  digest line still verifies as clean — converts a tampering refusal into a pass. So: a
  disposition section whose `digest` or `window` line falls outside the located extent
  reads **unverified** and **not discharged**. This is why D12's absent-digest change
  must land first.
- **Existing consumers are asserted unchanged, not assumed.** "No non-`##` caller exists"
  is a grep result. The live consumers of the changed rule are `has_section` →
  `alignment-resolve`; `find_field_line_lines` → `TaskState.pm:645`, the **review-anchor
  read**, which § Constraints calls the widest blast radius in the codebase and silently
  failing; `TaskState.pm:2733/2743`, the Status read; and `CWF::Common::md_section`,
  which shells out to `cwf-markdown-reader` and inherits any change to `extract_section`.
- **The single-home records are corrected in the same commit**: the fence-rule roster in
  `.cwf/docs/reference/cwf-markdown-reader.md` (which claims to be exhaustive and carries
  two now-false rows), the `=head2 section_bounds` POD (new termination rule, new level
  input, and the pre-existing stale "Not exported" against a sub that is in `@EXPORT_OK`),
  and the block comment at `MarkdownParser.pm:230-237`. All are hash-registered, so the
  manifest is refreshed in the same commit. FR13's sweep is scoped to Task 223 residue and
  catches none of this.
- **The line model stays pinned, and is stated.** The module contracts for
  `readline`/`split /^/`; the reader splits on `/\r\n|\n|\r/a`. A lone-CR document is one
  line to the module and several to the reader, and the POD records the divergence as
  pinned rather than converged. A shared function taking `\@lines` inherits whichever
  producer its caller used, so the paths can still disagree on the same bytes while
  passing every LF fixture. **Decision: the divergence stays pinned** — converging it is a
  separate change with its own blast radius — and the shared function's contract names
  `\@lines` as the caller's, with the lone-CR case declared out of scope in the test file.

## System Design

### Component Overview

- **`security-review-changeset`** (changed): on exit 2, emits the `breach` record in
  the context block, in the shape the `--window=` argument takes. The cap arithmetic
  and the two-quantity split are unchanged. **The doc-scoped artefact is removed** —
  its construction, its `doc_pathspec`, its second confirmation line and the comments
  referring to a deferred doc diff (FR13).
- **`CWF::TaskState`** (changed — and it owns the write): a new
  `code_review_disposition_set($file, $phase, $kind, $reason, \%window)` alongside
  `status_set`, `anchor_set`, `reviewers_launched_set` and `off_record_evidence_set`.
  **Every wf-file mutation lives here**, going through `_read_normalised_for_write` /
  `_write_normalised`, and the digest is computed here for the documented reason (D5).
  Plus: the reason validator generalised to take the sink's grammar (D5), and
  `_has_deferred_code_review`'s regex widened to `\b(Deferred|Halted)\b` (D2). No
  change to `_judge_round`'s tally, `_lens_corroborated`, `%REVIEW_TERMINAL`, or
  `anchor_set`.
- **`cwf-record-code-review-disposition`** (new): a **thin CLI** in the
  `cwf-mark-off-record-evidence` shape — argument parsing, the D4a cross-check, one
  library call. It writes nothing itself. An earlier revision of this design gave it
  the write, the digest and the block assembly; that inverted the established split
  and contradicted TaskState's own documented digest rule.
- **`cwf-checkpoint-commit`** (unchanged).
- **D14's seven call sites** (changed), plus `t/markdownparser.t` (TC-3's replacement
  fixture oracle), `.cwf/docs/reference/cwf-markdown-reader.md`'s two now-false roster
  rows, and `section_bounds`' POD and block comment. Enumerated once, in D14 — the
  overview's job is to say a component is touched, not to re-list the decision.
- **`code_review_disposition_clear`** (changed — D11a): rewrites the qualifier rather
  than deleting the section. Named here because it is the one landed function D11a
  changes and it was absent from this list entirely.
- **`review-report-preserve`** (changed — D13): stops deriving its `Over cap` header
  field from the existence of an artefact this task no longer writes.
- **`.cwf/security/script-hashes.json`** (changed — D13/D14): `retrospective-extras.md`
  registered; every hash-registered file this design touches refreshed in the same
  commit.
- **Exec skill text** (`cwf-implementation-exec`, `cwf-testing-exec`) and
  `.cwf/docs/skills/security-review.md` § "The over-cap halt" — the single source of
  truth both skills reference. **Mostly landed**: the halt, the account structure, the
  route table with its selection conditions, the D2a identity check, `#### Gotchas` (D7)
  and `#### The halt may not be skipped` (FR9) are all in place. **Still to change**: the
  route table's Review row and the `--clear` semantics (D11a), and D13's three inverted
  passages at `:429/431/433`. Both exec skills additionally still route a reviewer at the
  withdrawn doc artefact (`:86`/`:84`) while saying at `:72`/`:70` that no reviewer runs —
  a half-swept state, and D13's headline example of why the sweep is by class.
- **`.cwf/docs/glossary.md`** (unchanged — **landed**): entries for the halt and the
  code-review waiver already exist at `:904` and `:916`, beside the "off-record evidence
  marker" definition. No new terminology is introduced by D11a's `(Reviewed)` qualifier
  that the waiver entry does not already frame — but it needs one line, since a fourth
  qualifier with no glossary entry is the gap this bullet was written to close.
  Terminology this design introduces belongs where its closest sibling already lives.
- **`j-retrospective` skill** (changed, small): reads the phase files'
  `## Changeset Review — Code (…)` sections and surfaces any `(Waived)` or
  `(Deferred)` record with its window. **This is a real component, not a free
  property** — the retrospective does not read these sections today, and AC10's
  "re-surfaces at retrospective" asserted it as though it were. Costed here rather
  than discovered at `d-`.
- **`.cwf/docs/sandboxing.md`** (changed): FR11's statement plus the owner's dated
  acceptance. This is the existing advisory-posture document — it already carries
  "CWF advises; the OS enforces; the operator overrides" and already documents an
  agent-reachable escape hatch. **Not a new document.**

### Data Flow

1. Exec phase runs `security-review-changeset --wf-step=<step>`.
2. Production count ≤ cap → exit 0 → reviewers run → unchanged path, ends here.
3. Production count > cap → helper writes the primary `.out` and emits the `breach`
   record → **exit 2**. **No doc-scoped `.out`** — withdrawn with the Task 223 split.
4. **No reviewer runs — not on code, not on docs** (FR2, reversed from this design's
   first draft). The skill checks for an existing `## Changeset Review — Code (…)`
   section and applies D2a's identity comparison: a matching route record → proceed,
   no halt.
5. Otherwise the skill writes `(Halted)` with the window block — **the provisional
   bar** — then presents the account and the route table, *review* named as default.
6. Human chooses:
   - *review* → reviewers run on the primary `.out`; ordinary lens sections; round
     reads COMPLETE; checkpoint advances the anchor. **Loop does not occur.** The
     `(Halted)` section is **rewritten as a discharge record, not removed** (FR5,
     AC19a): deleting it makes the cheapest route the one that erases the evidence a
     breach ever happened, which leaves the waiver rate honest but its denominator
     invisible. First draft of this design removed it.
   - *waive* → `(Halted)` → `(Waived)`; round reads COMPLETE; anchor advances; the
     waiver is permanent and re-surfaces at retrospective.
   - *defer* → `(Halted)` → `(Deferred)`; `_has_deferred_code_review` bars COMPLETE;
     anchor held — deliberately, by a human, once.
   - *discuss* → `(Halted)` stands; returns to step 5's presentation.
7. Checkpoint commit. `(Halted)` still present → the phase cannot close, and the
   anchor does not advance.

### Interface Design

**The flag list is the helper's POD, not this block.** An earlier revision kept a third
copy here and it had already drifted: it named two routes where **four** ship, omitted
`--halt` and `--clear` entirely, and marked `--window` unconditionally required. Since this
section's own argument is that POD-driven help stops interface and documentation
diverging, keeping a divergent copy beside it was self-refuting. What follows is the
**delta this design introduces**; the authoritative list is the script's POD.

```
cwf-record-code-review-disposition           (four routes, exactly one required)
    --halt     window optional (D6), reason refused   [landed]
    --waive    window required, reason required       [landed]
    --defer    window required, reason required       [landed]
    --clear    window not taken, reason OPTIONAL      [landed; CHANGED by D11a —
               rewrites the qualifier to (Reviewed) instead of deleting the section]
```

- **`--halt` is a helper call, not skill-written markdown.** D2, D7 and § Data Flow
  previously had the *skill* write the `(Halted)` section directly — which contradicts this
  design's own "every wf-file mutation lives in `CWF::TaskState`" and § Constraints'
  `atomic_write_text` rule, and would make the one record written on *every* breach the one
  record with no reason validation, no duplicate check, no atomic write and **no digest**
  — permanently unverified under D12, and unverifiable under D14's fail-closed rule. It
  also put both sides of D2a's identity comparison under agent authorship. The helper
  already takes `--halt` and `security-review.md` already documents it as a helper call;
  the design text was what was out of step.
- **The record shape's grammar becomes `(Halted|Waived|Deferred|Reviewed)`** (D11a).
- **Unchanged and still decisions**: D4a's `--file`/`--phase` cross-check, the five exit
  codes and why `1`/`2`/`3` are split, and the record shape.

**Corrected at the implementation phase**: an earlier revision of this line justified
the choice as "the pattern 17 existing command-helpers already use". **That was
false.** Measured: `GetOptions` appeared in **one** script under `.cwf/scripts/`
(`cwf-markdown-reader`, also the only `Pod::Usage` user), against **8** helpers that
hand-parse `--key=value` — including `cwf-mark-off-record-evidence`, the sibling this
design says to copy. The claim arrived from a reviewer and was accepted without
checking, which is the failure, not the choice.

**Re-measured: it is now two**, this helper itself having landed with
`Getopt::Long`/`Pod::Usage` (`:31-32`). Recorded because a measurement with a date on it
is evidence and one without is folklore — and this particular number has already been
wrong once in this file.

The decision stands on its own merits: this helper ships five distinct exit codes that
must be documented in the artefact itself, and a hand-written `usage()` duplicating
the POD is exactly the drift the POD-driven form removes. It is a **deliberate
departure** from the prevailing pattern, and `d-implementation-plan.md` § Correction
says so where the implementer will read it.

**Exit codes** — each names one recovery, because the recipient is a program
following skill text:

| Code | Meaning | What the caller does |
|---|---|---|
| `0` | recorded | proceed |
| `1` | **usage error** — bad flags, failed cross-check, malformed reason or window | fix the invocation and retry |
| `2` | **write/IO failure** — the record does **not** exist | investigate; do not retry blindly |
| `3` | a disposition of this kind is already recorded (D4b) | nothing to do |
| `4` | recorded, but **non-narrowing** — the successor's anchor is already written (D4) | proceed, knowing the window will not narrow |

`1` and `2` are split because they demand opposite responses, and the same reasoning
that split `3` out of `0` applies: an agent cannot distinguish "your call was wrong"
from "the write failed and the record is absent" if both are `1`.

**Record shape.** A `## Changeset Review — Code (Halted|Waived|Deferred)` heading,
then `**State**: halted|waived|deferred`, then the reason verbatim on one line (absent
for `(Halted)`, which has no reason to give), then a fenced `text` block:

```text
window <anchor-sha> phase <letter> production <P> cap <C> files <n>
digest <12-hex>
```

- The **heading qualifier** is the classification (FR6: structural, never the reason
  text), and after D5's extended validator the reason cannot itself be structure.
- The **digest** binds the record to the file as it stood, computed inside
  `CWF::TaskState` from the lines the write is about to produce (D5).
- `window` carries D2a's breach identity: anchor sha, phase letter, production count.
- The reason is data everywhere it is re-read, never interpolated into an instruction
  channel (NFR4).

## Constraints
- Perl core modules only; POSIX-only; `use utf8;` in every `.cwf` Perl file.
- Git invocation list-form; path parsing NUL-separated (NFR4).
- Installed-surface changes bind every adopter — D10 and D8 are both scoped by this.
- The review anchor is written forward and write-once. D1 works with it; D4 states
  what that costs.
- Every new gate script and behaviour-binding doc must be registered in
  `.cwf/security/script-hashes.json` with owner-only recorded modes (FR8).
- The wf-file write goes through `CWF::TaskState`'s existing `atomic_write_text`
  (same-directory temp file plus rename). Named so it is not re-derived.
- Preserved exec reports exist only from the Task 274 cutover onward; a pre-cutover
  phase has no discharge evidence to point at. Not reachable in this task's own work,
  but it bounds what the review route can corroborate on old tasks.

## Alignment re-assessment (carried forward from requirements)

`b-requirements-plan.md` recorded template/phase-set alignment as **unassessed**,
because the central-template-pool alignment entry was truncated mid-sentence at the
phase-set contract. Re-checked here: this design adds **no section to any template**.
The `(Waived)` and `(Deferred)` sections are appended by a helper at runtime, into a
file the template already ships, exactly as the deferral section is today. So the
template pool and the per-type symlink sets are untouched and the concern does not
apply to this design — the truncated entry remains a defect worth its own backlog
entry, but it no longer gates this task.

**Re-checked again after D14, and the answer is narrower than it was.** Three successive
requirements rounds carried the same degraded entry forward, and the misalignment lens
narrowed it independently each time: no file under `.cwf/templates/` carries a
`Changeset Review` heading, so the disposition sections are helper-written into wf files
rather than template text. D14 does not touch the pool either. But D14 *does* change how
every reader determines section extent, and template files are markdown read by the same
machinery — so the honest statement is that the **`applies-when` half remains unreadable
and therefore unassessed**, and what has been assessed is only that no template carries
the headings this design writes. The truncated entry has now blocked the same assessment
four times, which is itself the finding: it is a defect in the alignment corpus, not a
recurring inconvenience.

## Decomposition Check
Assessed in full at `a-task-plan.md`; the owner decided against decomposition
(2026-09-09). Re-checked against the design and unchanged.
- [x] **Time**: 4-6 days.
- [ ] **People**: single developer.
- [x] **Complexity**: yes.
- [x] **Risk**: yes — but D1 reduces it materially by leaving the anchor predicate
      untouched.
- [x] **Independence**: yes.

**Disposition**: not decomposed, by owner decision.

## Validation
- [x] Design review completed (plan review, below)
- [x] Architecture decisions recorded with rationale and trade-offs
- [x] Integration points verified against the source, not assumed:
      `_judge_round` / `_has_deferred_code_review` / `_collect_review_states`
      heading grammars, `record_review_anchor`'s write-once guard,
      `off_record_evidence_set`'s reason validation, the exit-2 branch of
      `security-review-changeset`.

## Plan Review — design (round 1, superseded by round 2 below)

Round 1 reviewed revision `2792de7269049edfee1f12e4e2ed7169df86ca25` under run key
`2792de726904-1788941194`. All five lenses reported findings; all were applied, and the
implementation that followed was built on the result. States are stripped to prose
deliberately — a superseded block must never carry live `**State**:` lines. Reports remain
at `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2792de726904-1788941194/`.

Round 1 in one line per lens: security found the reason validator was built for a
different sink and that `--phase` was uncross-checked against `--file`; best-practice found
prevention rejected after weighing one remedy, and routes specified by what they do rather
than when to choose them; improvements found D1's cut of FR5/AC8/AC9 unrecorded;
robustness found the halt left with no structural bar; misalignment found the helper given
write and digest work the state library owns.

**One round-1 claim is now withdrawn.** That round recorded the alignment-set defect as
"discharged, not carried" and template/phase-set alignment as **assessed**. That was too
strong: what was assessed is only that no template carries the headings this design
writes. The `applies-when` clause is still truncated and still unread, so the condition
itself remains unjudged — see § "Alignment re-assessment", which now says so, and the
`BACKLOG.md` entry recording that this has been the state for four consecutive rounds.

**One round-1 rejection stands**: improvements asked that `--defer` be dropped. Rejected —
after D2 the defer route replaces the `(Halted)` section rather than appending, so dropping
the flag means hand-editing a section several predicates key on. Recorded in D3.

## Plan Review — design

Plan revision reviewed: `2c92a9d5b0d9e01dc9b7c21d272cda3e19fd77ff`
Run key: `2c92a9d5b0d9-1789123543`

### Security Review

**State**: findings

Summary: the record-scoped digest's identity values are not said to be read from the document and two of the three are rendered inside the record, so a waiver pasted into another phase's file can verify clean; and the halt bar plus the new review-discharge record have no helper interface or heading qualifier, leaving agent-written sections the gates cannot check

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2c92a9d5b0d9-1789123543/security.md`

### Best-Practice Review

**State**: findings

Summary: the amendment making the review route record its discharge was written into the rationale but not into the route table, the flag list or the record shape, so the plan now specifies a route with no way to invoke it and a cost argument it concedes is false; and the one shared parser function seven call sites will converge on is the single component given no signature or fence-array contract

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2c92a9d5b0d9-1789123543/best-practice.md`

### Improvements Review

**State**: findings

Summary: the review route's discharge record is now required by D11/AC19a but has no flag, no qualifier, no locator value and no grammar entry, while D2/D3/D4b still say the section is removed — and the shipped --clear route can carry it without a new flag; separately D13/D14 restate FR13/FR14 near-verbatim for ~90 lines against four decisions, the site list appears a third time in Component Overview, and § Interface Design has already drifted from the helper's own POD.

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2c92a9d5b0d9-1789123543/improvements.md`

### Robustness Review

**State**: findings

Summary: an ignored halt on a round that already carries lens sections is only barred from completeness, not from closing, so the phase advances with the anchor held and the next window breaches again — the same loop through the halt; and the newly required discharge record for the review route has no writer, heading or transition rule while three sections still say that route deletes the record

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2c92a9d5b0d9-1789123543/robustness.md`

### Misalignment Review

**State**: findings

Summary: the design re-specifies as new work a helper, three state-library writers and a vocabulary token that already exist in the tree, names a predicate that was renamed months of commits ago, contradicts the shipped CLI's four routes, and targets a documentation section that has since been replaced

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/design/2c92a9d5b0d9-1789123543/misalignment.md`

**Run attribution**: ok. **Mechanical check**: 0 findings.

**The finding that changes the most: an ignored halt closes.** Robustness established, and
the source confirms, that `REFUSAL_CODE_REVIEW_HALTED` is returned only inside the
`ROUND_EVIDENCE_FREE` arm (`TaskState.pm:1047-1054`) and that `halted` is deliberately
absent from `%REFUSE_VOCABULARY` (`:1079-1083`). So a `(Halted)` marker on a
`ROUND_PARTIAL` round — a phase that reviewed early, committed more, re-ran and breached —
reaches the configured layer and is refused only if the project set the `deferred` knob,
which D10 leaves unset. The phase closes with the halt unresolved and the anchor held:
this task's own loop, re-entered through this task's own fix. D2 previously called the
completeness bar "the whole defence" on that path, conflating holding the anchor with
refusing closure. D2 now makes the halt refuse closure unconditionally, and D10 is amended
with it.

**Four lenses converged on one gap**: the AC19a amendment requiring the review route to
record its discharge was written into D11's rationale and § Data Flow and into none of the
places that specify a mechanism, while D2, D3's table and D4b still said the section is
removed. D11a specifies it, reusing the shipped `--clear` rather than adding a fourth flag
— improvements' suggestion, and the cheaper one.

**The structural finding, which applies to this whole re-run**: misalignment observed that
the design is being re-run *after* its own implementation landed and did not distinguish
built from unbuilt — presenting shipped components as new work while the genuinely pending
decisions sat indistinguishable beside them. D0 is the correction, and it changes what `d-`
will do more than any single decision here.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Design was re-run once (`5d924a50`) to close the halt's own closure fail-open. The anchor
column and the discharge-by-evidence mechanism shipped as designed. The round taxonomy needed
one addition the design did not carry — see `f-` § "The over-cap contract changed mid-phase".

## Lessons Learned
This file is **stale** against the contract that shipped, for the same reason as
`b-requirements-plan.md`: it carries the Task 223 docs-always-reviewed split and its doc-line
branches. It needs re-running through `/cwf-design-plan`.

The design was re-run once already, to close the halt's own closure fail-open. The round
taxonomy that the implementation actually required — `(Halted)`/`(Deferred)`/`(Waived)`
mapping onto the three round states and the anchor column — was not in this design and was
forced by the contract reversal. The anchor column itself was specified here and held.
