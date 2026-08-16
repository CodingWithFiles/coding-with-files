# Multi-check PreToolUse hook plugin architecture - Implementation Plan
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.1

## Goal
Implement the plugin composition described in `c-design-plan.md`, preserving the existing
Bash tool-check's observable behaviour exactly.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Sequencing Principle
The riskiest thing here is regressing a live hook on every Bash call. Order: **pure library
code with tests → the plugin contract → the hook → the second plugin → the shipped capture
and supporting surfaces → documentation.** Everything before the hook rewrite is additive and
independently revertible.

The evidence probe that an earlier draft placed first now runs **after Step 7, behind a
mid-phase restart** — see Step 1 and "Restart Checkpoint" below.

## Restart Checkpoint — mid-`f-`, owner-performed
Hook *registrations* are session-cached; hook *scripts* are re-read per invocation. So both
things this task registers — the capture hook (Step 6) and the DD13-derived matcher (Step 7) —
are inert in the session that writes them.

Rather than split the phase at `f-`/`g-`, execution stops after Step 7 and asks the owner to
restart Claude, then resumes with Step 1's probe and Step 9's post-restart half **in the same
phase**. One restart serves both registration-dependent checks.

The rule this protects: a registration-dependent check run in the session that created the
registration reports green without having exercised anything. That is a false green, and a
false green on a security gate is worse than a missing one.

## Decisions Settled Here (carried from `c-` open points)

- **Open point 1** — the second plugin is `AgentScope`, the real agent-scoped allowlist
  shipped inert, not a fixture. Its consumer is the recorded follow-up backlog item
  *"Reviewer writes its own report — review-report-write helper and two-line return
  contract"*, named here so an empty-rule-set plugin does not read as dead code in a later
  sweep.
- **Open point 3** — **decided, not leaning**: `CWF::ToolCheck` is retained with every export
  signature unchanged; `BashRules` is a thin wrapper over it.
- **Open point 2 — the constants**, which were unwritable as tests until fixed:

  | Constant | Value | Rationale |
  |---|---|---|
  | `BUDGET_TOTAL` | 2s | unchanged from today's `ALARM_SECS` |
  | `PLUGIN_FLOOR` | 0.5s | real matching takes microseconds; decouples plugins (DD3) |
  | `PLUGIN_MAX` | 8 | invariant `PLUGIN_MAX × PLUGIN_FLOOR ≤ 4s` keeps the worst case inside the harness `timeout => 5`; asserted in the compose test |
  | `REASON_MAX_CHARS` | 2048 | per plugin reason, truncated on a character boundary |
  | `REASONS_MAX_CHARS` | 8192 | total concatenation |
  | `CAPTURE_RECORD_MAX_CHARS` | 8192 | per capture record, truncated **before** JSON encoding |
  | `CAPTURE_FILE_MAX_BYTES` | 1 MiB | `-s` ceiling, then one final cap-reached record |

  **Budget ownership**: `BUDGET_TOTAL` stays the hook's constant; `plugin_share($total, $n)`
  takes the total as an argument and owns no number of its own. One number, one home.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/ToolCheck.pm` — add `fold_verdicts` (including reason assembly),
  `plugin_share`, the `kind` constants, and the verdict constructors. All new symbols in
  `@EXPORT_OK`, never `@EXPORT`. **Every existing export keeps its signature** (FR6).
- `.cwf/lib/CWF/ToolCheck/Plugin/BashRules.pm` (new) — thin wrapper over the retained
  functions.
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` (new) — constants plus a widen/narrow
  direction flag plus a `verdict` that inverts the match disposition, **delegating** layer
  loading, merging, override/disable and the provenance-keyed `perl` drop to the same
  `load_layer`/`merge_rules` (they already take provenance as a caller argument and are
  plugin-agnostic). Tens of lines, not a parallel implementation.
- `.cwf/scripts/hooks/pretooluse-bash-tool-check` — plugin enumeration, per-plugin budget and
  alarm, DD2a normalisation, fold, emission. `--check` extended per DD10.
- `.cwf/scripts/hooks/pretooluse-payload-capture` (new, Step 6) — DD9.

### Supporting Changes
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — `{ path => bool }` gate map
  replacing positional `partition_manifest($manifest, $register_r3, $register_guard)`
  (line 141, called at 798); capture-hook gate; DD13 matcher derivation; **a key allowlist
  for the new top-level `tool-check` block** (the existing allowlist at line 624,
  `qw(enabled fail-if-unavailable violation-logging)`, is `sandbox`-specific) and a gate
  whose precondition is deliberately **not** `$sandbox_on`, unlike every existing gate.
- `.cwf/lib/CWF/Validate/Hooks.pm` — matcher/`SCOPE` disagreement check, constrained per
  Step 7 (merge helper, validator, diagnostic).
- `.cwf/docs/tool-check-rules.md`, `.cwf/docs/sandboxing.md`, `.cwf/docs/glossary.md`.
- `.cwf/security/script-hashes.json` — recorded through the sanctioned path.
- `t/` — see `e-testing-plan.md`, which owns all test detail.

**No symbols are deleted.** `applies` (DD13) was never implemented. Every existing
`CWF::ToolCheck` export is retained.

### Explicitly NOT in this task
- **`state_dir`/`ensure_state_dir` are not moved to `CWF::Common`.** Review established that
  `CWF::Common` deliberately does **not** read `$TMPDIR` — `$SCRATCH_BASE = "/tmp/claude-$>"`
  carries a comment recording that reading `$TMPDIR` caused path doubling and hook/writer
  divergence in Task 229. Placing a `$TMPDIR`-reading derivation two functions from the
  deliberately `$TMPDIR`-free one invites exactly the "fix" that would break
  `t/pretooluse-bash-tool-check.t:84`, which pins it. The helpers stay private to the hook,
  and the capture hook uses the scratch helpers instead (Step 6). `tmp-paths.md`'s named
  exception for the tool-check state dir therefore stays accurate and needs no edit.
- **No `<sid>.<plugin-id>.last` naming machinery.** Only `bash-rules` has
  `ALLOWS_REPEAT_BYPASS => 1` in this task, so there is one bypass-allowing plugin, one
  filename, and today's `session_state_file` unchanged. The DD6 namespace rules apply when a
  second bypass-allowing plugin exists — not on spec now.
- **`tool-check-seed` and `/cwf-config tool-check` are not generalised.** `bash-rules` keeps
  `bash/` verbatim and `AgentScope` ships with no rules, so a plugin-aware seeder would have
  no caller until the follow-up task. Deferred there.

## Error-Handling Idiom (settled against the codebase, not the abstract rule)

An earlier draft specified `Carp::croak` for library failures. Verification found **zero**
`use Carp` in all of `.cwf/lib/`, and `CWF::ToolCheck` documents itself as never-fatal —
`load_layer` "Malformed entries are skipped (fail-open), never fatal"; `compile_perl` returns
`undef` on failure. Introducing croak would be a third error idiom inside the one module
whose contract is that it does not raise.

**Decision**: `load` returns a `($state, $err)` tuple where `$err` is the structured
`{ kind, layer }` — the idiom `CWF::Common::scratch_dir`/`scratch_parent` already use. This
keeps `undef` from being the sole failure signal (the objection that motivated croak: a bare
`undef` cannot distinguish `config-unreadable` from `config-unparseable`) without reversing
the module's documented posture.

`die` is retained only for internal invariant violations, in the existing
`die "[CWF] ERROR: …\n"` house form.

## Implementation Steps

### Step 1: Evidence probe — **relocated to after Step 7, behind a restart checkpoint**
Not the first step. Two facts force this, and together they also make it cheap:

1. The thing that answers the question is the shipped capture hook (Step 6), and hook
   *registrations* are session-cached — it cannot be exercised in the session that creates it.
2. Step 7's DD13 matcher derivation is *also* registration-affecting and *also* unverifiable
   in-session.

Running the probe after Step 7 means **one restart serves both**, instead of one restart for a
throwaway probe up front and a second for the matcher later. The owner will perform the
restart on request mid-phase, so this stays inside `f-` rather than deferring to `g-`.

**Execution order is therefore: Steps 2 → 7, restart checkpoint, Step 1, Step 8 → 9.** Step
numbers below are left unchanged so every cross-reference in this file and in `c-`/`e-` stays
valid; only the order of execution moves.

**`AgentScope` is consequently built before the evidence arrives.** Safe: it ships inert with
an empty rule set and empty ⇒ `abstain` (Step 5), so it changes no behaviour whatever the
probe returns. The gate no longer gates anything landed by this task — it informs the
follow-up. If `agent_id`/`agent_type` turn out to be absent, `AgentScope`'s scope predicate
needs rethinking before the follow-up configures it; the composition mechanism still stands
and still has two real implementors. Report it; do not silently descope.

**When run:**
- [ ] Enable `tool-check.payload-capture`; run a subagent Bash call; read the payload.
- [ ] **Record field *names and presence* only** — never payload values — in any task file or
      commit. Captured payloads routinely contain credentials (`export TOKEN=…`,
      `Authorization:` headers), and task files are committed and read by reviewer subagents.
- [ ] **Gate**: state which caller-identity fields this build supplies, including if the
      answer is "none".
- [ ] **Teardown, mandatory**: knob back to `false`, capture file unlinked, the moment the
      gate is answered.

### Step 7a: STOP — request the restart
- [ ] Steps 2-7 complete: `prove -r t/` green, `cwf-manage validate` OK, everything committed.
- [ ] **Stop and ask the owner to restart Claude.** Do not proceed to Step 1 or Step 9's
      post-restart half in the same session — the checks would pass without having exercised
      anything, which is worse than not running them.

### Step 2: Pure library code, test-first
- [ ] Write `t/tool-check-compose.t` first (content specified in `e-testing-plan.md`).
- [ ] Implement `fold_verdicts` — **including reason assembly**, which belongs here and not in
      the hook, because the hook is the one component with no unit-test path. Assembly is:
      flatten each reason (strip/escape `\n`, `\r`) **before** prefixing, then prefix with
      plugin id and layer provenance, then order by ascending plugin id, then apply
      `REASON_MAX_CHARS` per reason and `REASONS_MAX_CHARS` total, truncating **on character
      boundaries** with the truncation marked.
      *Flattening first is a security requirement*: reason text originates in a checked-in,
      clone-travelling `guidance` string, so an embedded newline would otherwise let a hostile
      repo fabricate a line that looks like another plugin's label — defeating the very
      labelling DD2b introduces.
- [ ] Implement `plugin_share($total, $n)`, the `kind` constants, and the verdict
      constructors. Assert the `PLUGIN_MAX × PLUGIN_FLOOR ≤ 4s` invariant.
- [ ] Confirm `t/tool-check.t` passes **unmodified**.
- [ ] Record hashes; `cwf-manage validate`.

### Step 3: The plugin contract and `BashRules`
- [ ] Contract constants and the two subs per DD13. Preamble form: explicit
      `use strict; use warnings; use utf8;` — not a `use v5.xx` feature bundle, because
      macOS system-Perl portability is a hard constraint. `use utf8;` is unconditional per
      project convention, not gated on whether non-ASCII bytes are currently present.
- [ ] `PLUGIN_ID` validated against `[a-z][a-z0-9-]*` at load.
- [ ] `load` returns `($state, $err)` per the idiom above.
- [ ] Record hashes; `cwf-manage validate`.

### Step 4: The hook rewrite — the highest-risk step
- [ ] Enumerate active plugins; **registration stays unconditional** (DD4); `bash-rules` gains
      no activation key.
- [ ] Select by `SCOPE` against `tool_name`; `plugin_share(BUDGET_TOTAL, $matched_count)`.
      Handle `$matched_count == 0` before dividing — that is the degenerate case this step
      introduces.
- [ ] **`load` runs inside the same alarmed guarded region as `verdict`.** Today's containment
      of the `BEGIN{}` hazard depends on `compile_perl` being called inside the alarmed loop,
      and `CWF::ToolCheck` states the caller must arm the alarm around it. Splitting `load`
      out of that region would let a trusted-layer rule with `BEGIN{sleep 3600}` hang
      unbounded until the harness SIGKILL.
- [ ] Guarded region idiom: completion flag, immediate `$@` lexical capture,
      `local $SIG{ALRM}`, `Time::HiRes::alarm(0)` on **both** the success and the recovery
      path, and **no `return` inside the eval block**.
- [ ] **Discriminate the captured error**: a structured `{ kind, layer }`, the ALRM handler's
      own die, and anything else are three cases. An unrecognised error is not silently
      folded into a known `kind` — it maps to `matcher-raised` with the cause retained.
- [ ] DD2a normalisation in order: `incomplete` → disposition; repeat-bypass; `observe`
      downgrade with a DD11 record carrying **plugin id, outcome, kind and layer only** —
      never `tool_input`, never reason text.
- [ ] Repeat state on deny: write for plugins that produced the deny and allow the bypass;
      **clear only for plugins that neither denied nor bypassed.** A plugin that bypassed but
      was overridden by another plugin's deny keeps its state — the command never ran, so
      clearing it would force the user through a second deny before its hatch reopened,
      eroding the exact FR6 guarantee DD2a exists to protect.
- [ ] Outer eval retained: fail-open at the hook boundary is unchanged.
- [ ] `prove -r t/` — the three frozen files must pass **unmodified**. An edit demanded to any
      of them stops this step.
- [ ] Record hashes; `cwf-manage validate`.

### Step 5: `AgentScope`, shipped inert
- [ ] Delegation shim per Files to Modify.
- [ ] **Empty effective rule set ⇒ `abstain`, never deny.** An allow-on-match plugin denies on
      non-match, so an empty allowlist would otherwise mean "deny every in-scope call" — a
      lockout primitive held back only by an activation flag that DD4 concedes is not
      integrity-checked. `bash-rules` already has this shape (`return unless @$merged`).
- [ ] Activation reachable only from trusted untracked layers; a checked-in layer may raise it
      at most to `observe` and cannot set it `off` (DD4).
- [ ] DD8 narrow-only enforcement: the checked-in layer is **intersected with**, not unioned
      into, the trusted allowlist.
- [ ] Verify DD7: scoped to subagent calls, so the main agent's Bash is never denied and the
      repair path stays open.
- [ ] Record hashes; `cwf-manage validate`.

### Step 6: The shipped capture hook and its knob
Split from Step 1 — the gate is already answered, so this is FR8's *shipped* capability and
carries its registration fresh-session cost alongside Step 7's matcher derivation.
- [ ] Same shape as `pretooluse-sandbox-logging`, reusing its idiom verbatim: whole body in
      `eval`, silent on every path, always `exit 0`, `# cwf-hook-matcher: Bash`. It **extends
      the family, does not replace** that hook — sandbox-logging keeps recording its presence
      flag; this records payloads and is separately knobbed.
- [ ] Writer: reuse `CWF::Common::append_diagnostic` (already create-0600, `O_NOFOLLOW`,
      declared UTF-8 layer, one-`print` atomic, never dies, never warns) and layer **only**
      the size ceiling and truncation on top.
- [ ] **Location: the scratch helpers, not a third path derivation.** Use
      `scratch_parent`/`scratch_dir`, which are EUID-derived, `$TMPDIR`-free by design, and
      already carry the two-level symlink guard. This removes the hand-rolled
      absolute/directory validation an earlier draft specified — `tmp-paths.md` states no
      canonicalisation is needed by construction.
- [ ] **No `st_uid` stat.** `tmp-paths.md`'s threat model is explicit that containment is the
      atomic `0700` create plus the fail-closed write, with "no TOCTOU stat masquerading as
      the boundary". An earlier draft added exactly that shape.
- [ ] Truncate each record to `CAPTURE_RECORD_MAX_CHARS` **on characters, before JSON
      encoding**. Byte-truncating after encoding splits multi-byte UTF-8 sequences and yields
      a line that is no longer valid JSON — which would defeat the gate whose whole purpose is
      to parse the record.
- [ ] `-s` ceiling at `CAPTURE_FILE_MAX_BYTES`, then one final cap-reached record, then stop.
      Silent truncation would leave an evidence set that looks complete.
- [ ] Knob `tool-check.payload-capture`, **defaulting `false`**, in a new top-level
      `tool-check` block — not `sandbox`, whose every gate is `$sandbox_on && <knob>` while
      tool-check works with the sandbox feature off.
- [ ] Mark the deliberate divergence from "always check `open`/`print`" with an in-file
      comment, so a later reader does not "fix" the silence.
- [ ] Record hashes; `cwf-manage validate`.

### Step 7: Merge helper, validator, diagnostic
- [ ] Gate map; capture gate; `tool-check` block key allowlist.
- [ ] DD13 matcher derivation — explicit tool list, never the empty matcher. **Derive the
      union from all *shipped* plugins' `SCOPE`, not active ones**: activation resolves from
      untracked local layers, so an active-derived matcher would make a checked-in directive
      untrackable and `validate` fire differently per machine.
- [ ] `CWF::Validate::Hooks` disagreement check, read **without executing plugin bodies**, and
      any load wrapped so a failure yields one violation. That module is documented as unable
      to die without aborting the sibling validators composed alongside it.
- [ ] `--check` per DD10: per-plugin dispositions, activation **with its resolving layer**,
      layer status, effective rules, registered-vs-configured divergence (DD12), non-zero exit
      on misconfiguration, and "active with empty allowlist" flagged.
- [ ] **Prohibitions, as explicit checkboxes**: `--check` emits no `tool_input` and no captured
      payload content, ever; the existing "NEVER pipe this output back into agent context"
      warning is carried forward and strengthened, because DD10 widens the output to include
      checked-in-layer (untrusted, repo-authored) rule text.
- [ ] Record hashes; `cwf-manage validate`.

### Step 8: Documentation
- [ ] `tool-check-rules.md` — layer-path table and Enabling section.
- [ ] `sandboxing.md` — FR12's residual (killed / not registered / declined) **and** DD4's
      (activation is not integrity-checked, so a silent downgrade leaves no `validate`
      signal), cross-referenced rather than restated.
- [ ] `glossary.md` — `plugin`, and `tool-check` disambiguating the framework sense from the
      existing "pure policy" comment usage.
- [ ] Capture documentation: sink path, byte ceiling, lifetime, removal command, and the
      operator-facing warning that captures routinely contain credentials — the warning is
      what justifies the knob defaulting off.
- [ ] Error catalogue: every `--check` failure message **and** the `kind` constants, which are
      the machine-facing half of the same API.

### Step 9: Validation

**In `f-` (this phase), no restart needed:**
- [ ] `prove -r t/` green with the three frozen files unmodified.
- [ ] `cwf-manage validate` OK; permissions clamped to recorded values via `fix-security` on
      sight if drift appears.
- [ ] `--check` exercised against a two-plugin configuration with one deliberately
      misconfigured. (`--check` is a script invocation, not a registration, so it is live in
      this session.)
- [ ] Capture knob confirmed `false` in the shipped default.

**After the Step 7a restart, still in `f-`** — these cannot be verified in the session that
wrote them, and reporting them green there would be reporting nothing:
- [ ] The derived matcher registers as intended.
- [ ] The evidence gate (Step 1) answered, and its teardown confirmed: knob `false`, capture
      file absent.

## Constraints Carried From Design
- Core Perl modules only. Preamble is explicit `use strict; use warnings; use utf8;` —
  Approach B, because macOS system-Perl portability is a hard constraint. `use utf8;` is
  unconditional by project convention, not gated on current file content.
- New exports go in `@EXPORT_OK`; nothing is added to `@EXPORT`.
- Recorded permissions are an upper bound — chmod new/edited scripts to the **recorded** value
  (e.g. 0500), not a bumped 0700.
- Hook registrations are session-cached; registration-affecting steps need a fresh session to
  verify. Hook scripts are re-read per invocation.
- Never edit a frozen test to make a change fit.

## Risk Register For This Phase
- **Step 4 regresses the live hook.** Mitigated by the frozen tests running inside that step
  as a stop condition, and by Steps 2-3 landing the pure parts first.
- **The gate returns nothing when it runs after Step 7.** `AgentScope` will already be built.
  Acceptable because it ships inert (empty ⇒ `abstain`), so a negative result costs a rethink
  of its scope predicate before the follow-up configures it — not a rollback of anything
  landed here.
- **The restart is skipped and post-restart checks report a false green.** Mitigated by
  Step 7a being an explicit stop with an owner request, and by Step 9 being split into
  pre- and post-restart halves rather than leaving the boundary to memory.
- **Permission/hash drift across several new files.** Every step ends with a record-and-
  validate bullet — the register's claim and the steps now agree.

## Test Coverage
**`e-testing-plan.md` owns all test detail**, including `t/tool-check-compose.t`'s contents.
Cases this plan requires it to cover: the exhaustive verdict table (rather than four separate
algebraic-law suites), reason ordering / prefixing / flattening / both caps / truncation
marker / a non-ASCII guidance case, `plugin_share` at the floor and at **zero** matched
plugins, the empty-verdict-list fold, `AgentScope` empty-allowlist ⇒ abstain, a slow
`BEGIN{}` yielding `incomplete(budget-exhausted)` rather than hanging, multi-line guidance
yielding a single labelled line, and the two-plugin state case (A bypasses, B denies ⇒ A's
state survives).

## Validation Criteria
**See `e-testing-plan.md`.**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

If Step 1's gate returns a negative result, that is not a licence to descope silently: report
it and get a decision on whether Step 5 proceeds with a different matching basis or defers to
the follow-up task.

## Review Note
Five columns reviewed this plan. The changes that altered it rather than polished it: the
evidence probe was split from the shipped capture hook (removing four permanent surface
changes from the critical path and dissolving the teardown hazard); the `state_dir` move to
`CWF::Common` was **dropped** as contradicting that module's documented Task 229 decision not
to read `$TMPDIR`; `Carp::croak` was replaced with the codebase's existing `($value, $err)`
tuple after verification found zero `use Carp` in `.cwf/lib` and a module documented as
never-fatal; the `st_uid` check was removed as the "TOCTOU stat masquerading as the boundary"
that `tmp-paths.md` names; `load` was pulled inside the alarm to keep the `BEGIN{}` hazard
contained; reason assembly moved into the pure fold with flattening before prefixing; and
`AgentScope`'s empty rule set was made `abstain` rather than deny-all.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All nine steps completed. The step ordering survived contact, with one deliberate
mid-phase change: **step 1, the evidence probe, was relocated behind a restart checkpoint**
(`165893a`) once it was clear hook registration is read at session start (DD12), so the
probe could not observe its own registration in the authoring session. Step 9 was split
across the same boundary — its pre-restart half committed with the documentation, its
post-restart half carrying M-1 (live positive control on the derived matcher), M-2 (the
evidence gate) and M-3 (teardown confirmed clean on all three artefacts).

Final shape: `.cwf/lib/CWF/ToolCheck.pm` (+317), two plugins (+316), the hook rewrite
(+656), the separate payload-capture hook (+209), `CWF::Validate::Hooks` (+126), and
`cwf-claude-settings-merge` (+93).

## Lessons Learned
- **A step that must observe its own registration needs a restart checkpoint written into
  the plan, not discovered during it.** The relocation cost a commit and a re-plan; DD12
  had the fact, the step sequence did not use it.
- Teardown deserves its own milestone. M-3 asserted three separate things were clean
  (`cwf-project.json`, `.claude/settings.json`, the capture sink) — an evidence probe that
  leaves a hook registered or a payload sink on disk is a worse outcome than one that
  never ran.
- The line counts are the argument the design never had to make. 347 → 1,743 lines across
  five files is what "the unit is a plugin" cost, and it belongs beside DD1's missing
  alternative rather than only in a retrospective.
