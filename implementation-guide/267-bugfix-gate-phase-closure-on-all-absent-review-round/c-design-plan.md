# Gate phase closure on an all-absent review round - Design
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.1
- **Review Anchor**: 950734315272ef288b5a0f8f8e454cabaf885d29
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Design the gate that makes an **evidence-free review round** consequential at phase
closure, per [Functional Requirements](b-requirements-plan.md#functional-requirements).

**Prohibitions restated in full** (a cited prohibition reads as permission):

- `%REVIEW_TERMINAL` is **not** extended. `capture-absent` stays non-terminal whether or not
  an off-record evidence marker is present, so the review anchor never advances past a round
  with no on-disk evidence (`b-` AC4.7).
- `review_complete`'s observable behaviour is **not** changed — including its report
  corroboration, which is a *stricter* test than `%REVIEW_TERMINAL` membership. D1 keeps the
  two apart deliberately.
- The shipped `--expect` per-reviewer reporting is **not** narrowed, replaced or weakened.
- No new roster parser, and no new phase-letter regex. `reviewers_launched_get` and
  `CWF::WorkflowFiles` are reused (`b-` AC5.4).
- Nothing on the post-commit anchor path gains an `exit`. That path stays "a silent no-op or
  a warning, never an exit" (`b-` NFR5).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — One walk, two terminality notions, named as such

- **Decision**: refactor `CWF::TaskState::review_complete` so its union walk runs once in a
  private `_judge_round($file_path, $repo_root, $phase_letter)` returning a classification
  token. `review_complete` becomes `token == ROUND_COMPLETE`; a new exported
  `review_round_state(...)` returns the token.
- **Rationale**: the denominator (map ∪ roster ∪ recorded sections), the roster failure
  classes, the fence guard, the deferred-code check and the terminality test already exist in
  one place. A standalone predicate would re-derive the denominator — the second-parse defect
  class that produced the fence-blind roster scan Task 266 fixed, and what `b-` NFR3 forbids.

**Two terminality notions, and conflating them is a narrowing bug.** `review_complete`
requires *more* than `%REVIEW_TERMINAL` membership: for the plan shape a `findings` lens must
have a `Report:` that resolves under `$repo_root`; for the exec shape a *recorded* pointer
that does not resolve makes the lens non-terminal. A round of five `findings` with dangling
pointers is five members of `%REVIEW_TERMINAL` and zero lenses `review_complete` accepts.
So:

- **`complete`** carries the **full** test — membership **and** corroboration **and** no
  deferred code review. This is exactly today's `review_complete`, unchanged. Defining it as
  bare membership would newly return 1 there and advance the anchor past uncorroborated
  content: the one narrowing direction `b-` AC4.7 and `a-` Risk 3 forbid.
- **`evidence-free`** is judged on **bare `%REVIEW_TERMINAL` membership**. Uncorroborated
  evidence is still evidence: a dangling pointer means the report was swept, not that the
  reviewer never ran.

**A consequence worth stating, because it removes a whole class of false refusal**: the
evidence-free test does not consult `$repo_root` at all. A wrong or unresolvable repo root
cannot make a reviewed round refuse to close — it can only make it classify `partial`
instead of `complete`, which does not gate. This is what answers the `cwf-set-status`
repo-root concern in D3 without `cwf-set-status` having to resolve one correctly.

**`_judge_round` tallies the whole denominator.** `review_complete` early-returns at the
first non-terminal lens; that is fine for a predicate and useless for telling `evidence-free`
from `partial`. The walk must count.

**The closed token set** (`b-` NFR2's enumerable vocabulary). Exported as **named
constants**, not bare strings: `review_complete` is defined as a comparison against one of
them, and a caller's typo in a bare string literal is a silently-false comparison that opens
the gate, whereas a mistyped constant fails at the call site. `use constant` is core.

| constant | token | meaning | gates? |
|---|---|---|---|
| `ROUND_COMPLETE` | `complete` | every lens terminal **and** corroborated **and** no deferred code review. `review_complete` ⟺ this. | no |
| `ROUND_EVIDENCE_FREE` | `evidence-free` | the phase bears a review round, and **no** lens in the denominator is in `%REVIEW_TERMINAL`. | **yes** |
| `ROUND_PARTIAL` | `partial` | some, but not all, lenses are terminal — or all are terminal but corroboration or the deferred check fails. | no |
| `ROUND_NONE` | `no-round` | the phase bears **no** review round at all (see below). | no |
| `ROUND_UNDECIDABLE` | `undecidable` | the walk could not finish: unclosed fence, or an unusable `**Reviewers launched**` line. | **yes** |

**`undecidable` gates.** The first draft routed it onto the success path, which contradicted
this design's own fail-wide rule and handed the gate a one-character bypass: a stray ` ``` `
in a model-written wf file makes the round unjudgeable and the gate silently never fires.
`review_complete` already refuses to return 1 for a document the fence rule cannot finish
parsing ("may only ever fail WIDE"); the gate follows it. Its diagnostic names the cause
class — fence or roster — from the classes `reviewers_launched_get` already returns.

**`no-round` means "this phase has no review concept", and nothing else.** The first draft
defined it as "`_collect_review_states` found no shape", which silently covered a *worse*
state than `evidence-free`: a review-bearing phase whose sections were never written, or were
removed, closing clean. The discriminator cannot be the lens map — `review_complete`'s POD
records that `a`, `e`, `h`, `i`, `j` keep the five-lens default deliberately. So
`CWF::TaskState` gains an explicit review-bearing phase set:

```
%PHASE_BEARS_REVIEW = map { $_ => 1 } qw(b c d f g);
```

sourced from the same three declaring sites `%PHASE_LENS_OVERRIDE`'s comment already names
(`cwf-implementation-exec` SKILL, `cwf-testing-exec` SKILL, `plan-review.md`). It is a
declaration that can drift from those sites, so `e-testing-plan.md` owns a test asserting
agreement — the same guard `t/checkpoint-anchor.t` already applies to `@REVIEW_LENSES` vs
`changeset_reviewers()`. Then:

- phase not in the set → `no-round`; the gate never fires (`b-` AC5.2);
- phase in the set with **no recorded sections at all** → `evidence-free`. Zero evidence over
  a non-empty denominator is the condition, however few sections were written.

**Deferred code review is orthogonal, not a short-circuit.** `_has_deferred_code_review`
stops being decisive over the whole classification and instead only bars `complete`. A round
of terminal lenses plus deferred code is `partial` (there *was* lens evidence); a round of
non-terminal lenses plus deferred code is `evidence-free` and gates. `review_complete` still
returns 0 in both, so the identity holds.

**Zero-launched needs no special case** (`b-` AC1.3): both exec SKILLs carry the invariant
that every section is always emitted — by the classifier when its agent launched, or by a
direct verdict record when it did not — and those direct records are terminal
(`no findings: on main`, `no findings: no applicable best practices`). A zero-launched phase
classifies `complete`. **Recorded as a design assumption, not a proven one**: the
over-cap-with-no-docs path was not read end-to-end here, and `e-testing-plan.md` owns proving
it.

### D2 — One composed answer, three thin callers

- **Decision**: `CWF::TaskState` exports **`closure_refusal($file_path, $repo_root, $phase_letter)`**,
  returning `undef` (closure may proceed) or a refusal-class token. Each enforcement point is
  one call plus one `warn`/`exit`. `review_round_state` and the marker accessors stay
  exported alongside it as primitives.
- **Rationale**: without this, `cwf-checkpoint-commit`, `cwf-set-status` and the marker
  helper each compose the same four steps — derive the phase letter, resolve the repo root,
  classify the round, read and validate the marker — which is `b-` NFR3's second-derivation
  hazard reappearing one layer above the parse it was written about.
- **Rejected — putting the check inside `status_set`**: it would cover both callers and any
  future third, and both already wrap it in `eval`. Rejected because `status_set` is a
  generic field writer confined by file *content* rather than path, the refusal would have to
  carry a class token inside an exception string for `cwf-checkpoint-commit` to map it to its
  own exit code, and every existing fixture that sets `Finished` on a wf file would come into
  scope. Wider blast radius for the same coverage.

**Refusal classes** — the closed set the diagnostics spend (`b-` NFR2):

| class | cause |
|---|---|
| `evidence-free` | the round produced no evidence and there is no matching marker |
| `undecidable-fence` | the file's fences do not close, so the round cannot be judged |
| `undecidable-roster` | the `**Reviewers launched**` line is unusable (class from `reviewers_launched_get`) |
| `marker-unusable` | an evidence-free round carries a marker that is empty, out-of-section, or does not match this round |
| `configured-state` | a lens's recorded state is named in `workflow.closure.refuse-on-states`, or `deferred` is listed and a deferred code review is present (D9). **Not markable** — its remedy is the state, or the configuration. |

`marker-unusable` is deliberately distinct from `evidence-free`: a user who typed the marker
in the wrong place must not be told to go and record one.

### D3 — The gate sits in both `status_set` callers, before any write

- **Decision**: `cwf-checkpoint-commit` calls `closure_refusal` between phase-file resolution
  and `status_set`; on a refusal it warns and exits **4**, having written and committed
  nothing. `cwf-set-status` calls it when the new status is terminal and a phase letter is
  derivable, and exits **4** on refusal; non-terminal transitions are untouched.
- **Rationale**: there are exactly two `status_set` callers, `cwf-set-status` performs no
  caller check, and a gate on the checkpoint helper alone is bypassed by one command
  (`b-` AC2.3). Both are deterministic — a contract document consumed by an agent is
  advisory, which `b-` AC6.3 says is not sufficient on its own.
- **Trade-offs**: `cwf-set-status` grows from a 20-line pass-through. Accepted: the
  alternative is a gate with a documented one-line bypass.

**Order is the whole correctness argument**: today `status_set` runs at
`cwf-checkpoint-commit:59` and `review_complete` at `:177` — the helper writes `Finished`
*before* it ever reads review content. The gate must read earlier than the current path does,
which is why `b-` NFR1 says "at most one additional read" rather than "no additional read".
The refusal is pre-write, so the anchor path's "never an exit" rule is untouched.

**Phase letter and repo root, both taken from their owners**: `CWF::WorkflowFiles` owns
wf-filename decomposition and already exports `phase_stem_of` (which `cwf-checkpoint-commit`
already calls); it gains a `phase_letter_of` sibling rather than a fourth inline `\A([a-j])-`
regex. The repo root comes from `CWF::Common::find_git_root`. Per D1 the evidence-free test
does not use `$repo_root` at all, so an unresolvable root cannot cause a false refusal —
`cwf-set-status` passes what it has and the gate is unaffected.

### D4 — The manual procedure is the third write path, and it is closed here, not accepted

The first draft called the hand-edited `**Status**: Finished` path a narrow residual on the
grounds that skipping `cwf-checkpoint-commit` also skips the commit. **That is refuted by the
tree**: `.cwf/docs/skills/checkpoint-commit.md` § "Manual Procedure (reference)" is a
sanctioned procedure whose step 1 sets `**Status**: Finished` by hand, step 2 stages and
step 3 commits. It touches neither gated helper *and* it commits, so neither Stop hook fires.
The bypass was CWF's own documented instruction, three sections from where D6 puts the
normative statement.

- **Decision**: rewrite step 1 of that procedure to set the status through `cwf-set-status`,
  which D3 gates. The manual path becomes the second gated path, at the cost of a doc edit
  already in scope.
- **Residual, now honestly bounded**: an agent editing `**Status**:` with the `Edit` tool
  outside both documented procedures. That is freelancing, not instruction. The enforcement
  point if it is ever needed is the `Stop`-hook category — the same conclusion
  `plan-review.md` § "Stated limits" reaches for its own advisory write.

### D5 — The off-record evidence marker: one `## Task Reference` key, bound to its round

- **Decision**: a third key of the existing shape, written into `## Task Reference` by
  `_task_reference_set` — the writer that already owns `Review Anchor` and
  `Reviewers launched`:

  ```
  - **Off-record evidence**: <round-digest> <one-line reason>
  ```

  Read by `off_record_evidence_get(\@lines)` returning `($value, $why)`, exactly the
  `reviewers_launched_get` contract: `$why` names a failure **class** — `<empty>`,
  `<malformed>`, `<outside Task Reference>` — never the offending text (`b-` AC4.5).
- **Rationale**: third caller of a writer extracted for this reason; it inherits siting,
  fence-awareness, single-key replacement and terminator handling with no new parser.

**Write-side validation is the caller's job and must be stated, because it is not
inheritable.** `_task_reference_set` says in its own source that it forms the line from the
value **verbatim**, so an unvalidated value can write extra physical lines into the section —
which is why `anchor_set` requires 40 lowercase hex and `reviewers_launched_set` requires the
lens vocabulary. The marker is the first *free-text* value ever passed to that writer, and it
is the highest-exposure caller: a reason containing a newline followed by
`- **Review Anchor**: <40 hex>` forges an anchor line in one call, advancing the anchor past
unreviewed content — invisibly, and unreachable by any read-side check, because the injected
line is not the marker line. Therefore `off_record_evidence_set` **croaks** (whole call, never
sanitise-and-continue, matching `reviewers_launched_set`) on any value that contains a line
terminator, matches `^- \*\*`, or exceeds a stated length cap.

**It fails CLOSED — the one place in this design that does** (`b-` AC4.4). Absent, empty,
out-of-section, malformed, or digest-mismatched is **no marker**: the gate fires. That is the
opposite direction to the roster, which fails *wide*. Both are correct for their own field
and the reasons differ, so a future change to one must **not** be copied to the other:

- roster unusable → the round cannot be judged clean → gate fires (wide);
- marker unusable → the exemption is not established → gate fires (closed).

**The marker is bound to the round it exempts, so it is not a standing exemption.**
`<round-digest>` is a short digest over the ordered `<lens>=<state>` pairs the walk has
already collected — no new parse, no new input. A marker whose digest does not match the
current round is `marker-unusable`. Without this the exemption outlives the round it was
granted for: phase closes under a marker, is later re-opened, produces a *different*
evidence-free round, and the stale marker opens the gate with no owner asked. Stated limit:
two rounds that record an *identical* state set produce an identical digest and the marker
still matches. That is the case where nothing about the round changed, and treating the
owner's decision as still applying is the intended reading — not an oversight.

**The marker's reason is never printed into an agent-read channel.** The diagnostic says a
matching marker is present; it does not echo the reason. The reason is free text in a file
agents write, and D7 accepts that an agent may have written it, so printing it into the
context of the agent then deciding whether to close the phase is threat category (c) with no
compensating value. Its audience is the diff, which is where D7's visibility control actually
operates.

**The marker is the phase-level record** (`b-` FR3): a single derived line, not five
per-section states a reader must aggregate (AC3.1). For AC3.2 the exact claim is that a
**matching** marker means "closed on evidence that was never on disk" — not merely a present
one, since nothing removes a marker after a successful re-run and a stale line can survive.
A re-run that captures reports makes the round `complete`, so the gate never consults the
marker; the stale line is inert, and the normative statement (D6) says so rather than letting
a diff reader conclude the phase closed on off-record evidence.

### D6 — One normative home: `.cwf/docs/skills/checkpoint-commit.md`, plus a glossary entry

- **Decision**: the rule is stated once, in `.cwf/docs/skills/checkpoint-commit.md`.
  `.cwf/docs/skills/security-review.md` and `.cwf/docs/skills/plan-review.md` each gain a
  one-line citation carrying a gist. `.cwf/docs/glossary.md` gains an **off-record evidence
  marker** entry.
- **Rationale**: `b-` AC6.2 is right that there are **two** classification contracts, so
  neither can hold a rule binding on both without the other copying it.
  `checkpoint-commit.md` is the document *both* families already cite for closure — every
  workflow-step reference and every phase skill points at it — so it belongs to neither
  family, and it describes the helper the gate lives in, putting statement and enforcement
  together. The glossary entry is required by `b-` FR4 and is the same drift control the
  glossary already applies to `acknowledgement` and `**Reviewers launched**`: the term is now
  quoted from three documents, a wf-file key, two `CWF::TaskState` functions and a helper's
  diagnostic. The glossary defines the *term*; `checkpoint-commit.md` states the *rule* — no
  second copy.
- **Trade-offs**: readers looking for review-state rules will look in the review contracts
  first. The two citations exist for that, each carrying its gist per
  `workflow-preamble.md` § "Restate or Cite".

### D7 — Who may write the marker: a contract control, stated as such

`b-` AC4.2 requires the marker be the human owner's, with the agent asking rather than
self-certifying. **There is no technical enforcement available**: the helper runs same-uid and
nothing in the environment carries a human-presence signal. Rather than claim a control that
does not exist:

- the normative statement (D6) instructs the agent to **stop and ask**, and states the
  anti-rationalisation rule by name — *an evidence-free round is not to be reasoned into a
  captured one because the reports were seen in context*, which is verbatim the reasoning
  Task 239's own record contains;
- the compensating control is **visibility**: the marker is a line in the committed diff,
  carrying its reason, in a file whose review is the next phase's input.

Recorded as a **residual**, not a mitigation. It is the weakest link in the design and
belongs in `j-retrospective.md`'s honest accounting. D5's round binding narrows its blast
radius — a self-certified marker authorises one round, not the phase forever.

### D8 — One signal per refusal, subsuming the generic one

`cwf-checkpoint-commit`'s existing warning — "`<phase>` is not review-complete and has no
anchor to inherit" — is generic over every non-terminal cause. On a refusal the helper exits
**before** the anchor path is reached, so exactly one message about the round is emitted
(`b-` AC2.4). No second warning is added beside it.

`security-review-classify` is unchanged. It may keep reporting per-reviewer `missing:` lines
for the record, and it is deliberately **not** the gate: its exit status is read by the agent
that has already skipped this signal twice (`b-` AC2.5).

`partial` and `no-round` earn their names in the diagnostics rather than in the gate: "some
lenses came back" and "this phase records no review round" are different things for an owner
to act on when debugging a stalled anchor. That is their consumer, and it is why `e-` builds
a fixture for each.

### D9 — An additive strictness knob, over an unconfigurable floor

**Owner-directed scope addition, made after `b-` closed.** `b-` was not reopened, so the
requirement is stated here in full rather than cited: *a project may raise the gate's
strictness through configuration, and may never lower it below the floor this task
establishes.*

- **Decision**: one flat list in `cwf-project.json`, resolved through **one accessor**:

  ```json
  "workflow": { "closure": { "refuse-on-states": ["findings", "error", "capture-absent"] } }
  ```

  Default `[]`. `closure_refusal` refuses when the round is `evidence-free` or
  `undecidable` (the floor, unconfigurable), **or** when the knob matches (below).

| round | `[]` (default) | `["findings","error","capture-absent"]` |
|---|---|---|
| all lenses `no findings` | close | close |
| any lens `findings` / `error` / `capture-absent` | close | **refuse** |
| `evidence-free` | **refuse** | **refuse** |
| `undecidable` | **refuse** | **refuse** |

**The domain is the denominator, not the roster.** The knob matches over the **recorded
states of every lens in `_judge_round`'s union denominator** (map ∪ roster ∪ recorded
sections) — the same `%want` D1 walks. Writing it as "any *launched* lens" would scope it to
the roster, and an absent `- **Reviewers launched**:` line returns `([], undef)` — the
*normal, non-diagnostic* state for pre-field files — so deleting one line would silently
disable every configured refusal with no `undecidable-roster` and no other symptom. That is
the one-command bypass D3 refused to accept for `cwf-set-status`, and it must not re-enter
through the knob. A lens in the denominator with **no** recorded state has nothing to match
and is reached only by the floor.

- **Namespace — `workflow.closure.`, not `security.review.`**. Every existing
  `security.review.*` key is read by `security-review-changeset` and documented in
  `security-review.md`; that namespace belongs to the changeset helper. This knob is read by
  `CWF::TaskState`, governs **both** classification contracts (D6 is explicit that there are
  two), and gates a workflow status transition — so it belongs beside
  `workflow.status-values`, which governs the very transition D3 intercepts and which
  `CWF::TaskState` already reads through the same `load_config`. The `max-lines` precedent is
  a **shape** precedent (list-valued, key-only warning, degrade) and is cited as nothing more;
  it is a behavioural resemblance, not shared code — that helper reads through
  `CWF::Versioning::read_config`, this knob through `WorkflowFiles::load_config`.
- **Plural**, matching every list-valued key in the file (`exclude-paths`, `status-values`,
  `supported-task-types`, `required-sections`).

**The vocabulary is `findings`, `error`, `capture-absent`, `deferred`. Only `no findings` is
excluded**, because refusing on a clean lens is meaningless. An unrecognised entry is a
malformed config.

**`capture-absent` is admitted, and the first draft's reason for barring it was wrong.** That
draft said admitting it "would imply the floor were optional". It would not: the floor is
`evidence-free`, computed from terminality, and is never read from this list. `capture-absent`
is the floor only when **every** lens carries it; a round of four `no findings` plus one
`capture-absent` is `partial`, closes by default, and — with the token barred — could not be
configured against at all. That is Task 239's failure mode at one-lens granularity, and it is
the strictness raise a project is most likely to want. Barring the token protected nothing and
removed the knob's best entry.

**`deferred` needs a second clause, because it is not a lens state.** Both exec SKILLs write
`**State**: deferred` into a dedicated `## Changeset Review — Code (Deferred)` section, whose
heading does not end in `" Review"`, so `_collect_review_states` never attributes it to a
lens; `_has_deferred_code_review` finds it by **heading**. So `"deferred"` in the list matches
`_has_deferred_code_review`, not a recorded state. Without that clause the token is dead in
the very example the design ships — and the over-cap deferral, the case an operator means, is
exactly the one it would fail to catch.

**Which tokens reach which family**: `plan-review.md` fixes the plan family's states as
`no findings`, `findings`, `error` and `capture-absent`; `deferred` is the exec shape's
over-cap state only. The vocabulary stays a union — a per-family split is more machinery for
no gain — but the asymmetry is stated so a project does not read the table as a promise of
uniform behaviour across `b`/`c`/`d` and `f`/`g`.

**Fail-safe direction**: malformed value (non-array, non-string entries, an unknown token) →
`carp` naming **the key only**, degrade to `[]`. `carp`, not `warn`: this module already
imports it and uses it for the structurally identical roster diagnostic, and `warn` reports a
location inside the module rather than at the caller who holds the bad config. Degrading to
the permissive end is safe *only because the floor is not part of the knob* — the worst case
is losing optional strictness and never the gate. That is the opposite of `max-lines`, which
degrades toward the *stricter* built-in default; one is a threshold, the other sits above a
floor.

**The degrade is NOT loud in the two cases most likely to occur, and saying it is would be an
overclaim.** `load_config` wraps `decode_json` in a bare `eval` and falls through, returning
`undef` — so an **unparseable** `cwf-project.json` yields no config and no diagnostic, and
`_refuse_on_state` cannot distinguish that from "no config file". The same silence follows a
cwd whose resolved root has no config. For a strictness knob degrading toward permissive,
"configured but silently not applied" is the costliest failure and is precisely the one that
emits nothing. Therefore: `_refuse_on_state` `carp`s (key only) when `load_config` returns
`undef` **while a `cwf-project.json` exists on one of its search paths**, and caches the
derived list once — `load_config` caches the document process-wide, but the validation does
not, and this accessor is called per closure.

**Correction to D2's Interface note**: "the refusal decision is root-independent by
construction" is true of the **floor** only. `_refuse_on_states` reintroduces a cwd/root-
dependent read. The direction stays safe — a root that resolves elsewhere can only lose
optional strictness, never manufacture a false refusal — but the blanket claim would be read
by `d-` as licence.

> **Two residuals this retraction leaves, both named during `f-` after two reviewers
> observed that the retraction was made in `c-` and then contradicted in `e-` and `f-`.**
>
> 1. **Silent wrong-source read — and it is wider than "another repository".** *Corrected
>    again during `g-`, and now characterised by TC-53 rather than argued.*
>    `_config_search_paths` ends in three **cwd-relative** names pushed
>    **unconditionally**, with no git root required. So the strictness list is read from
>    the **process's current directory**, which need not be a repository at all: any
>    directory holding a `cwf-project.json` supplies a security gate's configuration.
>    `cwf-set-status` is the reachable caller precisely because of the property TC-35
>    asserts — it spawns no git, so given an absolute path it anchors itself nowhere.
>    Measured both ways in TC-53: a stray cwd config refuses a round the wf file's own
>    repo would have closed, and the wf file's own repo config is **not** consulted from
>    another cwd, with no diagnostic either way. The config-tiering task must design for
>    **any cwd**, not for repository-to-repository trust.
> 2. **Unkeyed process-wide cache.** `$_refuse_on_states_cache` is a bare file-scope
>    lexical, as is `load_config`'s. The safe-direction argument above is therefore
>    conditional on one root per process. Every caller is a one-shot CLI, so this is a
>    boundary rather than live damage — but it already bit once: every Group H case runs as
>    a subprocess because an in-process test cannot present a second config.
>
> Both are recorded rather than guarded. Keying the cache by resolved root would convert
> the safe-direction argument from a precondition into a property, and is the natural first
> move for the config-tiering task.

**Rejected — an object mapping states to `refuse`/`allow`.** `allow` is already the default,
so every `"X": "allow"` entry is either a no-op or an attempt to name the floor; that kills
the shape on its own. Two supporting facts, recorded because the owner asked and they are
cheap to lose: comma-joined keys (`"error,capture-absent"`) need a key split and a precedence
rule for overlaps, and **last-one-wins is not implementable over a JSON object** — `decode`
yields a Perl hash and three consecutive runs over one input gave three different key orders,
none of them source order. Order survives only in a JSON array, and once it is an array the
flat list is the same structure with the ambiguity removed.

**Rejected — a single boolean** (`refuse-unless-clean`). Its literal reading makes the
evidence-free round "not a finding", which turns the knob into an off switch for the floor.
The list cannot express that, because the floor is not in its vocabulary.

**Rejected — `CWF::Versioning::wf_step_setting($step, $key, $default)`**, which already
exists, is exported, and is exactly the `(wf step) × key` axis the
forward-compatibility note anticipates. It reads through `read_config`, which **dies** on a
missing config file or a malformed `versioning.major_minor`, so the fail-safe degrade would
need an `eval` wrapper; and `load_config` is non-dying, cached, and already imported by this
module. Recorded so the rejection is on file rather than re-derived when the matrix lands.

> **Corrected during `f-`.** This paragraph said `wf_step_setting` "has no callers". It has
> two, both inside its own module — `bump_to` (`Versioning.pm:219`) and `tag_at` (`:266`) —
> plus its SYNOPSIS. The dying-`read_config` half of the rejection stands on its own and is
> the substantive half; the false half was struck, because a later reader would have used it
> to judge that accessor dead code.

**Considered and overridden by the owner — ship the floor now, add the knob on demand.** The
calibration paragraph below is the strongest case for it: the knob ships with a `[]` default,
so zero behaviour and a real maintenance surface. It is recorded as considered because a later
reader will otherwise reopen it from that paragraph alone. It is an owner-directed scope
addition, so it is not descoped here.

**Departure from a shipped requirement, named rather than left to be discovered**: `b-` FR5
AC5.1 says a round with at least one terminal lens "closes exactly as it does today". A
configured `["findings"]` refuses exactly such a round. The configured mode is an **opt-in
departure** from AC5.1; the default `[]` preserves it verbatim. Stated so neither `e-` nor a
later reviewer reads a configured refusal as a regression.

**Interaction with shipped prose**: both exec SKILLs currently say *"Do NOT block on
`findings` from either reviewer. Surface them; the user decides."* Under a configured knob
that becomes conditionally false, so each needs a clause naming the knob. Without it the
contract contradicts the code — the failure mode this task exists to remove, reintroduced one
document over.

**The matching rule, corrected against the corpus.** The first draft asserted that the plan
family records colon-qualified states (`error: alignment-resolve failed (…)`) and split on the
colon. **Both halves were wrong**, and the evidence is in the tree:

- `plan-review.md` requires the **bare** token on the `**State**:` line with the qualifier on
  its own line beneath, and says a qualified token written *on* that line "is not a terminal
  token and reads as unreviewed". So in the well-formed case the recorded state is already
  bare and no extraction is needed at all.
- Measured over `implementation-guide/`: 446 `findings`, 288 `no findings`, 33 `error`, 15
  `deferred` bare; every qualified line uses an em-dash, period, comma, arrow or parenthesis
  (`no findings — …`, `findings. …`, `findings → **RESOLVED**`, `no findings (manual
  approval)`). **Zero colon-qualified.** A colon split would therefore have missed
  `findings — …` entirely: a project configuring `["findings"]` would close a round
  containing findings.

So the rule is: **the lower-cased recorded state equals a listed token, or begins with it
followed by a non-alphanumeric character.** Config entries are lower-cased and trimmed before
comparison. `no findings` cannot be matched by the token `findings`, because it does not begin
with it.

**One extraction, not two.** The split happens **once**, inside `_judge_round`'s existing
walk, which D1 already requires to tally the whole denominator and D5 already requires to hold
the ordered `<lens>=<state>` pairs. It returns each lens's **whole** recorded value *and* its
bare token; `closure_refusal` then does a plain membership test with no regex of its own, and
the terminality test reads the untouched whole value from the same structure. Cost, stated:
one private structure now carries two representations of one field, which a reader must not
confuse. Against it, the alternative ships two token-aware parsers of the same field in one
module — the second-derivation hazard `b-` NFR3 names and D2 removed one level up.

**The terminality test is not touched.** `%REVIEW_TERMINAL` stays an exact lookup on the whole
value. `plan-review.md` forbids loosening *that* match to a prefix or a split, because it
would make `no findings: <any reason>` terminal for every lens in every phase and delete the
closed-token guarantee the anchor rests on. Two **tests**, one **extraction**.

**A defect in the shipped contract, found here and not fixed here**: `plan-review.md` states
the bare-token rule twice, then writes `capture-absent: no report captured (…)` *on* a
`**State**:` line as its own worked example two sections later. It contradicts itself. That is
a backlog item, not this task's to fix — recorded so the next reader does not take the example
as licence.

**Marker interaction, stated because leaving it open is a bypass**: the off-record evidence
marker exempts the **`evidence-free` floor case only**. `closure_refusal` consults the marker
on that branch and no other. A `configured-state` refusal is **not** markable — its resolution
is acting on the recorded state, which is the entire point of the knob. Left unstated, an
implementation that checks the marker once before dispatching on class would make it a general
exemption, and since a `findings` round has a perfectly well-formed digest, the owner's own
configured strictness would be clearable by the D7 self-certification residual.

**The fifth refusal class.** `closure_refusal` gains `configured-state`, which joins D2's
table and the diagnostic catalogue — five classes now, not four. Its message names the lens
and **the configured token that fired plus the key it came from**, and offers the remedy that
actually exists: act on the recorded state, or change the project's configuration. It must
**not** point at `cwf-mark-off-record-evidence`, which refuses to write onto a
non-evidence-free round. Note the asymmetry with D5's never-echo rule: the *configured token*
is owner-written config and is safe to print; the lens's *recorded qualifier* is model-written
free text and is not — so the message names the token, never the qualifier.

**One accessor, so the layering work inherits it for free.** The list is read in exactly one
place — a private `_refuse_on_state()` in `CWF::TaskState` — not at the call sites. Today its
body is one `load_config` read plus the degrade. When config tiering lands, that body changes
and both enforcement points and the marker helper inherit it with no further edits.

**What the seam does not buy**: a free *decision*. A future tier must still answer whether a
user or local layer may **narrow** the list, and the answer stays no. The seam makes that
enforceable in one place rather than three. Recorded because `.cwf.local/` (backlog, Task
260) overrides artefacts **shipped under `.cwf/`**, and `cwf-project.json` is not one —
it appears in neither `script-hashes.json` nor `install-manifest.json` and is project-authored
under `implementation-guide/`. So the knob does **not** inherit a local override "for free"
when that entry lands; the seam is what makes wiring one cheap.

**Forward compatibility** — the flat list is the degenerate cell of the
`(config tier) × (wf step) × (lens)` matrix the owner has in mind. Three properties are fixed
here because they are cheap now and expensive to retrofit:

1. **The widening is mechanical.** `ref` distinguishes ARRAY from HASH at parse time, so the
   accessor can take either, with a bare list meaning "all steps, all lenses". The semantics
   survive unchanged: the rule is already "any lens matches its own list", and the flat list
   is the case where every lens shares one.
2. **Merging across tiers is UNION, never replace.** Union is monotone, so no tier can narrow
   another and the additive-only rule becomes structural rather than policy: a dev-manager's
   setting is a floor a project can raise and a developer can raise again. The only thing
   union cannot express is "I want to be more lenient than the layer above me", which is
   exactly what must not be expressible. Replace-semantics would let a `~/.cwf` file silently
   undo an organisation's policy, decided by read order.
3. **The floor stays outside the matrix**, which is what stops the matrix acquiring an off
   switch by accident.

**A limitation to state before the matrix is promised to anyone**: it gives *lens*
granularity, not *severity*. CWF's state vocabulary is binary — `findings` / `no findings` —
and severity exists only in the reviewer's prose. So "block on critical security findings but
not on style nits" is **not expressible at any granularity** of this matrix; it needs the
reviewer output contract to carry severity into the state. Lens is a usable proxy (block on
`security`, not on `improvements`) and is probably closer to what an operator will ask for
than the axis they will describe — but it is a proxy, and recording that here is what stops
the matrix being sold as something it is not.

**Two inert-cell rules for that task**: `%PHASE_LENS_OVERRIDE` means step `g` runs only
security and best-practice, so a config naming `misalignment` under `g` can never fire, and an
inert cell should `carp` rather than sit there looking effective. Same for unrecognised step
or lens names.

**Calibration, recorded so the default is not mistaken for timidity**: all 15 plan reviews in
this task returned `findings`. With `"findings"` in the list, this task would have refused
closure 15 times. That is the mode working as specified, and it is why the default is `[]`.

## System Design

### Component Overview
- **`CWF::TaskState`** — owns the vocabulary and the judgement. Gains `_judge_round`
  (private), the **recorded-launch test** that replaces a hand-maintained phase list, the
  five `ROUND_*` constants, `review_round_state`, `closure_refusal`, and
  `off_record_evidence_get` / `off_record_evidence_set` (siblings of the roster pair, with
  the roster pair's per-caller write validation). It also owns the knob's single accessor
  `_refuse_on_states()` (D9) and the match rule it applies, kept separate from the
  terminality test. `review_complete` keeps its signature and its behaviour.

  > **Corrected during `f-`.** This was two adjacent bullets for one component, and the
  > added one was already stale against what shipped: it named a "bounded token
  > extraction", which `f-` Step 4b records as deliberately **not built** (the match rule
  > is applied directly, with no bare-token string materialised), and the bullet beside it
  > still promised `%PHASE_BEARS_REVIEW`, which `d-` had already replaced with the
  > recorded-launch test. Folded into one bullet and both claims corrected. The accessor's
  > name is now plural, matching the key it reads and the list it returns.
- **`CWF::WorkflowFiles`** — gains `phase_letter_of`, so the letter regex has one owner.
- **`cwf-checkpoint-commit`** — one new pre-write branch: `closure_refusal` → warn, exit 4.
- **`cwf-set-status`** — the same branch, on terminal transitions with a derivable letter.
- **`.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`** — new helper, modelled on
  `cwf-record-reviewers` wholesale: `--file=` / `--phase=` / `--reason=` parsing, validation
  left in `CWF::TaskState` rather than duplicated, `eval { …; 1 } or do { … }`, and both
  outcomes printed distinctly. It refuses to write a marker onto a round that is not
  currently evidence-free — which prevents pre-planting on a healthy phase, and **only that**;
  it cannot remove a marker already written (D5).
- **`.cwf/docs/skills/checkpoint-commit.md`** — the single normative statement, plus the
  manual procedure's step-1 fix (D4).
- **`.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/plan-review.md`** — one citation
  each, with a gist.
- **`.cwf/docs/glossary.md`** — the term.
- **`.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`**
  (D9) — each carries *"Do NOT block on `findings` from either reviewer"*, which a configured
  knob makes conditionally false; each needs a clause naming it. **Neither is in
  `script-hashes.json`** — verified — so no hash-update step covers them, which is exactly why
  they are listed here rather than assumed.
- **`CWF-PROJECT-SPEC.md`** (D9) — the repo's shape reference for `cwf-project.json`. Adding a
  key without touching it leaves the spec a key behind; same class as the glossary omission
  the previous round caught.
- **`.cwf/docs/skills/checkpoint-commit.md`** also documents the **key** (D9), since it owns
  closure and no `workflow.*` key has a reference home today. `.cwf/templates/cwf-project.json.template`
  needs **no** change under the `[]` default — the `max-lines` precedent, which
  `t/cwf-project-template.t` already asserts for that key.

### Data Flow

1. A phase closes: `cwf-checkpoint-commit <task> <letter> <why>`.
2. Subtask gate (unchanged) → phase file resolved (unchanged).
3. **New**: `closure_refusal($wf_file, $root, $letter)`.
   - `undef` → continue exactly as today.
   - a refusal class → emit its diagnostic and exit 4, **before** `status_set`. Nothing
     written, nothing staged beyond what the caller staged, nothing committed.
4. `status_set` → `git add` → `git commit` (unchanged).
5. Anchor path (unchanged): `review_complete` is still false for an evidence-free round —
   marker or not — so the anchor is inherited and the round's content stays inside the next
   reviewer's window (`b-` AC4.7, AC5.6).

`cwf-set-status` runs the same step 3, additionally gated on the new status being terminal
and on `phase_letter_of` yielding a letter.

## Interface Design

### `CWF::TaskState`

```
use constant { ROUND_COMPLETE => 'complete', ROUND_EVIDENCE_FREE => 'evidence-free',
               ROUND_PARTIAL  => 'partial',  ROUND_NONE          => 'no-round',
               ROUND_UNDECIDABLE => 'undecidable' };

review_round_state($file_path, $repo_root, $phase_letter) -> one ROUND_* constant

review_complete($file_path, $repo_root, $phase_letter)
    -> 1 iff review_round_state(...) eq ROUND_COMPLETE   # signature and behaviour unchanged

closure_refusal($file_path, $repo_root, $phase_letter)
    -> undef | 'evidence-free' | 'undecidable-fence' | 'undecidable-roster'
             | 'marker-unusable' | 'configured-state'      # D9
    # ARITY SUPERSEDED by d-implementation-plan.md: two arguments, no $repo_root.
    # The refusal decision is root-independent by construction.

_refuse_on_state()   -> \@states   # D9. THE one read of workflow.closure.refuse-on-states.
                                   # [] on absent OR malformed, key-only carp; result cached.
                                   # Root-dependent (load_config); the FLOOR is not.

off_record_evidence_get(\@lines)   -> ($value, $why)   # LIST CONTEXT ONLY; $why is a CLASS
off_record_evidence_set($file_path, $digest, $reason)
    -> 1 written | 0 already present; CROAKS on a reason containing a line terminator,
       matching /^- \*\*/, or over the length cap
```

`off_record_evidence_get` takes **lines**, not a path — the same deliberate asymmetry
`reviewers_launched_get` carries, so the marker and the review states are judged from one
read. It must be called in list context: in scalar context a two-value return yields `$why`,
which reads as truthy-on-failure and false-on-success. Stated here because the shape is kept
for consistency with its sibling rather than changed.

### `CWF::WorkflowFiles`

```
phase_letter_of($basename) -> 'a'..'j' | undef
```

### Record shape

<!-- Fenced: the `## Task Reference` line below is an example, not a heading. The
     roster/anchor/marker readers are fence-aware for exactly this reason. -->

```
## Task Reference
- **Review Anchor**: <40 hex>
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment
- **Off-record evidence**: <round-digest> <one-line reason, no line terminator>
```

### Diagnostic catalogue

**Five** refusal classes × two components. Both are `<prog>:`-prefixed in their own dialect.
Never echoed: a marker's reason (D5) and a lens's recorded qualifier (D9). Always named: the
configured token and its key, because the token is a **validated member of a closed
four-element vocabulary** and the key is a compile-time literal.

> **Corrected during `f-`.** This rule was first written as a *provenance* split — echo it
> because it is "owner-written config rather than model output". That justification does
> not hold: `cwf-project.json` is in neither `script-hashes.json` nor
> `install-manifest.json`, so "owner-written" is an assumption about who last wrote an
> unprotected file that nothing verifies. The bound that actually holds is **set
> membership**, checked by `_refuse_on_states` before any token can reach a message. The
> distinction matters for the widening below, whose key space is open: **any widened key
> space is echoed only after validation against a closed set, and otherwise named by class,
> as the roster diagnostic is.** That is a fourth fixed property, beside union-not-replace.
> The degrade diagnostics obey it already — they name the entry's *index*, never its value,
> because that value is exactly the text that failed validation.
>
> **The `where` field, added during `g-`.** The `configured-state` message also prints an
> attribution — the lens, or the deferred-code heading — which the enumeration above did
> not name at all. It is safe today for the same closed-set reason: `_collect_review_states`
> maps every `## <X> Review` heading through `%lens_of` and leaves the current lens `undef`
> for anything outside the five, so the attribution can only be a canonical lens name; the
> other call site passes a compile-time literal. **The rule, stated so a contributor cannot
> read the enumeration's silence as permission**: the attribution field is echoed only
> because heading attribution is closed-set. Widen that attribution — populate it from a raw
> heading capture, from roster input, or from a per-step scheme — and it must be named by
> class instead.

**Diagnostics `CWF::TaskState` emits on the gate path**, which the refusal lines above do
not cover (added during `f-`; the pre-existing roster `carp` was undocumented too):

```
review round: unusable **Reviewers launched** line in <file>: <class>
closure gate: cwf-project.json could not be read; workflow.closure.refuse-on-states ignored
closure gate: workflow.closure.refuse-on-states must be an array; ignoring it
closure gate: workflow.closure.refuse-on-states entry <i> is not a string; ignoring that entry
closure gate: workflow.closure.refuse-on-states entry <i> is not a recognised state
  (expected one of: capture-absent, deferred, error, findings); ignoring that entry
```

```
cwf-checkpoint-commit: refusing to close <phase> — the review round produced no evidence:
  all N launched reviewers (<roster>) are non-terminal.
  Why: read the last lines of .cwf/changeset-review-capture.log.
  Then either re-run the review round, or ask the owner to record an off-record evidence
  marker: .cwf/scripts/command-helpers/cwf-mark-off-record-evidence --file=… --phase=… --reason=…

cwf-checkpoint-commit: refusing to close <phase> — the review round cannot be judged
  (<undecidable-fence|undecidable-roster>). Fix the file, then re-run.

cwf-checkpoint-commit: refusing to close <phase> — an off-record evidence marker is present
  but unusable (<class>). It is not being read as an exemption.

cwf-checkpoint-commit: refusing to close <phase> — <lens> recorded a state named in
  workflow.closure.refuse-on-states (<token>).
  Either act on that review state, or change the setting. An off-record evidence marker
  does NOT clear this refusal.

cwf-set-status: refusing to set <status> on <file> — <same five classes, same wording>.
```

## Constraints
- Perl core modules only (`use constant` is core); POSIX-only; `use utf8;`.
- Recorded permissions are a ceiling. `cwf-mark-off-record-evidence` is registered in
  `.cwf/security/script-hashes.json` **and** allowlisted in `.claude/settings.json` — the
  sibling `cwf-record-reviewers` carries both, and omitting the allowlist entry would make
  the one documented way past a refusal trigger a permission prompt at exactly the moment the
  agent is blocked. `checkpoint-commit.md` is registered too: it will then bind agent
  behaviour, and a document that binds behaviour is in effect a script.
- `security-review.md` and `plan-review.md` are **already** registered, so editing them fires
  a sha256 mismatch. That goes through the documented hash-update path and is never smoothed.
- No change to `%REVIEW_TERMINAL`, to `--expect`, or to `review_complete`'s behaviour.
- This task's own `f` and `g` phases run the changed gate. The refusal is recoverable in-task:
  it happens before any write, and the marker helper is the documented way past.

## Decomposition Check
- [ ] **Time**: ~1 day. Not triggered.
- [ ] **People**: single worker. Not triggered.
- [ ] **Complexity**: one concern — a gate on one condition — across two modules, two
      helpers, one new helper and four documents. Not triggered.
- [ ] **Risk**: no component needs isolation. Not triggered.
- [ ] **Independence**: the judgement, the gate and the marker are one decision. Not
      triggered.

**Result**: 0 of 5 signals. No decomposition. Unchanged from `a-` and `b-`.

## Validation
- [ ] A new test demonstrates the defect against **current** behaviour — evidence-free fails
      before the change, passes after (`b-` AC6). A coverage check is not a substitute.
- [ ] `review_complete`'s observable behaviour is unchanged — the existing suite is the check,
      including the dangling-`Report:` cases that distinguish the two terminality notions
- [ ] Every `ROUND_*` constant and every refusal class is reachable by a fixture
- [ ] `%PHASE_BEARS_REVIEW` agrees with the three declaring sites
- [ ] The gate refuses **before** any write — proven by the file being byte-identical after a
      refusal
- [ ] A malformed, out-of-section or digest-mismatched marker does not open the gate
- [ ] `off_record_evidence_set` croaks on a newline-bearing reason, and no forged
      `- **Review Anchor**:` line reaches the file
- [ ] The anchor does not advance on a marked round
- [ ] **D9**: with the list empty, absent, malformed, **or the config file unparseable**,
      behaviour is identical to the default — and the floor still refuses in every case
- [ ] **D9**: a configured state refuses, matched against each separator the corpus actually
      uses (`—`, `.`, `,`, `(`, `→`), plus a mixed round with one bare-terminal lens and one
      dash-qualified lens — the missed-refusal case a colon split would have produced
- [ ] **D9**: config entries differing in case or surrounding whitespace resolve identically;
      `findings` never matches `no findings`
- [ ] **D9**: the terminality test is provably unchanged — `%REVIEW_TERMINAL` still matches
      the whole recorded value, and the single extraction does not leak into it
- [ ] **D9**: `no findings` is refused *as a configuration value*; `capture-absent` is
      **accepted** and refuses a four-clean-plus-one-absent round
- [ ] **D9**: `deferred` refuses against an over-cap **heading** fixture and against a
      `**State**: deferred` fixture, and the two are distinguished
- [ ] **D9**: the knob refuses **with the roster line absent** — the denominator, not the
      roster, is the domain
- [ ] **D9**: `configured-state` is reachable, carries its own diagnostic naming the token and
      the key, never echoes a lens's qualifier text, and **does not** offer the marker; an
      off-record marker does not clear it
- [ ] **No false refusal**: a fully-reviewed round closes under every shape — plan with
      reports present, plan with reports swept, exec, zero-launched/over-cap — and an
      unresolvable `$repo_root` does not cause one

## Plan Review — design (run 1, SUPERSEDED — retained as evidence)

Reviewed revision `9c1883600674dd4d2eecf18e8084eedcda0f9499`, run key `9c1883600674`, before
D9 existed. All five lenses returned findings and all were applied; the reports are preserved
under `plan-reviews/design/9c1883600674/`. **States stripped to prose** per
`plan-review.md` — a retained block must not carry live `**State**:` lines, or a top-down
reader reaches this run instead of the current one. The dispositions are in each preserved
report's Author Response block. The current block is the last one in this file.

## Plan Review — design

Plan revision reviewed: `c2d7f732017d19830b967c8dd1a1081e3b00f8b3`
Run key: `c2d7f732017d`

Re-review of the **D9 amendment** (`workflow.closure.refuse-on-states`). D1–D8 unchanged
from run 1. All five lenses returned findings; all were applied.

### Security Review

**State**: findings

Summary: D9's floor is genuinely unconfigurable and the split-on-colon hazard is correctly bounded, but the knob's domain is written as "any launched lens", which scopes it to the roster and makes deleting one `**Reviewers launched**` line a silent off switch for configured strictness; the design also never says whether an off-record marker clears a `configured-state` refusal (making it clearable by the D7 self-certification residual), excludes `capture-absent` on a floor claim that is false for mixed rounds, and adds a fifth refusal class with no diagnostic — whose natural wording prints a lens's model-written qualifier text into an agent-read sink, reopening the AC4.5 sink closed last round.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/design/c2d7f732017d/security.md`

### Best-Practice Review

**State**: findings

Summary: D9 adds a fifth refusal class (configured-state) with no entry in the refusal table or the diagnostic catalogue, and the nearest existing message names a remedy that does not apply to it; the worked example's "deferred" token cannot match the rule D9 states, since deferred code review is a heading-level property and never a lens recorded state; and barring capture-absent from the vocabulary leaves the four-clean-plus-one-absent round both closing by default and unconfigurable, which the floor does not reach

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/design/c2d7f732017d/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new strictness knob is design-only — the finished implementation and testing plans contain no trace of it, and the two agent-facing skill files it must edit are missing from the component list; it opens the closed refusal-class set without adding the fifth class or its diagnostic; and it adds a second colon-splitting parser of the review-state field that the existing single walk could produce once

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/design/c2d7f732017d/improvements.md`

### Robustness Review

**State**: findings

Summary: D9's matching rule rests on a premise plan-review.md refutes — well-formed records carry a BARE token on the **State**: line, and the qualifiers that do occur in the corpus are em-dash/comma/period, never colon — so the colon-split misses a findings lens in a partial round (missed refusal); `deferred` in the vocabulary names the state line but not the over-cap `_has_deferred_code_review` heading, which is the case an operator means and which still closes; the new `configured-state` class is absent from D2's declared closed set and from the four-class diagnostic catalogue and has no recovery path (the marker helper refuses non-evidence-free rounds), so its diagnostic must not offer the marker; the knob is scoped to "launched" lenses rather than D1's union denominator, leaving unrostered sections and absent/capture-absent sections unspecified; and load_config swallows a JSON parse error returning undef, so an unparseable cwf-project.json (or a cwd where the root resolves elsewhere) degrades the strictness knob to [] with no warning at all, which also breaks the "root-independent by construction" claim in Interface Design.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/design/c2d7f732017d/robustness.md`

### Misalignment Review

**State**: findings

Summary: D9 ships "deferred" in the knob's vocabulary but deferred is never a lens state (it is a heading match in _has_deferred_code_review), so that value can never fire; the key is placed in the security-review-changeset namespace though it governs both classification contracts and is read by CWF::TaskState; no documentation site is named for the key; CWF-PROJECT-SPEC.md is missing from the artefact list; and the list-valued key is named singular against the file's plural convention

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/design/c2d7f732017d/misalignment.md`

**No report fired the harness injection detector this round** (two did in run 1, and those
preserved files carry their notices).

**One reviewer claim was refuted by evidence rather than applied**: the security lens recorded
in its not-findings that both exec SKILLs are hash-registered. They are not — neither appears
in `script-hashes.json`, as the improvements lens independently reported and a grep confirms.
Following it would have added a phantom hash-update step.

**A defect in a shipped contract was found and is not fixed here**: `plan-review.md` mandates
the bare token on the `**State**:` line twice, then writes a colon-qualified token on that
line as its own worked example. Backlog item; recorded in D9 so the example is not read as
licence.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design shipped essentially as specified. The round taxonomy, the refusal classes, the
two-notions-of-terminality split, the recorded-launch test and the off-record evidence marker
all landed with the shapes designed here. Two design statements were corrected against
evidence during execution:

- **The root-independence claim was too narrow, twice.** Corrected in `f-` to "the floor
  only", with the residual named as "a different repository"; `g-`'s security lens showed
  that was still too narrow, because `_config_search_paths` ends in three **cwd-relative**
  names pushed unconditionally — no git root required. D9's wording and `closure_refusal`'s
  POD now say so, and TC-53 measures it.
- **The `configured-state` echo rule was silent about the `where` field.** The enumeration
  named only the token and the key, while the diagnostic also prints an attribution. Safe
  today (the attribution comes from a closed set), but the silence would read as permission
  to widen it. The clause is now stated.

## Lessons Learned
**A ~265-line heading is not addressable by this repo's own tooling.** D9 sits under a single
heading, and `cwf-markdown-reader section` keys on headings — so D9's sub-decisions cannot be
fetched individually, which makes the largest decision in the document the most expensive one
to consult later. Found in `g-` and correctly not fixed there (restructuring the artefact two
reviewers had just read); carried to the retrospective as a convention candidate.

**Correct a refuted claim by re-deriving it from source, not by narrowing it to exclude the
counter-example.** The first correction to the root-independence claim shrank the wording to
fit the case that had just been shown, and was still wrong. The second re-read
`_config_search_paths` and built a test.
