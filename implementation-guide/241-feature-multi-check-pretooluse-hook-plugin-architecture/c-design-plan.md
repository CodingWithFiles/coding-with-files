# Multi-check PreToolUse hook plugin architecture - Design
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.1

## Goal
Define the architecture by which one PreToolUse hook composes several independent plugins
whose match and failure dispositions differ.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

---

## Key Decisions

### DD1 — The unit is a **plugin**, and its dispositions are constants in code

- **Decision**: a plugin is a Perl package under `CWF::ToolCheck::Plugin::*` exposing a
  fixed interface. Its **match disposition**, **failure disposition**, repeat-bypass
  eligibility and tool **scope** are `use constant` values in that package. None is
  readable from any configuration file. Configuration supplies only a plugin's *rules*.
- **Rationale**: this closes FR10's disposition threat outright rather than bounding it.
  If no layer can express a disposition, a hostile checked-in layer cannot configure
  allow-on-match + fail-closed. It also deletes a validation surface: unknown disposition
  values, per-layer disposition precedence, and disposition override semantics all cease
  to exist as inputs, which is why FR3's "unrecognised disposition value" case has no
  design here.
- **Trade-offs**: adding a plugin needs a code change and a hash re-record, not a config
  edit; a downstream user cannot add one without forking. Accepted — plugins are security
  machinery, and their extension point is rules within a shipped plugin. `.cwf/lib/CWF/*.pm`
  is hash-tracked, so a dropped-in plugin package is not silently activatable.
- **Naming (FR13)**: review corrected an earlier draft that claimed "policy" was unbound.
  It is bound, in this very subsystem — `CWF::ToolCheck` and `CWF::PlanningGuard` both use
  "policy" for *the I/O-free judgement module*, one per hook, so `Policy::*` would read as
  "the policy of the policy". "Check" is bound to the framework (`CWF::ToolCheck`,
  `tool-check-rules.md`, `tool-check-seed`, `t/tool-check.t`) and "guard" to the
  write-guard. The noun that is genuinely unbound is the requester's own: **plugin**.
  `glossary.md` gains entries for `plugin` and for `tool-check`, the latter explicitly
  disambiguating the framework sense from the existing "pure policy" comment usage.

### DD2 — One output algebra for both dispositions, making the fold a monoid

- **Decision**: a plugin never emits "allow". It emits exactly one of `abstain`,
  `deny(reason)`, or `incomplete(kind)`. The two match dispositions are the two ways of
  producing those:

  | Match disposition | matched | not matched |
  |---|---|---|
  | deny-on-match (today's Bash rules) | `deny(guidance)` | `abstain` |
  | allow-on-match (the write-guard shape) | `abstain` | `deny(token)` |

  Composition is a fold with `abstain` as identity and `deny` as absorbing.
  **`incomplete` never reaches the fold** — it is resolved during per-plugin normalisation
  (DD2a), so `fold_verdicts` is strictly two-valued.
- **Rationale**: because the operation is a commutative, associative monoid, FR4's
  order-independence is **structural rather than tested-for**. "Deny wins, allow never
  short-circuits" is not a bolted-on rule; it is the absorbing element.
- **Trade-offs**: a plugin cannot express "allow, and stop others denying". Deliberate — an
  override is exactly what would make composition order-dependent and let one plugin disarm
  another.

#### DD2a — Per-plugin normalisation, and where the repeat-bypass sits

Review caught a real defect in an earlier draft, which placed the repeat-bypass *after* the
fold. Since `deny` is absorbing, the fold would have produced `deny` before any bypass ran —
silently breaking the FR6 escape hatch the design claims to preserve. The bypass is a
per-plugin verdict transformation, not a post-fold step. Each plugin's raw verdict passes
through this pipeline **before** the fold sees it:

1. `incomplete(kind)` → `deny` or `abstain` per that plugin's failure disposition.
2. Repeat-bypass: if the plugin declares `ALLOWS_REPEAT_BYPASS` and its stored hash equals
   this command's hash, `deny` → `abstain`.
3. Activation `observe` → any `deny` downgraded to `abstain`, with the would-be decision
   recorded (DD11).

Only then does `fold_verdicts` run over `abstain`/`deny`.

#### DD2b — Deny reasons: labelled, ordered, bounded

When several plugins deny, reasons are concatenated in ascending plugin-id order, one per
line, each prefixed with **plugin id and layer provenance**. Deterministic,
order-independent, and no protection's explanation is discarded.

Provenance in the prefix is a security requirement, not decoration: a checked-in layer's
non-`perl` rules are *not* dropped, so a cloned repo already controls `guidance` text that
flows verbatim into agent context. What is new here is that hostile checked-in guidance can
appear *alongside* a legitimate protection's reason, where unlabelled it could read as
commentary on it. Labelling cannot be retrofitted once the format is depended on.

Each reason is capped at a stated byte length and the concatenation at a stated total, with
truncation marked — otherwise a rule set with long guidance becomes a per-deny context-burn
vector.

### DD3 — The budget is partitioned across *applicable* plugins, with a floor

- **Decision**: the existing whole-hook `ALARM_SECS => 2` is the target total. `N` is the
  count of plugins that are both active **and** whose `SCOPE` covers this call's
  `tool_name` — not all active plugins, so an `Edit`-scoped plugin never consumes budget on
  a Bash call. Each gets `max(2/N, FLOOR)` under its own alarm, with `FLOOR` set so the
  realistic total stays well inside the harness `timeout => 5` SIGKILL.
- **Rationale**: an equal share makes each plugin's opportunity to run **independent of its
  position**, which is what lets order-independence survive exhaustion — the resolution of
  `b-` open question 1, taking the side that preserves FR4.
- **Why the floor** (review finding): a pure `2/N` couples plugins. Enabling an unrelated
  plugin shrinks every other plugin's share, and for a fail-closed plugin
  `incomplete(budget-exhausted)` → `deny`, so *turning on plugin B could make plugin A deny
  every call*. That relocates the denial-of-service this decision exists to prevent rather
  than removing it. The floor decouples them: a plugin's share never falls below a value at
  which real matching (microseconds) completes comfortably.
- **On denying for `budget-exhausted` at all**: the argument is weaker here than for
  `config-unparseable`, because exhaustion is not selectable through the plugin's own
  configuration. It is kept conservative (deny) because a fail-closed plugin that abstains
  under load is a protection that disappears exactly when the machine is busy — but the
  floor is what makes this reachable only under genuine pathology.
- **Alarm teardown**: each per-plugin guarded region does `local $SIG{ALRM}` and calls
  `Time::HiRes::alarm(0)` on **both** the success and the recovery path. Today's single
  `alarm(0)` is skipped when the handler dies, which is harmless only because the process
  then exits; in a loop it would leave an armed alarm to fire inside the next plugin, inside
  the state writes, or inside `emit_deny`.
- **Testability**: the share calculation is a pure function exported alongside the fold, not
  arithmetic buried in the hook — the hook is the one component with no unit-test path.

### DD4 — Activation: no new mechanism for the existing plugin, untrusted-layer-proof for new ones

An earlier draft sited activation in `cwf-project.json` and justified it as hash-tracked.
Review falsified both halves, and direct verification confirms it: `cwf-project.json` is
**git-tracked** (so it travels via `git clone`) and appears **zero times** in
`.cwf/security/script-hashes.json` (so `cwf-manage validate` never checks it). Siting
activation there would have relocated FR10's attack rather than closing it — a hostile repo
could ship `"<some-allow-on-match-plugin>": "enforce"` with a narrow checked-in allowlist and
brick the user's Bash tool without ever naming a disposition.

- **Decision, part 1 — `bash-rules` gets no new activation mechanism at all.** It keeps
  today's exact behaviour: the hook stays **unconditionally registered**, inert when no rules
  are present (`return unless @$merged`), and governed by the existing `active` kill-switch
  resolved over trusted layers by `resolve_active`/`trusted_layers`.
- **Rationale**: review established that `pretooluse-bash-tool-check` is registered
  unconditionally today — only the sandbox-logging and write-guard hooks are gated. Making it
  conditional would have silently disarmed every existing install whose rules live in
  `.cwf/tool-check/bash/settings.json` with no new config key. Keeping registration
  unconditional removes that upgrade hazard entirely, and removes the parallel-mechanism
  problem: `active` is documented as a **kill-switch, not an enable gate**, defaulting true so
  a pre-existing settings file keeps working. An `off`-defaulting enum would have inverted
  that stated position.
- **Decision, part 2 — a new plugin's activation resolves only from untrusted-proof layers.**
  A plugin whose failure disposition is `closed` **or** whose match disposition is
  `allow-on-match` may only be raised to `enforce` from a layer that does not travel via
  `git clone` — the same trusted set the kill-switch already uses (project-local,
  user-global). A checked-in layer may raise such a plugin at most to `observe`.
  Symmetrically, a checked-in layer's attempt to set such a plugin to `off` is ignored:
  otherwise a hostile repo silently disarms a protection the user enabled.
- **States** reuse the write-guard's existing `off | observe | enforce` enum (FR9), so no new
  vocabulary is minted. `observe` means evaluate, record the would-be decision (DD11), emit no
  deny — the dry-run path the write-guard established, and the answer to FR9's
  disposition-awareness: for an allow-on-match plugin `observe` is how you discover what it
  would block before it blocks it, and `off` is visibly the state that removes a protection.
- **Honest residual**: activation state is not integrity-checked, so a silent downgrade of a
  trusted-layer activation leaves no `validate` signal. `--check` therefore reports each
  plugin's activation **with its resolving layer**, and this residual is documented alongside
  FR12's rather than claimed absent.

### DD5 — Verdicts are structured, failures are typed, completion is explicit

- **Verdict**: `{ plugin, outcome, kind, layer, reason }` where `outcome` ∈
  `abstain | deny | incomplete` and `kind` ∈ `config-unreadable | config-unparseable |
  matcher-raised | budget-exhausted`.
- **The kinds are `use constant` values in one module**, referenced by every plugin,
  the composition and `--check`. Bare shared strings would make a typo a verdict that
  silently matches nothing rather than a compile-time failure.
- **`load` does not signal failure by returning `undef`.** It `croak`s a structured error
  carrying `kind` and `layer`, caught by the guarded region. A bare `undef` cannot
  distinguish `config-unreadable` from `config-unparseable`, forcing the caller to re-derive
  a kind the callee already knew; and under a fail-closed plugin a missed `undef` check is an
  allow. Library code uses `Carp::croak`, not `die`, so the report points at the composition
  site rather than the plugin file.
- **Completion detection** — every guarded region uses an explicit flag *and* an immediate
  lexical capture of the error:
  ```
  my ($done, $err) = (0, undef);
  eval { ...; $verdict = ...; $done = 1; 1 } or $err = $@;
  Time::HiRes::alarm(0);
  return incomplete($err) unless $done;
  ```
  Three constraints on this idiom, each from a real failure mode:
  - Control flow never tests `$@` for truthiness. A clobbered or falsy `$@` reads as
    "completed, found nothing", which under fail-closed silently converts a deny into an
    allow — the precise conflation FR3 exists to prevent.
  - `$@` is copied into a lexical immediately, before any further call can clobber it.
    Without this, `kind => 'matcher-raised'` can carry no cause and `--check` has nothing to
    report.
  - **The guarded block must not `return`.** A `return` inside `eval BLOCK` returns from the
    eval, not the enclosing sub, leaving `$done == 0` — a spurious `incomplete`, which under
    fail-closed is a spurious deny on a plugin that actually completed. The block assigns to
    an outer lexical; `$done = 1` is its last statement.
  - Both idioms the Perl sources prefer (`Try::Tiny`, feature-gated `try`/`catch`) are
    excluded by the core-only, system-perl constraint, so this is the available correct
    construction rather than a stylistic preference.

### DD6 — The repeat-bypass becomes per-plugin, opt-in, and keeps its existing filename

- **Decision**: `decide_repeat` moves from the whole-hook verdict to the per-plugin verdict
  (DD2a step 2). A plugin declares `ALLOWS_REPEAT_BYPASS` in code. `bash-rules` declares it
  true; an allow-on-match plugin declares it false.
- **State file naming** — review caught that an earlier draft's rename to
  `<sid>.<plugin-id>.last` breaks `t/pretooluse-bash-tool-check.t:195`, which plants a
  symlink at the literal `<sid>.last` and asserts it is replaced. FR6 names that test
  unmodifiable, so this is a stop-and-reassess, not a test fix. **`bash-rules` keeps
  `<sid>.last` verbatim**; only later plugins take a suffix. Zero new naming machinery, zero
  test churn.
- **Which plugins get state written**: only those that themselves produced the
  post-normalisation `deny` *and* allow the bypass. State is cleared for every other active
  plugin. Writing state for every bypass-allowing plugin on any deny would prime a plugin
  that merely abstained, so its *next* deny would be bypassed without the user ever seeing a
  first deny.
- **Namespace**: plugin ids match `[a-z][a-z0-9-]*` (no dots). `session_state_file`'s
  existing sid validation permits dots, so without this constraint sid `a.b` + plugin `c`
  and sid `a` + plugin `b.c` would name the same file. The sanitisation applies to the
  composed name, not only the sid.
- **Trade-offs**: the "we're not always right" escape hatch stops being universal. That is
  the point — it exists because a *guidance* rule may be wrong, not because a *protection*
  should be defeasible. Recoverability for protections is DD7 instead.

### DD7 — A fail-closed plugin earns safety from narrow scope, not leniency

- **Decision**: any fail-closed plugin must be scoped so the means of repairing its
  configuration lies outside what it can deny. Its deny reason names the repair path.
- **Rationale**: this generalises the write-guard's existing guarantee — it denies only
  crown-jewel `.cwf/`/`.claude/` writes, so editing anything else, including the config,
  always remains possible. It satisfies FR11 without adding a bypass, and it is what makes
  DD6's removal of the universal escape hatch safe.
- **Constraint on the follow-up task**: an agent-scoped allowlist restricted to *subagent*
  calls satisfies this automatically — the main agent's Bash is never denied, so the repair
  path is always open.

### DD8 — Layer paths generalise on the component the original design left open

- **Decision**: layers become `…/.cwf/tool-check/<plugin-id>/settings.json` (+
  `settings.local.json` project-local). `bash-rules` keeps `bash/` verbatim, so every
  existing configuration file works unedited.
- **Rationale**: `layer_paths` already emits a `bash/` component; the per-plugin split was
  anticipated and needs no new scheme. Precedence, override/disable semantics, the
  provenance-keyed checked-in `perl` drop and the kill-switch trust boundary are unchanged
  and now apply per plugin.
- **The local layer's power inverts for an allow-on-match plugin** (review finding). The
  inherited semantics were designed for deny-on-match, where the team file sets guardrails
  and the local file relaxes them. For an allow-on-match plugin the rule set *is* the
  protection boundary, so relaxing widens it. Rule: for an allow-on-match plugin, only the
  trusted untracked layers may **widen** the allowlist; the checked-in layer may only
  **narrow** it. This mirrors DD4's activation asymmetry and the existing `perl` drop.

### DD9 — The payload capture clones the hook that already does this

- **Decision**: a new `pretooluse-payload-capture` structured as `pretooluse-sandbox-logging`
  is — whole body in `eval`, no decision, always `exit 0` — reusing
  `CWF::Common::append_diagnostic`. Registration directive **`# cwf-hook-matcher: Bash`**,
  stated explicitly: a matcher-less registration would be FR7's prohibited all-tools case and
  would dump `Read`/`Write`/`WebFetch` payloads (file contents, URLs, patch bodies) into a
  plaintext sink. Widening it is a separate decision requiring its own analysis.
- **Location**: the `$TMPDIR` tool-check state dir — outside the repo tree, already 0700, and
  not on any agent's search path. Both alternatives are rejected for stated reasons: a
  repo-tree file (sandbox-logging's own `.cwf/sandbox-violations.log`) is reachable by any
  agent with Grep, and the per-task scratch dir is worse still, being exactly where reviewer
  agents are pointed.
- **The inversion that drives the constraints below**: sandbox-logging deliberately records a
  presence flag and **never** the raw command. This records the complete payload. The reuse
  is of *structure*, not of *risk profile*, and the state dir's guarantees were designed for
  opaque 64-hex hashes.
- **Record encoding**: one JSON-encoded line per record. `append_diagnostic` is a one-line
  appender whose atomicity rests on "one print ⇒ one write, for a line this short". Bash
  commands routinely contain embedded newlines, so an unencoded payload would let
  attacker-influenceable text inject additional apparent records and would make the cap
  uncountable. Each record is truncated to a stated byte length, with truncation marked, so
  the single-`write()` premise still holds.
- **Ownership check**: `stat` the state dir and require `st_uid == $>` before any capture
  write, failing silent. `ensure_state_dir` best-effort `chmod`s and does not verify
  ownership — harmless for a hash, not harmless for every command the user runs.
- **`$TMPDIR` validation**: require absolute and a real directory before capture. Existing
  exposure, but the value of the contents has changed, so it becomes a deliberate decision
  rather than an inherited one.
- **Bound and retention**: size-based via a single `-s` stat against a byte ceiling — counting
  records would mean reading the file on every call, a hot-path cost NFR1 exists to prevent.
  On reaching the ceiling the capture writes one final record saying so, then stops; silent
  truncation would leave an evidence set that looks complete. A stated lifetime and removal
  path accompany it, together with the operator-facing warning that **captured payloads
  routinely contain credentials** (`export TOKEN=…`, `curl -H "Authorization: …"`) — which is
  what justifies the knob defaulting off.
- **Silence**: nothing on stdout or stderr on any path. A per-call confirmation line would be
  re-sent on every subsequent turn for the rest of the session.
- **Knob siting**: `payload-capture` does **not** go in the `sandbox` block. Every existing
  `sandbox` gate is `$sandbox_on && <knob>`, and tool-check works today with the sandbox
  feature off; inheriting that coupling would be a regression, and adding a `sandbox`-block
  knob that ignores `sandbox.enabled` would be a silent inconsistency. A top-level
  `tool-check` block holds it.

### DD10 — What the diagnostic gains, and what it must never gain

- **Decision**: `--check` reports per plugin: id, both dispositions, activation state **with
  its resolving layer**, layer parse status, and effective rules. It exits non-zero if any
  active plugin is misconfigured. It additionally reports **registered-vs-configured
  divergence** (DD12).
- **One error shape, not two**: `--check` never evaluates a payload, so its inputs are `load`
  results, not verdicts. The structured error `{ plugin, kind, layer }` that `load` croaks
  (DD5) is the *same* record embedded in an `incomplete` verdict, so both paths read one
  shape rather than inventing a second.
- **Prohibitions**: it emits no `tool_input` and no captured payload content, ever — for an
  allow-on-match plugin the rule set is the protection boundary, and the diagnostic is the
  obvious place a later change would add "and the last captured payload". The existing
  "NEVER pipe this output back into agent context" prohibition is carried forward and
  strengthened, since DD10 *widens* the output to include checked-in-layer rule text.
- Every failure message it can emit is documented, since NFR2 makes it the sole diagnosis
  route.

### DD11 — `observe` has a stated sink and a bounded record

- **Decision**: observe records go to the `$TMPDIR` state dir, consistent with DD9 and for the
  same reason. Each record carries **plugin id, outcome, kind and layer only** — never
  `tool_input`, never the deny reason's rule text.
- **Rationale**: the obvious precedent is the write-guard's `.cwf/sandbox-violations.log`,
  which is inside the repo tree and so reachable by any agent with Grep — the exact hazard
  DD9 rejects. For an allow-on-match plugin, `observe` fires on every *non-matching* call, so
  a repo-tree sink would accumulate a record per tool call.

### DD12 — Activation is not live, and the user is told

- **Decision**: registration changes require a fresh session (registrations are
  session-cached). `--check` reports configured-vs-registered divergence, and the toggling
  surface states "requires a new session to take effect".
- **Rationale**: without this, a user who raises a fail-closed plugin from `off` to `enforce`
  mid-session is unprotected with no signal — a protection believed active but absent, which
  is worse than one known to be off.

---

## System Design

### Component Overview
- **`CWF::ToolCheck::Plugin::<Name>`** (new, one per plugin) — pure: disposition constants,
  rule normalisation, matching, verdict construction. No I/O, no git.
- **`CWF::ToolCheck`** (existing, extended) — retains every current export with unchanged
  signatures so `t/tool-check.t` is unaffected; gains `fold_verdicts` (DD2) and the budget
  share function (DD3). Review advised against a separate `Compose` module: the fold is a
  ~15-line monoid over two values, and a new module costs a file, a hash record, a
  permissions entry and a `use` line for nothing. Split it out if a second consumer appears.
- **`CWF::Common`** (existing, extended) — receives `state_dir` and `ensure_state_dir`, today
  private subs inside the hook. Both the tool-check hook and the capture hook need them, and
  duplicating the dashify-and-mkdir logic would let the two drift into different directories.
- **`pretooluse-bash-tool-check`** (existing, generalised) — enumerates active plugins,
  partitions the budget, normalises verdicts (DD2a), folds, emits. Registration stays
  unconditional (DD4).
- **`pretooluse-payload-capture`** (new) — DD9. Separate, observe-only, outside the
  composition.
- **`tool-check-seed`** (existing, generalised) — hardcodes `.cwf/tool-check/bash/` in ~six
  places and is the documented single DRY writer for the opt-in surface. DD8 makes it
  plugin-aware; leaving it bash-only would split the source of truth.
- **`/cwf-config tool-check`** (existing surface) — grows a plugin argument alongside
  `tool-check-seed`.
- **`cwf-claude-settings-merge`** (existing) — registers the capture hook when its knob is on;
  derives the tool-check hook's matcher from the union of plugin `SCOPE` values (DD13);
  validates the new knob. Its per-hook boolean gates become a `{ path => bool }` gate map
  rather than a signature that grows one positional boolean per hook.
- **Documentation** — `.cwf/docs/tool-check-rules.md` (layer-path table and Enabling section),
  `.cwf/docs/sandboxing.md` (FR12 residual + DD4's activation residual), `.cwf/docs/glossary.md`
  (DD1 naming).

### DD13 — Scope is declared once

`SCOPE` in the plugin and `# cwf-hook-matcher:` in the hook are two statements of one fact,
which FR7 forbids. **The merge helper derives the matcher from the union of active plugins'
`SCOPE`**, emitting an explicit tool-list matcher and never the empty (all-tools) matcher;
`CWF::Validate::Hooks` fails if a directive and the derived set disagree. The separate
`applies` sub is dropped from the plugin contract — the hook applies the `SCOPE` gate
generically, and any remaining payload-shape test is expressed by `verdict` returning
`abstain`. Contract goes from eight members to seven, and scope has one home.

### Data Flow
1. Harness invokes the hook with the PreToolUse payload on stdin.
2. Decode; malformed input → return silently (allow). Unchanged.
3. Resolve active plugins and their activation states (DD4). None active → strict no-op: no
   reads, no compile, no state I/O.
4. Select plugins whose `SCOPE` covers `tool_name`; compute the per-plugin share over *that*
   count (DD3).
5. For each: read its layers once, resolve the kill-switch over trusted layers, evaluate
   under its own alarm with DD5's flag-and-capture idiom → raw verdict.
6. Normalise each verdict (DD2a): `incomplete` → disposition; repeat-bypass; `observe`
   downgrade with a DD11 record.
7. `fold_verdicts` over the two-valued list.
8. `deny` → write repeat state for the plugins that produced the deny and allow the bypass,
   clear it for all others, emit the labelled concatenated reason (DD2b), exit 0.
   Otherwise → clear state, empty stdout, exit 0.
9. Any uncaught exception → outer eval → empty stdout, exit 0. Fail-open at the *hook*
   boundary is retained; a fail-closed plugin governs only its own failure, which is the
   residual FR12 requires be documented.

### Interface Design

**Plugin contract** — constants plus two subs; no inheritance, no registry object:
```
use constant PLUGIN_ID            => 'bash-rules';       # [a-z][a-z0-9-]*
use constant MATCH_DISPOSITION    => 'deny-on-match';    # | 'allow-on-match'
use constant FAILURE_DISPOSITION  => 'open';             # | 'closed'
use constant ALLOWS_REPEAT_BYPASS => 1;
use constant SCOPE                => ['Bash'];

sub load    { my ($layers) = @_;  ... }   # -> state; croaks { kind, layer } on failure
sub verdict { my ($state, $payload, $ctx) = @_; ... }   # -> verdict hash (DD5)
```

**Verdict / structured error** (one shape, DD5 + DD10):
```
{ plugin => 'bash-rules', outcome => 'deny', kind => undef,
  layer => 'project-local', reason => '<guidance verbatim>' }
```

**Composition and budget**, both pure and exported from `CWF::ToolCheck`:
```
fold_verdicts(\@normalised)   -> { decision => 'allow'|'deny', reason => <string|undef> }
plugin_share($total, $n)      -> seconds
```

**Configuration** — a new top-level `tool-check` block (not `sandbox`, DD9):
```
"tool-check": { "payload-capture": false }
```
New-plugin activation lives in the trusted, untracked layers only (DD4); `bash-rules` needs
no key at all.

---

## Constraints
- Perl, core modules only; `use utf8;`; POSIX-only. Excludes `Try::Tiny` and the
  feature-gated `try`/`catch` — hence DD5's idiom.
- Total in-process budget stays at 2s target; harness `timeout` stays 5.
- Hook registrations are session-cached (DD12). Hook scripts are re-read per invocation.
- Recorded permissions are an upper bound; new scripts chmod'd to the recorded value, hashes
  re-recorded through the sanctioned path in this task.
- **FR12 residual, to be documented**: a fail-closed plugin does not deny when the hook is
  killed for running long, is not registered, or the harness declines to run it. Additionally
  (DD4), activation state is not integrity-checked, so a silent downgrade leaves no `validate`
  signal. Both go in `.cwf/docs/sandboxing.md` beside the existing advises-not-enforces
  position, referenced from `.cwf/docs/tool-check-rules.md`.

## Requirements Coverage
| Req | Satisfied by |
|---|---|
| FR1, FR4 | DD2 monoid, DD2a normalisation, `fold_verdicts` |
| FR2 | DD1 constants, DD2 disposition table |
| FR3 | DD1 (no unknown values possible), DD4 (active vs inactive), DD5 (typed + flag) |
| FR5 | DD3 (applicable-count partition + floor) |
| FR6 | DD4 (registration unchanged), DD6 (filename and bypass preserved), DD8 (paths) |
| FR7 | DD13 (single scope declaration, explicit tool list) |
| FR8 | DD9 |
| FR9 | DD4 (`off\|observe\|enforce` reused), DD11 |
| FR10 | DD1 (dispositions) **and** DD4 (activation) — both vectors, not just the first |
| FR11 | DD7 |
| FR12 | Constraints |
| FR13 | DD1 naming |
| FR14 | DD10 |

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk components needing isolation? Yes — the live hook.
- [ ] **Independence**: separable? Sequential.

**Verdict**: unchanged — one task.

## Validation
- [ ] `t/pretooluse-bash-tool-check.t:195` confirmed unaffected by DD6's filename decision
- [ ] `CWF::ToolCheck` export signatures confirmed unchanged (`t/tool-check.t`)
- [ ] `tool-check-seed`'s six hardcoded `bash/` sites enumerated before generalising
- [ ] Merge-helper matcher derivation verified against `CWF::Validate::Hooks`

## Open Points Carried to `d-`
1. **The second plugin is the real agent-scoped allowlist, shipped inert** (rules empty,
   activation `off`), not a test fixture. Two reviewers converged on this: a fixture leaves
   the contract validated only by code written to fit it, and an extension point with no
   in-tree consumer is the dead-code-audit anti-pattern. Shipping the real mechanism with an
   empty rule set gives a genuine consumer without pre-empting the follow-up task, which
   fills in the reviewer rules. Confirm in `d-`.
2. Exact values: budget `FLOOR`, per-reason and total reason caps (DD2b), capture byte
   ceiling and lifetime (DD9).
3. Whether `CWF::ToolCheck` is renamed to `CWF::ToolCheck::Plugin::BashRules` or retained with
   a thin plugin wrapper. Retention protects FR6's frozen tests. Leaning retention.

## Review Note
Five columns reviewed this design and found two defects that changed it rather than polished
it: the repeat-bypass was placed after the fold (DD2a), which would have silently broken the
FR6 escape hatch, and activation was sited in a file that is both clone-travelling and *not*
integrity-checked (DD4), which relocated FR10's attack instead of closing it. Both draft
rationales were verified false against the source before being replaced. Two further findings
were caught by line number: `t/pretooluse-bash-tool-check.t:195` pins the repeat-state
filename, and `pretooluse-bash-tool-check` is registered unconditionally today, so the draft's
gated registration would have disarmed existing installs on upgrade.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every decision DD1–DD13 was implemented as designed, and the composition monoid held in
practice: `abstain` is identity, `deny` is absorbing, so order-independence is structural
rather than tested-for. DD7 was strengthened during `f` once the M-2 evidence arrived —
`AgentScope` abstains unless the payload carries a well-formed `agent_type` — and DD13's
derived matcher became a `cwf-manage validate` check.

**Two defects in this document survived its own five-reviewer review and are recorded
here rather than quietly corrected.**

**DD1 records no alternative.** "The unit is a **plugin**" is asserted; its Trade-offs
concern *how* to build plugins, not *whether* to have them. The available alternative —
register a second PreToolUse hook script and let the harness compose — is the house
pattern (`Stop` carries two scripts, `UserPromptSubmit` two commands) and is nowhere on
the page.

**DD9 contradicts DD1, nine decisions later, in this same file.** For the payload capture
it reaches for exactly that alternative: a separate hook script that "clones the hook that
already does this". Same task, same event type, opposite answers. DD9 is proof the
alternative was both available and obvious at the time DD1 was written.

## Lessons Learned
- **A design document is an advocacy document, and it anchors its own reviewers.** Five
  reviewers audited thirteen argued decisions and none asked whether the first one was
  necessary. Measured afterwards across 240 tasks: the simplicity reviewer reliably
  answers the *reuse* half of its mandate and effectively never the *premise* half. Filed
  Very High.
- **An internal contradiction is the cheapest available premise check.** Nothing outside
  this file was needed to notice DD1 and DD9 disagree — only reading it as a whole rather
  than decision by decision. Worth adding to the design-review procedure, because it costs
  one pass and needs no baseline to compare against.
- The load-bearing design property turned out to be the one with the least text: making
  `abstain` the identity element means plugin order can never be a source of bugs, which
  removed a whole class of test.
