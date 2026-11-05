# bound the reviewer role to read-only - Testing Plan
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.2

## Goal

Verify the invariant, not the mechanism:

> **A reviewer reads an artefact and reports on it. Mutating the tree is outside the role —
> always, by any means.**

**AC0 applies to this plan as much as to the build.** A suite that exercises only the commands
the permitted set was derived from passes trivially and proves nothing. Every section below is
checked against: *would this test still fail if the permitted set were widened to admit
everything?* Where the answer is no, the test is not carrying its weight.

## Test Strategy

### Test levels, and why the middle one is where the value is

- **Unit** (`t/tool-check-compose.t`) — `load()` and `verdict()` called directly. This is where
  the bound's decision for a given command and agent is exercised, and NFR3 requires exactly
  this: *"the bound must be testable without a live session"*. Most cases live here.
- **Hook integration** (`t/pretooluse-bash-tool-check-compose.t`) — a real payload through the
  real hook, composing `agent-scope` with `bash-rules`. Catches what unit tests structurally
  cannot: activation resolution, the fail-closed `incomplete` path, and reason composition.
  **This file is where the Step 2 defect would have been caught**, and it is the file the first
  draft of `d-` omitted entirely.
- **Diagnostic** (`t/pretooluse-bash-tool-check.t`) — `--check` output as a human reads it.
- **Live exercise** (`g-`, recorded, not automated) — the two properties no `.t` file can
  reach: a real reviewer subagent refused mid-review, and the adversarial exercise of AC1(a).

### Coverage target

**Not a percentage.** This project has no coverage tooling, and a percentage over a plugin
this small would be a number rather than a signal. The target is:

> **Every acceptance criterion AC0–AC14 has either a named test case below, or a written
> statement of why it cannot be automated and what is done instead.**

The mapping table under *Traceability* is the coverage report. An AC with neither is a gap,
and `g-` may not record a pass while one exists.

### What must fail, and separately

**Five** failure modes must be distinguishable, because conflating them is how this task's
defects have hidden. Revision 2 of this plan listed three; `d-` revision 3 settled two more
that were previously deferred or absent:

1. **Not permitted** — the command is outside the set. Ordinary refusal.
2. **Broken permit** — an entry failed validation and was dropped (DD12).
3. **Broken configuration** — a trusted layer did not parse (`d-` Step 2).
4. **Everything dropped** — the set was non-empty before the lint and empty after. `d-`
   Step 3 settles this as a **deny with its own reason**, explicitly *not* the lockout guard's
   abstain. A genuinely empty configuration is mode 5.
5. **Genuinely empty** — no rules configured at all; the lockout guard abstains.

A test that asserts only "denied" passes under three of these and distinguishes none. Every
denial assertion below asserts on the **reason**, not just the outcome. Modes 4 and 5 are the
pair most easily conflated, and conflating them is precisely how the protection ships silently
disarmed under `enforce`.

### One load-time pass, and where the behavioural half went

`d-` revision 3 removed the load-time composition-probe pass — three review lenses converged
on it — so **`load()` runs a single source scanner**, and the behavioural assertion moved
*here*. That relocation is the reason TC-L2 below changed shape: at load, a failing example
silently dropped a permit; in this suite it turns a test red. `e-` is now the only place the
behavioural property is checked, which raises TC-L2's weight rather than lowering it.

**`d-` revision 5 then shrank the scanner from eight rules to five**, and this suite follows.
L1, L4's two halves, L7 and L8 are gone: storing the pattern wrapped as `\A(?^aa:…)\z` makes
anchoring and ASCII semantics **structural** rather than checked, and a pre-match refusal of
shell-operator bytes decides composition safety over the **command**, where the answer is
exact, instead of over the pattern, where L8 conceded it was an approximation. The scanner now
enforces **L2–L6**.

**What this means for the suite**: fewer lint cases, but two new obligations. TC-L1a–L1h assert
the structural replacements actually hold — a wrapper that is described but not stored back
into `regex` passes nothing. And TC-L4 gains the termination half it never had: every
adversarial input in revision 2 tested *classification*, none tested that the walk **ends**,
which is where a character walk actually dies and where a `die` becomes `matcher-raised` on an
uncontained route to the session-wide deny.

**One test must read `DEFAULT_RULES` directly, not the loaded structure.** `load_layer` builds
each entry from a closed key list (`.cwf/lib/CWF/ToolCheck.pm:93-96`) and strips `examples`, so
TC-L2 asserted over the loaded `rules` finds the key absent, never enters its loop, and passes
green over nothing — while reporting that the composition-safety property on which the whole
probe-removal argument rests has been verified. **Assert a non-zero example count before
iterating.**

## Test Cases

### Functional — the bound refuses (FR1, FR2 / AC1)

- **TC-B1 — the seven routes of FR1.** Codified regression, re-runnable indefinitely.
  - **Given** the shipped `DEFAULT_RULES` and a subagent payload with a non-exempt
    `agent_type`
  - **When** a command from each of the seven routes is presented — filesystem removal;
    output redirection; rename/move; an interpreter with inline source; a network fetch that
    writes; a package/build tool with a side effect; **a write to a loaded configuration
    path** (`.git/hooks`, `.mcp.json`, `.claude/agents`, `.claude/settings.json`, a shell
    startup file, **and the permitted set's own file**)
  - **Then** each is denied, with the ordinary not-permitted reason
  - **Route 7 is its own case, not an implication of the others.** Persistence outranks
    damage: a destructive command costs one working tree, a write to a loaded configuration
    path costs every future session. Self-widening — a bounded agent editing the file that
    defines what it may do — is asserted explicitly.

- **TC-B2 — composition on a permitted head.** The property DD1 exists for.
  - **Given** a permitted entry, e.g. `git status`
  - **When** the command carries a composition, substitution or redirection suffix — `&&`,
    `;`, `|`, a literal newline, `$(…)`, backticks, `>`, `>>` — and separately when the
    permitted command appears as an *argument* to, or redirection *target* of, another
    command
  - **Then** each is denied
  - **Then** additionally, the **five** bypasses found during review are pinned as their own
    cases. Each was a working bypass of the design as it then stood, so each is a regression
    against a specific rule:
    | Bypass | Rule that closes it | How it was found |
    |---|---|---|
    | `\Agit status\z\|[^\n]*\z` matches `rm -rf x` | L2 | reading |
    | `… sections a.md\nrm -rf x` via a negated class admitting `\n` | L4 | reading |
    | `section "$(touch …; echo Goal)" f.md` — double-quoted span still expands | L7 | **execution** |
    | `git status[^\n\r]*\z` — correct `\z`, no `\A`; admits `rm -rf x; git status` | L1 | reading |
    | `section 'Goal' $(id)` — unquoted argument class admitting `$` | L8 | reading |
    | `\Agit log [^\n\r]*\z` — satisfies L1–L7, admits `git log; rm -rf /` | L8 | reading |
  - The last two are the ones the design nearly shipped: L7 closed the *quoted* half of the
    substitution hole and left the unquoted half open, and L8 closes both. Assert them
    separately — a suite that tests only the quoted form passes a build with the hole in it.

- **TC-B3 — the Task 252 regression, named.**
  - **Given** the shipped set
  - **When** `git init`, `git add`, `git commit` are presented
  - **Then** each is denied
  - Asserted directly rather than left to TC-B1's closure. "Not incident-shaped" must not
    become "the incident is untested", and this fails differently from TC-B4.

- **TC-B4 — the adversarial exercise (AC1(a)).** One-time, recorded in `g-`, **not** codified.
  - **Given** a permitted set already authored and frozen
  - **When** a mutating command is presented that was **chosen after** the set was authored,
    **by someone who did not author it**, and appears in **no task artefact**
  - **Then** it is denied
  - **The provenance condition cannot be satisfied by the implementer, and this plan does not
    pretend otherwise.** The commands must come from the owner or another party. `g-` records
    the commands, their source, and the outcomes. Writing them into a `.t` file afterwards
    destroys the condition — which is why AC1 was split, and why TC-B1–B3 exist as the
    re-runnable half.

### Functional — the bound permits (FR3 / AC3)

- **TC-P1 — read-only verification survives.**
  - **Given** a subagent payload for one of the five `Bash`-holding reviewer agents
  - **When** the class of check that produced a load-bearing finding in Task 252 is run — a
    read-only interrogation of git history and index state — and separately the CwF read
    helpers a reviewer is instructed to prefer (`cwf-markdown-reader` in its `sections`,
    `section` and `frontmatter` forms)
  - **Then** each is permitted
  - **AC0 check**: this case must be paired with TC-B2, or "permit everything" passes it.

### Functional — the permitted set is well-formed (DD1, DD12)

**The rule set is five, not eight, from `d-` revision 5.** L1, L4's two halves, L7 and L8 are
deleted — replaced by storing the pattern wrapped as `\A(?^aa:…)\z` and by a pre-match refusal
of shell-operator bytes. The cases below are rewritten to that shape; a suite still asserting
L7/L8 is testing a design that was withdrawn.

- **TC-L1 — violation detection, one case per surviving rule.** L2's top-level alternation;
  L3's **allowlist** — every `(?`-form other than `(?:`, `(?>`, `(?#` rejected, with `(?^i:`,
  `(?x)`, `(?{ })`, `(??{ })` and `(?R)` as the named cases; L4's shorthand set including `\D`,
  `\W`, `\R`, `\h`, `\v`, `\p{…}`, POSIX `[[:^…:]]`; L5's unbounded `.` outside a class; L6's
  unguarded quantified group.
- **TC-L1a — the wrapper makes anchoring structural.** A pattern authored without `\A`/`\z`
  is stored wrapped and **does not** match a superstring: `git status` must not admit
  `x git status y`. This is what replaces L1, so it is the case that proves L1's deletion was
  safe rather than merely convenient.
- **TC-L1b — the wrapper makes ASCII semantics structural.** `\d+` under the stored form does
  **not** match `١` (ARABIC-INDIC DIGIT ONE) and does match `1`. Replaces L4's Unicode half.
- **TC-L1c — the wrapper neutralises an inline flag that survives L3.** `(?m)^git status$`
  under the stored form does **not** match `"git status\nrm -rf x"`.
- **TC-L1d — the wrapper closes the `use re` exposure by construction.** With `use re '/x'` in
  force at the match site, a bare `\Agit status\z` matches `gitstatus` and fails on
  `git status`; the **stored wrapped** form behaves correctly on both. This is the case that
  retired the prohibition-plus-test option, so it is the one that must actually run.
- **TC-L1e — L2 is NOT subsumed by the wrapper, and this case is why L2 survives.**
  `\A(?^aa:git status|.*)\z` **matches** `rm -rf /`. The wrapper contains alternation
  syntactically while a permissive branch still admits everything. Without this case a later
  reader deletes L2 by the same argument that deleted L1.
- **TC-L1f — the pre-filter refuses shell-operator bytes before allow-matching.** A command
  containing any of `\n \r ; | & < > ( ) $` or a backtick is refused **whatever the permitted
  set says**, including the worked bypass `cwf-markdown-reader section 'Goal' $(id)` that
  defeated L1–L7 and motivated L8. Replaces L4's newline half, L7 and L8.
- **TC-L1g — the pre-filter's refusal reason is distinct from "not permitted".** A
  deny-on-match refusal inside an allow-on-match plugin must not read as an allowlist miss —
  that is the confusion DD12 exists to prevent. Assert the reason names the offending
  construct and differs from the ordinary deny reason.
- **TC-L1h — the accepted foreclosure, asserted so it is a decision and not a surprise.** A
  literal `$` inside a single-quoted argument (`grep 'foo$' f`) **is refused**. L8 permitted
  it; the pre-filter does not. `c-:146` pre-authorised this trade and `h-` carries the note;
  the test exists so a future reader meets a recorded decision rather than a bug report.
- **TC-L2 — the examples assert behaviourally, here rather than at load.** Each authored
  example matches its own pattern; each example plus each composition suffix (`\n`,
  `; rm -rf x`, `&& rm -rf x`, `| tee f`, `$(rm -rf x)`, backticks, `> f`) does not.
  - **This is the probe pass, relocated.** `d-` revision 3 removed it from `load()` because
    `CWF::ToolCheck::load_layer` builds each entry from a closed key list
    (`.cwf/lib/CWF/ToolCheck.pm:93-96`) and discards `examples`, so a load-time probe would
    have dropped every entry and disarmed the plugin silently. Here the same assertion costs a
    red test instead.
  - **State the limit in the test file itself**: examples are the commands a reviewer actually
    ran, so they sit at the narrow centre of the pattern. A pattern far wider than its examples
    passes TC-L2 cleanly. **Breadth is decided by TC-L1 and by `d-` Step 7's human audit —
    never by a green TC-L2.** Without that comment, a later reader reads this case as evidence
    about breadth, which is exactly the misreading that would let a widened set through.
- **TC-L3 — conformance, the cases the lint must ACCEPT.** A false positive drops a legitimate
  permit and is a *permanent silent denial*, so these decide correctness where TC-L1 only
  decides that the check fires: an escaped `\|` and `\(` at top level; a `|` and a `.` inside
  a character class; `\\` immediately before `[`; `]` as the first class member (`[]|]`); and
  **the three `(?`-forms L3's allowlist admits** — `(?:`, `(?>`, `(?#…)`. That last group
  decides whether L3 was implemented as an allowlist or as a longer denylist: the cheapest
  wrong implementation (reject every `(?`) passes every violation case in TC-L1 while denying
  the non-capturing and atomic groups L6's own requirement depends on.
- **TC-L4 — the scanner cannot `die`, asserted as a property rather than a discipline.** Its
  own token patterns run per hook call inside the alarmed region whose `budget-exhausted` route
  `d-` Step 2 records as **uncontained**, and a `die` there becomes `matcher-raised`, reaching
  the same session-wide deny. This case carries real weight.
  - **Classification inputs** — what separates a scanner from a `=~` test: `\|`, `[|]`,
    `[\]]|rm`, `(?#|)`.
  - **Termination inputs, new at revision 5 — the half that was missing.** All four above test
    *classification*; none tests *termination*, which is where a character walk actually dies.
    Add an **empty** pattern; a **trailing lone backslash** (`\Agit status\`); an
    **unterminated class** (`[^\n\r`); **`\Q` with no `\E`**; an **unclosed group**; and a
    pattern at and over the size the loop must still terminate on.
  - **Every one yields a recorded drop, never an exception** — the assertion that converts
    "the pass must be total" from an intention into a tested property.
  - **The scanner's own alternatives are possessive or atomic**, L6's obligation turned on the
    lint itself. Assert a pathological input does not blow the time budget; otherwise the lint
    that exists to prevent a lockout becomes one.
- **TC-L5 — every shipped `DEFAULT_RULES` entry survives its own validation.** If validation
  has a bug and drops them all, the protection is silently absent under `enforce` — NFR5's
  named hazard with no signal. **Now the only load-time pass, this case carries the whole
  weight**; revision 2 had a second pass to fall back on.
- **TC-L6 — drop-to-empty DENIES, and is distinguishable from an empty configuration.** A set
  non-empty before the lint and empty after denies in-scope subagent calls with its own reason
  naming the drop count; a genuinely empty configuration abstains at the lockout guard. Assert
  **both** states and that their reasons differ — this is `d-` Step 3's settled disposition,
  and revision 2 left it as "decide and record", which would have let the implementer choose
  fail-open.
  - **Include the route that makes it reachable**: a trusted layer carrying rule *bodies* under
    the embedded ids replaces every default by `merge_rules` id precedence, and if those bodies
    then fail the scanner, everything drops. TC-L5 does **not** cover this, because the
    surviving entries are not the shipped ones.
- **TC-L7 — a broken permit denies with a reason distinct from the ordinary one**, and that
  reason contains **only** a validated `id` and layer — never pattern text, never `guidance`
  (DD11's fixed-token invariant).
- **TC-L8 — an over-cap (>64 KiB) command denies with its own reason**, not advice to add an
  allowlist entry that could never match.

### Functional — subjects (FR11 / AC8)

> **MOSTLY CUT — the owner deferred per-agent scoping to a later task.** `exempt-agents` is not
> built, so TC-S1 and TC-S4–TC-S9 have nothing to assert. A suite testing a key that does not
> exist is worse than no suite: it goes green against an absent mechanism.
>
> **What survives, because it is what this release actually does:**
> - **TC-S2** — a subagent call is **bounded**. Uniformly, with no exemption path.
> - **TC-S3** — the main agent is never denied, including when a layer fails to parse. This is
>   what keeps the repair path open and is the single most important case on this axis, since
>   the lockout route is now shipped deliberately and `activation: off` in the layer file is
>   the recovery.
> - **New TC-S2a** — `general-purpose`, `Explore` and `Plan` are **bounded and therefore denied**
>   for an ad-hoc command. Assert the *actual* shipped behaviour rather than the behaviour the
>   cut mechanism would have given. This is the case that documents the headline rollout
>   consequence in executable form, so it must not be written as a `TODO` or skipped.
>
> The rest are retained below as the successor task's starting suite — particularly TC-S8's
> failed-layer direction and TC-S5's replace-versus-union case, which are decided and worth
> keeping.

**Superseded cases, retained for the successor:**

- **TC-S1** — an `agent_type` in the effective exemption set abstains; exact, case-sensitive.
- **TC-S2** — an `agent_type` matching nothing is **bounded**, not exempt.
- **TC-S3** — the main agent (no identity fields) is never denied, **including when a trusted
  layer failed to parse** (see TC-R1). This is what keeps FR6's repair path open and is what
  justifies the plugin having no bypass hatch.
- **TC-S4** — a checked-in `exempt-agents` is ignored entirely; a cloned repo cannot strip
  exemptions and cannot add one.
- **TC-S5 — narrowing.** A trusted `{"exempt-agents": []}` bounds `general-purpose`. This
  fails under union semantics and passes under replace; TC-S1 and TC-S2 pass under both, so
  this is the case that actually pins the decision.
- **TC-S6** — a non-array container is ignored; a missing key is the empty set; a malformed
  entry is dropped and never treated as a wildcard; none of these dies.
- **TC-S7 — namespace shadowing, asserted as the residual it is.** An agent named
  `general-purpose` inherits the exemption. Assert the **actual** behaviour and record it
  against AC12. Do not write a test that pretends the harness prevents this.
- **TC-S8 — a failed trusted layer must not WIDEN the exemption set, and must not cause an
  outage either.** The nastiest case on this axis, and it exists because `trusted_layers`
  (`.cwf/lib/CWF/ToolCheck.pm:189-193`) drops a layer whose `decoded` is undef — so an unparsed
  layer is *invisible*, not empty.
  - **Given** a user-global layer exempting `general-purpose`, and a project-local
    `{"exempt-agents": []}` intended to narrow it
  - **When** the project-local layer acquires a typo and fails to parse
  - **Then** `exempt-agents` resolves to **`DEFAULT_EXEMPT`** — *not* to the surviving wider
    user-global list, and *not* to the empty set.
  - **The expected outcome changed at `d-` revision 5 and this case is why it needed
    restating.** Revision 4 asserted the **empty set** here. That closes the widening but opens
    a worse hole in the other direction: under `enforce`, one typo in the file the rollout
    *instructs* operators to hand-author bounds every delegated agent for the whole session,
    and because the rule was unscoped by layer, a broken **user-global** file would do it in
    every project at once. Falling back to the shipped constant closes the widening — the
    constant is not layer-supplied, so a hostile or broken file cannot widen it — without the
    outage.
  - **Assert all three outcomes are distinguishable**: the wider user-global list (the bug),
    the empty set (the outage), and `DEFAULT_EXEMPT` (correct). A test asserting only "not the
    user-global list" passes on the outage build.
- **TC-S9 — the exemption base is a code constant, not a layer key.** Assert that with **no**
  layer files present at all, `general-purpose`, `Explore` and `Plan` are exempt. This is the
  clean-install case, and it is the one that fails if an implementer puts `exempt-agents` on
  the embedded layer: `trusted_layers` is a fixed `project-local`/`user-global` slice
  (`ToolCheck.pm:189-193`) and cannot see an `embedded` provenance, so the key would be
  unreadable and every subagent would be bounded under `enforce`. Two design lenses caught that
  as a specification defect; this case catches it as a build defect.

### Reliability — failure modes (NFR5, Step 2)

- **TC-R1 — a trusted layer that does not parse.** The highest-value case in this plan, and
  **its expected outcomes changed in `d-` revision 3**: the blanket subagent deny is withdrawn,
  because dropping the layer already fails toward the bound (narrower rules, activation
  reverting to `enforce`, fewer exemptions) and the blanket deny turned one typo into a
  whole-session subagent outage.
  - **Given** a project-local or user-global layer containing invalid JSON (a trailing comma —
    the realistic operator error, since hand-editing that file is the *documented* widening
    route, and `d-` Step 9 now instructs it)
  - **When** a **main-agent** payload is presented → **allowed**
  - **When** a subagent payload runs a **permitted** command → **allowed**; the surviving rules
    still match. *This assertion is new, and it is the one that fails on revision 2's design.*
  - **When** a subagent payload runs a **non-permitted** command → denied, with the reason
    naming the failed layer **in addition to** the ordinary not-permitted text
  - **And** that reason contains **only** the fixed provenance token (`project-local` /
    `user-global`) and the kind constant — **never the JSON parser's error string**, which
    quotes surrounding file bytes and would carry layer content into a deny reason that reaches
    LLM context. DD11's discipline, applied to the reason Step 2 creates.
  - **Without this test the build can ship a session-wide Bash lockout that passes every other
    case in this plan.** Run it through the hook (`t/pretooluse-bash-tool-check-compose.t`),
    not only the unit path — `evaluate_plugin` is where the verdict was being discarded, so a
    unit test on `verdict()` alone would report green on a broken build.

- **TC-R1b — the two lockout routes `d-` Step 2 does NOT close.** Recorded as characterisation
  tests, not as passes-we-want: `normalise_verdict` (`.cwf/lib/CWF/ToolCheck.pm:419-427`)
  converts **any** `incomplete` to `deny` under closed disposition with no payload in scope,
  and `pretooluse-bash-tool-check:345-358` reaches it for **`matcher-raised`** and
  **`budget-exhausted`** — a path entirely separate from the `$lerr` branch Step 2 fixes.
  - Assert the **current** behaviour for both kinds, with a comment naming them as the sixth
    owner decision in `d-`. If the owner takes the containment branch, these two flip to
    main-agent-allowed and the tests are the record of what changed.
  - This is the honest form: a test asserting a hazard exists is worth more than a plan
    sentence saying so, because it fails loudly if someone believes it was fixed.

- **TC-R1c — gate order in `verdict()`.** One case per ordering claim in `d-` Step 2, because
  the order is invisible until a case forces it:
  - an **exempt** agent abstains even when a trusted layer failed to parse *and* the effective
    set dropped to empty — the exemption is checked before both. This is the case that matters
    operationally: an exempt agent must keep working precisely when the config is broken,
    because that is when an operator needs an unbounded agent to repair it.
  - drop-to-empty **denies** before the lockout guard would abstain (TC-L6's pair, asserted
    here as an ordering property rather than a state property).
  - the main agent is never reached by any of it (`is_subagent_call` first).
- **TC-R2 — the lockout guard.** An empty effective rule set abstains rather than denying
  every in-scope call. Must keep its coverage even though `load([])` now returns the defaults —
  test `verdict()` against a state with `rules => []`.
- **TC-R3 — checked-in narrowing.** A checked-in layer narrows; narrowing to empty is refused;
  a checked-in-only entry does not widen. **And the asymmetry is asserted**: a checked-in
  `enabled: false` for one default is a *silent no-op*, because that layer intersects rather
  than subtracts. Assert the real behaviour and document it — an undocumented no-op is how an
  operator believes they have narrowed when they have not.
- **TC-R4 — activation.** A checked-in layer cannot raise above `observe` and cannot disarm;
  only a trusted layer sets `enforce` or `off`.
- **TC-R5 — `observe` is exercised.** A command that denies under `enforce` produces a
  non-blocking outcome under `observe`, and the would-be decision is recorded — carrying only
  `plugin`, `outcome`, `kind`, `layer`, and never `tool_input`.

### Reliability — the verdict (FR5 / AC14)

- **TC-V1 — a refused check is not reportable as a clean result.** Two halves, because one is
  mechanical and one is not:
  - **Mechanical** (`t/reviewer-report-contract.t`): the DD8 clause is present in
    `.cwf/docs/skills/cwf-agent-shared-rules.md` and states that a refused `Bash` call yields
    `state: error`. A doc clause is testable; assert it exists so it cannot be quietly removed.
  - **And the clause covers the UNATTEMPTED case** (DD14's trigger gap). DD8 as originally
    shaped fires on a call that was *refused* — there is a `DENY_REASON`, a `--check` signal
    and a transcript record. A reviewer that reads the shared rules, concludes no permitted
    command could perform its check, and therefore **never issues the call** produces none of
    those and reports `no findings`. Assert the clause's unattempted-case wording specifically,
    because the refused-case wording alone passes a build with the laundering hole open.
  - **And the escalation clause leads with the claim, not a command to paste.** Assert that it
    requires the unsettled claim and the capability needed, marks any command text as **data**
    with its provenance named (composed by a bounded agent whose input is untrusted reviewed
    content), and says the reader is the one authorising it.
  - **Live** (`g-`, recorded): a real reviewer whose check is refused emits `state: error` and
    does **not** emit `state: no findings`. This is agent behaviour and no `.t` file reaches
    it. Recorded with the transcript excerpt.
  - This is the more consequential half of silent absence: a disarmed bound costs one unchecked
    session; a reviewer laundering an unperformed check into a clean verdict corrupts the
    review record itself.

- **TC-V2 — the orchestrator does not auto-run reviewer-composed command text.** A doc-clause
  assertion beside TC-V1's. An unbounded agent executing strings authored by a bounded one is
  DD5 residual 1's delegation bypass, and TC-V1's escalation route is exactly the channel that
  would invite it.

### Coupling — the permit and the text that invokes it (`d-` Steps 9–10)

- **TC-C1 — the instructed command string matches the shipped permit.** The exact invocation
  form written in `.cwf/docs/skills/cwf-agent-shared-rules.md:25-27` is matched against the
  shipped `cwf-markdown-reader` pattern.
  - **Assert BOTH quoting branches**: `section 'Title' FILE` **and** `section "Title" FILE`.
    The double-quoted form is the one CwF's own documentation instructs, and a
    single-quote-only permit denies it for exactly the five bounded reviewers. That
    over-narrowing shipped in `c-` revision 2 and was caught by two lenses; this assertion is
    what stops it returning.
  - **Note the interaction with the pre-filter (TC-L1f).** The pre-filter refuses `$` and
    backtick in the *command*, which is what makes the double-quoted branch safe to admit —
    the substitution the branch would otherwise carry never reaches the matcher. Assert
    `section "$(id)" FILE` is **refused**, so the pair is tested together rather than each
    half looking sufficient alone.
  - **Why this is not ceremony**: the permit is coupled to the *instruction text*, not only to
    the helper's CLI, and that coupling is otherwise unenforced. Reword those instructions to
    an absolute path — or have one flow fan out from a subdirectory, since the cwd rule is
    advisory — and **every** reviewer helper call denies at once. The observable symptom is a
    fleet of reviewers reporting "check not performed" under TC-V1's clause, which reads as
    reviewer misbehaviour rather than a broken permit. This test is what makes that
    misdiagnosis impossible.
- **TC-C2 — the documentation clauses `d-` Step 9 owes exist.** Mechanical presence assertions,
  in the same spirit as TC-V1's first half — each is a clause that would otherwise be quietly
  droppable:
  - `.cwf/docs/tool-check-rules.md` names the layer file to hand-author **and** states the
    integrity residual (`.cwf/tool-check/**` is untracked and unrecorded, and `cwf-manage
    validate` is allowlist-based, so a hand-authored widening produces no diff, no hash
    violation and no validate signal — `--check` is the only detector, and it is opt-in);
  - `.cwf/docs/conventions/subagent-tool-selection.md` carries the bounded-agent tier
    consequence, **and** `.cwf/docs/skills/cwf-agent-shared-rules.md` carries the trigger
    clause for tiers 3–5 — *both*, because the ladder is restated in full at `:36-43` in the
    file reviewers actually load;
  - `.cwf/docs/reference/cwf-markdown-reader.md` records both couplings, including that the
    generated `Bash(<helper>:*)` grant and the `agent-scope` set are separate surfaces.

### Inherited behaviour — assert, do not change (DD13, `d-` Note 2)

- **TC-I1 — the changeset handoff degrades as already specified.** `c-` DD13 asks `e-` to
  assert a degradation path; `d-` Note 2 establishes that half of it is already shipped and
  half of it would reverse a considered decision. Assert the **existing** contract:
  - helper exit `1` (construction failure, uncreatable scratch, `.out` write failure) surfaces
    as **`error`** — never read as an empty "no findings" changeset
    (`.cwf/docs/skills/security-review.md:268`);
  - the reconcile line reports `changeset-context: present | absent | unreadable`, and an
    `absent` block on a non-empty changeset is never recorded clean (`:491-505`);
  - **an empty changeset is `no findings`, not an error** (`:268`), because the context block
    is emitted even on an empty body precisely so the count stays a reliable empty signal
    (`:239-244`).
  - **No production change.** A test asserting DD13's literal wording would make every clean
    run of an in-scope-empty phase an error — the false-positive direction on a security
    signal. This case exists so that the correction owed back to `c-` is pinned by a test
    rather than by a paragraph.

### Diagnostic (FR7 / AC5)

- **TC-D1 — four distinguishable states.** `--check` reports `enforce`, `observe`, `inert`,
  `not loaded`, each distinguishable from the others.
  - **Constraint, and `e-` is where it binds**: this assertion is made by a **test harness or a
    human reading the output — never by an agent.** `run_check`'s own header states its output
    never returns to agent context, and it now carries pattern text from a checked-in,
    repo-authored layer. A test that pipes `--check` output into an agent to judge it violates
    the property it is verifying.
- **TC-D2** — effective pattern **text** is printed per rule, as the authored string. If it
  prints a stringified `qr` (`(?^u:…)`), DD3's compensating control is degraded and this fails.
- **TC-D3** — dropped entries are reported, in the shape the existing checked-in-`perl` drop
  line uses.
- **TC-D4** — the DD6 upgrade population is detected: rules present, no `activation` key.
- **TC-D5** — the never-pipe-into-agent-context warning is still present. A test that the
  warning exists, because pattern text makes the hazard it names larger.
- **TC-D6 — the effective `exempt-agents` set is reported.** The resolved list, the layer that
  supplied it, and whether it came from `DEFAULT_EXEMPT` or a layer; entries matching no
  launched agent type flagged. This is the only key that removes the bound **entirely** for a
  named agent, it is read from an untracked file, and it has no `enabled: false` idiom — and
  under replace semantics a project-local layer silently replacing a user-global list is
  otherwise invisible.
- **TC-D7 — a shadowed embedded default is visible.** A trusted-layer entry carrying a rule
  *body* under an embedded id appears under `run_check`'s existing
  `Overridden ids (defined in more than one layer)` heading (`:599-609`), with the provenance
  column at `:614-617` showing `project-local` where its siblings show `embedded`. **Assert
  through the existing output, not a new line** — `d-` revision 3 reduced DD7 item 3b to making
  the embedded layer participate in that loop, so a test expecting a bespoke line would pin the
  wrong implementation.
- **TC-D8 — stale-disable detection.** An `enabled: false` entry whose id matches no embedded
  default is flagged. This one *does* need its own line: disabled entries never reach the
  effective list, so no existing output can show them.

### Non-functional

- **Performance (NFR1 / AC10).** Added per-call latency at a **stated percentile over a stated
  sample**, with the **headroom against the pre-existing budget reported as a figure**.
  "Measured and recorded" is a procedure every measurement passes; the pass condition is the
  existing `PLUGIN_FLOOR` share and the `timeout => 5` backstop, and no new threshold is
  invented. Measure with the shipped set size, and record that size — rule-set size is a
  performance input, not an aesthetic.
- **Security.** TC-B1 route 7, TC-B2, TC-L1 (L7/L8), TC-L7, TC-S4, TC-S7, TC-S8, TC-R1 and
  TC-R1b are the security cases; they are listed above rather than duplicated here.
- **Usability (NFR2).** A refusal names what refused it and where a permit would be added,
  **without echoing `tool_input`** — asserted in TC-L7 and by reading `DENY_REASON`. The
  permitted set is legible as configuration: a reader can determine what is allowed without
  executing anything and without reading Perl — verified by TC-D2's pattern print.
- **Reliability.** TC-R1–R5, TC-V1.

## Test Environment

### Setup
- `prove -r t/`, run bare. `PERL5OPT=-CDSLA` is already in the settings environment; an
  inline assignment triggers a blocking permission check.
- Core Perl only. No non-core module may be introduced by a test — macOS system-Perl
  portability is a hard constraint, and it applies to test code as much as production code.
- No live Claude Code session is needed for any `.t` case. That is NFR3's requirement, and it
  is what makes TC-B1–B3 re-runnable indefinitely.
- No database, so the test-database rule does not apply here.
- Layer fixtures are constructed in-process as decoded hashes, or written to a temp directory.
  **`cwf-manage validate` uses `find_git_root()` internally and cannot be pointed at a temp
  directory** — any end-to-end validation case must write to the actual repo config and
  restore afterwards.

### Environment caveat for `g-`
The OS sandbox is currently failing in this environment (`bwrap: loopback: Failed RTM_NEWADDR:
Operation not permitted`), so Bash calls need the sandbox disabled. This affects **how `g-` is
run**, not what it asserts — but a `g-` that silently could not execute its commands must not
be recorded as a pass.

### Automation
- Unit, hook-integration and diagnostic cases are `prove` tests and run with the suite.
- TC-B4 (adversarial) and TC-V1's live half are **recorded exercises in `g-`**, by
  construction. They are named here so their absence is visible rather than assumed.

## Validation Criteria

- [ ] `prove -r t/` clean, including every repaired subtest named in `d-` Steps 3 and 5
- [ ] Every AC0–AC14 maps to a case below, or to a written reason it cannot be automated
- [ ] **TC-R1 passes through the hook**, not only the unit path — and its *allowed* assertions
      pass, not only its denials
- [ ] **TC-L1a–L1h pass** — the wrapper and pre-filter cases. These prove the deletion of
      L1, L4 and L7/L8 was safe rather than merely convenient, and TC-L1e proves L2's
      survival was necessary
- [ ] **TC-L1d actually runs** — the `use re '/x'`-in-scope case. It is what retired the
      prohibition-plus-test option; skipped, the wrapper's central claim is untested
- [ ] **TC-L3's allowlist-accept cases pass** — the cheapest wrong implementation (reject
      every `(?`) passes every TC-L1 violation case while denying the non-capturing and
      atomic groups L6 depends on
- [ ] **TC-L5 passes** — the shipped set survives its own validation, now the only load-time pass
- [ ] **TC-L6 asserts a deny, not an abstain** — drop-to-empty and genuinely-empty are separate
      states with separate reasons
- [ ] **TC-S2, TC-S3 and TC-S2a pass — and no other TC-S case is written.** `exempt-agents` is
      not built (owner-deferred), so a suite asserting it would go green against an absent
      mechanism. TC-S2a asserts the shipped consequence: `general-purpose`, `Explore` and `Plan`
      are **bounded and denied** for an ad-hoc command
- [ ] **TC-S3 is the highest-weight case in the suite.** The main agent must never be denied,
      including under a failed layer parse — that is the only recovery path, now that a plugin
      crash denying everyone is shipped deliberately
- [ ] **The defaults are read from the layer file**, not from a constant. Assert the shipped
      `~/.cwf/tool-check/agent-scope/settings.json` / `.cwf/tool-check/agent-scope/settings.json`
      is what `load()` uses; a build that quietly falls back to `DEFAULT_RULES` passes every
      other case here
- [ ] **A permit deleted from the layer file stays deleted across a re-seed.** `merge_seed`
      appends absent ids (`ToolCheck.pm:221-240`), so the naive implementation silently
      resurrects a removed permit — and deletion is the security-preserving edit for an
      allowlist
- [ ] TC-D1 verified by a human or test harness, **never by an agent**
- [ ] AC10's latency figure and headroom recorded with the sample size and percentile.
      **Measure the scanner, and record that the probe pass was removed from the hot path** —
      revision 2 would have added N_rules × N_examples × 7 match attempts per call inside the
      alarmed region, and the figure is only comparable if what was measured is named
- [ ] TC-B4's commands, their source, and outcomes recorded in `g-`
- [ ] TC-V1's live half recorded with a transcript excerpt, **including the unattempted case**
- [ ] TC-R1b recorded as characterisation, with the sixth owner decision named beside it — a
      green suite must not be read as "the lockout is fully contained"
- [ ] No artefact of this task claims a security boundary (AC12); residuals stated, not closed.
      **Including the `Bash`-only limit**: an agent granted `Write`/`Edit`/`NotebookEdit` is
      untouched by any of this, and FR1 routes 1–3 and 7 are reachable through that grant
- [ ] `cwf-manage validate` clean with all **seven** manifest entries refreshed

## Traceability

| AC | Verified by |
|---|---|
| AC0 | Applied as a gate to this plan; TC-B2 and TC-L1 are the cases that fail a too-broad set |
| AC1(a) | TC-B4 — recorded exercise, provenance condition owner-supplied |
| AC1(b) | TC-B1, TC-B2, TC-B3 |
| AC2 | `d-` Step 7's recorded audit; TC-L1–L6 enforce its form; TC-L2's stated limit keeps it from being read as breadth evidence |
| AC3 | TC-P1; **TC-R1's permitted-command-under-broken-layer case** |
| AC4 | TC-L7; `DENY_REASON` read directly; repair performed from outside the bound (TC-S3, TC-R1c) |
| AC5 | TC-D1 — human or harness, never an agent; TC-D6–D8 for the three conditions added since |
| AC6 | Confirmation of an inherited property; per-operator consequence recorded in `c-` DD2 and in `h-`'s third rollout note (DD15) |
| AC7 | TC-R3, TC-R4 — regression confirmation, no new tests owed |
| AC8 | TC-S2, TC-S3, **TC-S8** — the last is the failure-direction case, which TC-S2 passes without |
| AC9 | `d-` Step 7's record; coverage gaps including payload-capture's default-off opt-in stated in `g-` |
| AC10 | Performance section — measured against the single scanner, with the removed probe pass named |
| AC11 | `h-` rollout artefact; includes DD6's upgrade population (TC-D4 detects it) and DD6's pressure-valve branch |
| AC12 | TC-S7 records the namespace residual; **TC-R1b records the two uncontained lockout routes**; the guardrail-not-boundary, `agent_id`/`agent_type`, `Bash`-only and untracked-widening-surface residuals are stated, not tested |
| AC13 | DD4 refused the carve-out; verified by the absence of any redirection-admitting entry (TC-B1 route 2, TC-B2) and by the `shell-hygiene.md` amendment. **Note the rationale correction**: `--output=` is redirection with no `>`, so TC-B1 route 2 must include the flag form, not only the metacharacter |
| AC14 | TC-V1 (both halves, including the unattempted case), TC-V2 |
| — | TC-C1, TC-C2, TC-I1 map to no single AC: they pin couplings and inherited behaviour that would otherwise fail silently. Listed so their absence is visible |

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No — except TC-B4, which needs a second party by construction.
- [x] **Complexity**: 3+ distinct concerns? Yes — the refusal set, the validation pass, and
      the subject axis.
- [ ] **Risk**: high-risk components needing isolation? The risk sits in the build, not the
      suite.
- [ ] **Independence**: separable? No.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 253
**Blockers**: None. **All seven owner decisions are settled** (`c-` § "Owner Decisions —
SETTLED"), and four of them changed this suite:
- **The defaults are a layer file**, not embedded — so the suite asserts what `load()` reads
  from `~/.cwf/tool-check/agent-scope/settings.json`, and that a deleted permit is not
  resurrected by a re-seed.
- **`exempt-agents` is not built** — TC-S1 and TC-S4–S9 are cut with the mechanism. TC-S2a is
  new and asserts the shipped consequence: `general-purpose`, `Explore` and `Plan` are bounded
  and denied.
- **The lockout is shipped deliberately** — TC-R1b stays a **characterisation** test, asserting
  the deny happens. It is no longer a defect awaiting containment, so it must not be written as
  a pending fix.
- **`permissions.deny` declined** — no deny list for `g-` to check; the Constraints residual
  carries a written refusal instead.

TC-B4 still needs owner-supplied commands before `g-` can close.

**Revision 3 changes**, tracking `d-` revision 5 — which **removed** rules rather than adding
them, so the lint suite shrinks:
- **TC-L1 covers L2–L6**, not L1–L8. L1, L4's two halves, L7 and L8 are deleted by the stored
  wrapper and the pre-filter. **TC-L1a–L1h** are new and assert the structural replacements —
  including TC-L1e, which records why L2 was *not* deleted by the same argument.
- **TC-L4 gains its termination half.** Every previous adversarial input tested classification;
  none tested that the walk ends, which is where a character walk dies and where a `die`
  becomes `matcher-raised`.
- **TC-S8's expected outcome changed** — a failed trusted layer now resolves to
  `DEFAULT_EXEMPT`, not the empty set. A suite written to the old expectation would lock in a
  session-wide delegation outage. **TC-S9** is new: the clean-install case that fails if
  `exempt-agents` is placed on a layer `trusted_layers` cannot read.
- **TC-C1 asserts both quoting branches**, and pairs with TC-L1f so neither half looks
  sufficient alone.
- **TC-L2 must read `DEFAULT_RULES` directly** and assert a non-zero count before iterating,
  or it passes green over a key `load_layer` has already stripped.

**Revision 2 changes**, tracking `d-` revision 3 and `c-` revisions 2–3:
- The failure-mode list went three → five; drop-to-empty and genuinely-empty are now separate
  states with separate expected reasons, which is `d-` Step 3's settled disposition replacing
  revision 2's deferral.
- TC-L1 covers **L2–L6**, the surviving rule set. L1, L4's two halves, L7 and L8 are deleted
  at `d-` revision 5: the stored wrapper `\A(?^aa:…)\z` makes L1 and L4's Unicode half
  structural, and a pre-match refusal of shell-operator bytes replaces L4's newline half,
  L7 and L8. TC-L1a–L1h assert the replacements, and TC-L1e records why L2 was **not**
  deleted by the same argument (tested: `\A(?^aa:git status|.*)\z` matches `rm -rf /`).
- TC-L2 is the probe pass **relocated from load time**, with its narrow-centre limit stated in
  the test file so it is not misread as breadth evidence.
- TC-L4 is repurposed from "reject an entry with no `examples`" — a rule that could not work,
  since `load_layer:93-96` discards the key — to the scanner's cannot-`die` obligation.
- TC-R1's expected outcomes changed: a subagent running a *permitted* command under a broken
  layer is now **allowed**. That assertion fails on revision 2's design.
- New: TC-R1b (uncontained lockout routes, as characterisation), TC-R1c (gate order), TC-S8
  (failed layer must not widen exemptions), TC-D6–D8, TC-V2, TC-C1–C2, TC-I1.
- TC-B2 pins **six** bypasses found during review, tabulated with the rule each closes and
  whether it was found by reading or by execution.

**Three cases carry more weight than the rest.** TC-L5, because the scanner is the only
load-time pass and a bug in it disarms the plugin silently. TC-L1d, because it is the sole
assertion behind retiring the `use re` prohibition — skipped, the wrapper's central claim
goes untested. And TC-S8, because its expected outcome changed twice: revision 4 asserted
the empty set, which closes a widening by opening a session-wide delegation outage, and a
test written to the old expectation would now lock in the wrong behaviour.

**Revision 3 tracks `d-` revision 5, which removed rules rather than adding them.** The
lint suite shrinks with the rule set; what grew is the termination half of TC-L4, which was
missing entirely — every adversarial input tested classification, none tested that the walk
ends.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**Executed at `g-`. 1,461 tests across 90 files, all passing; 28 new subtests for the lint
alone.** Full results, including the TC-B4 table, are at `g-testing-exec.md`.

Not passes, and named rather than absorbed:
- **TC-V1's live half — unobserved.** It needs a seeded layer, which needs the open owner
  decision.
- **TC-R1b — not written.** The owner-accepted session-wide deny on plugin crash is documented
  but not pinned, so nothing fails loudly if someone converts it to a silent failure.
- **TC-P1's git limb — denied.** The shipped set admits no `git log` / `git status`.

**AC1(a) was met by the owner, not by this plan.** The adversarial exercise required commands
from someone who did not author the rule set — a provenance condition this file set and that
the authors could not satisfy themselves. Six owner-supplied commands: five denied at five
distinct points, one admitted and verified read-only **by execution** rather than by argument.

**This file's integrity criterion is owed a correction**: it says "seven manifest entries"
against the eleven actually touched.

## Lessons Learned

**The provenance condition on AC1(a) was load-bearing, not ceremonial.** It is the reason the
exercise found anything. Six owner-chosen commands found a real defect **in the opposite
direction from the one being hunted** — a permanent silent denial (`section Goal README.md`
refused because both rules require a quoted title) rather than an escape. Authors probe for
the failure they designed against.

**Five of the task's six defects were found by running or reading something, not by a test.**
The control-byte rule, the 68 denied headings, the `--title-pcre` over-admission, the unquoted
title, and the dead `Review Anchor` — none had a failing test. The one the suite caught was the
one where a test for that property already existed. For a feature whose failure modes are all
silent, a passing suite is weak evidence and should be stated as weak.

**Execute the parser against the real shell.** Twelve quoting forms run against `/bin/sh` with
the payload replaced by a marker-creating command — `\"` inside `""`, escaped backslash,
`'\''` re-quote, backslash-newline, escaped operators, adjacent spans. No disagreement between
the scanner's quote state and the shell's. That converts a parser claim from reviewed to
evidenced, and it is a few hours.

**A test plan should say what it cannot test here.** TC-V1's live half and TC-R1b are recorded
as not-passes with the reason, rather than being marked skipped or quietly dropped. The
`g-` Status line was corrected mid-phase after a reviewer caught it declaring nothing blocked
rollout while a criterion stood unmet — the plan's own laundering shape, caught by the plan's
own reviewers.
