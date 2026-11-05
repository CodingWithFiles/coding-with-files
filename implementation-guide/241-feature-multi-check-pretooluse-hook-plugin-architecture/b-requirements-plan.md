# Multi-check PreToolUse hook plugin architecture - Requirements
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.2

## Goal
Define what the PreToolUse hook must do once it hosts more than one check, where the
checks differ both in what a match means and in what a failure means.

### What already exists (corrects the `a-` premise)

Plan review established that this task **generalises a shape CwF already ships twice**,
rather than inventing one. Three PreToolUse hooks exist today:

| Hook | Matcher | Match disposition | Failure disposition |
|---|---|---|---|
| `pretooluse-bash-tool-check` | `Bash` | deny-on-match | fail-open |
| `pretooluse-planning-write-guard` | `Edit\|Write` | **allow-on-match** | **fail-closed** |
| `pretooluse-sandbox-logging` | `Bash` | none (observe-only) | fail-open |

Both dispositions therefore already have a working realisation, each with its policy in a
library (`CWF::ToolCheck`, `CWF::PlanningGuard`) and its I/O in a thin hook. The
write-guard already carries the `off | observe | enforce` knob this task would otherwise
have invented, and already demonstrates the load-bearing lesson for a fail-closed check:
**its no-brick guarantee comes from narrow scope, not from leniency** — only crown-jewel
paths are ever denied.

Two consequences the `a-` plan got wrong and this file corrects:

- `a-` says the Bash check "is the only registered PreToolUse hook". It is not.
- The "avoid the undocumented multi-hook merge" premise is narrower than stated. Two
  hooks are **already co-registered on the same `Bash` matcher**, so that exposure exists
  today; and the write-guard and the capture hook both stay outside any composition. The
  composition rule this task delivers governs **only checks inside this one hook**.
  Cross-hook merge remains harness behaviour and is not eliminated. What the task buys is
  that the *new* restriction — a deny-capable check sharing the `Bash` matcher with the
  existing deny-capable check — is composed by a rule we wrote, instead of by one we
  would have to discover.

**Terminology**: the request called these "plugins". "Check" is the better noun, but it
is already bound: `CWF::ToolCheck`, `.cwf/docs/tool-check-rules.md` and `tool-check-seed`
use "tool-check" for the whole framework. Disambiguating that is a deliverable (FR13),
not a footnote.

## Functional Requirements
### Core Features

- **FR1 — More than one check per invocation.** A single hook invocation evaluates every
  *present* check (FR3) and produces one decision for the tool call.
  - *Acceptance*: with two checks configured, both are evaluated on one call and the
    emitted decision reflects both.

- **FR2 — Per-check match disposition.** Each check declares whether a match means deny
  (no match ⇒ allow) or means allow (no match ⇒ deny), generalising the two dispositions
  `CWF::ToolCheck` and `CWF::PlanningGuard` already realise separately.
  - *Acceptance*: for the same input and rule set, the two dispositions produce opposite
    decisions, and the declaration is per check, not global.

- **FR3 — Per-check failure disposition, with failures carried as data.** Each check
  declares whether failing to reach a verdict contributes nothing (open) or denies the
  call (closed). A check's verdict carries the **failure kind** and **originating layer**
  as structured values, not as message text.
  - *Presence*: a check that is not configured at all is **absent** and is not evaluated —
    it can neither match nor fail. A check that is configured but whose configuration is
    unreadable, unparseable or empty is **present and failed**. The distinction must be
    stated, because for a fail-closed check it is the difference between a no-op and
    denying every call.
  - *Acceptance*: unreadable configuration, a matcher that raises, and a check that never
    completed each produce the declared outcome for that check, independently of every
    other check's disposition; an absent fail-closed check denies nothing.
  - *Acceptance*: an unrecognised value for either disposition resolves to the open/allow
    reading and is reported as an error by the diagnostic — the failure disposition cannot
    be used to resolve a failure to parse the failure disposition.
  - *Constraint*: failure detection must not rest on the truthiness of `$@`. Both idioms
    the Perl sources prefer (`try`/`catch`, `Try::Tiny`) are excluded by the core-only and
    system-perl constraints, so an immediate-lexical capture or an explicit completion
    flag is required. A clobbered `$@` would read as "completed, no match", which under a
    fail-closed check silently converts a deny into an allow — the precise conflation this
    requirement exists to prevent.

- **FR4 — A written, deterministic composition rule.** The decision is derived from the
  per-check verdicts by a rule stated in shipped documentation, expressed as a fold with a
  named identity element (the natural identity being a fail-open check that contributed
  nothing).
  - *Scope*: the rule governs only checks inside this hook. Merging across separately
    registered hooks stays harness behaviour; this requirement does not claim to change it.
  - *Order*: for runs where every present check reaches a verdict, permuting evaluation
    order does not change the outcome. Where the budget binds, see FR5.
  - *Deny reason*: when more than one check denies, the reason is selected by a stated
    rule that does not silently discard a protection's explanation. Each reason remains
    the matched rule's guidance verbatim, or a fixed enumerated token — never reflected
    `tool_input`.
  - *Acceptance*: every combination of verdicts across **three** checks maps to the stated
    outcome, and permuting order changes nothing. Two checks cannot distinguish a
    well-formed fold from an ad-hoc pairwise rule.

- **FR5 — A per-check time bound; starvation is a verdict, deterministically.** No single
  check can consume the shared budget such that a later check never reaches a verdict.
  A check that is starved, killed mid-match, or otherwise never completes is *failed*
  (FR3), not "found nothing".
  - *Acceptance*: a check with a pathological matcher does not prevent a later check from
    reaching a verdict.
  - *Acceptance*: with the budget deliberately exhausted, a fail-closed check denies and a
    fail-open check does not.
  - *Note (a real tension, resolve in `c-`)*: FR4's order-independence and budget
    starvation are in conflict — if exhaustion yields a verdict, evaluation position
    decides who is starved. FR4 is therefore scoped to complete runs, and this requirement
    must close the gap the other way: either the budget is partitioned so each check has a
    position-independent share, or the starvation rule is itself deterministic and stated.
    An unpartitioned budget plus a fail-closed check is a denial-of-service on every tool
    call.

- **FR6 — The existing Bash check is preserved, and its escape hatch is reconciled.** Its
  rule schema, three configuration layers, precedence and override/disable semantics,
  checked-in `perl` drop, and first-match-wins ordering are unchanged in observable
  behaviour.
  - *The repeat-bypass conflict, stated not deferred*: today `decide_repeat` is applied
    once to the whole-hook verdict against one shared per-session state file. Preserved
    unchanged in a multi-check world, **repeating a command would bypass a deny from any
    check** — so a fail-closed allowlist check is defeated by pressing enter twice. This
    requirement therefore states that the bypass is per-check and that a check may decline
    it; the existing Bash check keeps the bypass, and a check whose match disposition is
    allow-on-match does not get one by default. This is the one place where "preserve
    existing behaviour" and "add a protection" are directly incompatible, and it is
    resolved in favour of the protection.
  - *Acceptance*: `t/pretooluse-bash-tool-check.t`, `t/tool-check.t` and
    `t/tool-check-seed.t` pass unmodified — this file is the single owner of that frozen
    list. An edit required to any of them is a stop-and-reassess signal, not a fix.
  - *Acceptance*: with exactly one check configured, the composed hook's decisions are
    indistinguishable from today's for every case those tests cover.

- **FR7 — One source of truth for scope.** A check states which tool calls it concerns and
  is consulted only for those; the hook's registered matcher is derived from, or validated
  against, the union of the present checks' scopes.
  - *Bound*: any widening is to an explicit tool-list matcher covering exactly the declared
    scopes — never the empty (all-tools) matcher, which would multiply invocations across
    every tool against a fixed wall-clock budget.
  - *Security*: widening beyond `Bash` is a **surface** decision, not only a coverage one.
    It means `tool_input` for `Read`/`Write`/`Edit`/`WebFetch` — file contents, URLs, patch
    bodies — begins flowing through rule matching and through user-supplied `perl`
    matchers. If registration widens, a check receives only the payload fields its declared
    scope requires, and no widened payload is written to state or diagnostics.
  - *Acceptance*: a Bash-scoped check is not consulted for a non-Bash call; a check
    declaring a scope the registration does not deliver is a validation failure, not a
    silent no-op.
  - *Note*: scope is already declared today by the `# cwf-hook-event:` /
    `# cwf-hook-matcher:` directives that `cwf-claude-settings-merge` parses and
    `CWF::Validate::Hooks` validates. A per-check scope must not become a second,
    independently drifting declaration.

- **FR8 — Payload capture, by extending the hook that already does this.** An operator can
  capture the complete PreToolUse payload for a tool call, including a call made by a
  subagent, without influencing any decision.
  - *Reuse*: `pretooluse-sandbox-logging` is already an observe-only PreToolUse hook on the
    `Bash` matcher — whole body in `eval`, emits no decision, always exits 0, appends via
    `CWF::Common::append_diagnostic` (creates `0600`, refuses to follow a symlink, swallows
    write failure). This requirement extends or clones that hook and reuses
    `append_diagnostic`; it does not specify a new appender.
  - *The real delta*: sandbox-logging deliberately records a presence flag and **never** the
    raw command. This capture wants the complete payload. That inversion is the whole
    security difference and drives the constraints below.
  - *Opt-in and bounded*: the capture is off by default, explicitly enabled, and has a
    stated retention bound. An always-on full-payload dump is a standing plaintext sink for
    whatever passes through `tool_input`.
  - *Distinct location*: the capture must not write where subagents routinely read. The
    per-task scratch directory is where reviewer `.out` files live and where reviewer agents
    are pointed; raw attacker-influenceable command text there is a prompt-injection
    delivery path for every later agent that globs it. Name a separate location.
  - *Silence*: the capture emits nothing on stdout or stderr that enters conversation
    context. A per-call confirmation line is a context tax on every tool call for the
    remainder of the session.
  - *Acceptance*: a captured payload from a subagent tool call exists on disk; the task
    states from it which caller-identity fields this build supplies, including if the
    answer is "none"; a capture that cannot write (unwritable dir, full disk) still allows
    the call and emits nothing.
  - *Constraint*: it stays a **separate hook**, not a check — the owner's explicit
    instruction, and consistent with it having no decision to compose.

- **FR9 — Deactivation reuses the existing vocabulary and is disposition-aware.** The
  activation states are the `off | observe | enforce` enum the write-guard already ships
  and `.cwf/docs/sandboxing.md` already documents, unless a stated reason forces otherwise.
  Documentation states what each state means for each match disposition.
  - *Acceptance*: deactivating a deny-on-match check and deactivating an allow-on-match
    check are visibly different acts in the diagnostic output and in the documentation —
    one removes a nuisance, the other removes a protection.

- **FR10 — The dispositions have a trust boundary.** The checked-in layer — the one that
  travels via `git clone` from a repo the user may not have authored — may not introduce a
  check, nor declare or alter either disposition. Dispositions resolve only from the layers
  the kill-switch already trusts (project-local, user-global), or are fixed by the check's
  code.
  - *Rationale*: this is the new threat the task creates, and two reviewers reached it
    independently. Today the checked-in layer is bounded: its `perl` rules are dropped, so
    its worst outcome is a nuisance deny of specific commands, every failure being
    fail-open. A checked-in layer able to declare allow-on-match **plus** fail-closed
    configures a check that denies everything — a hostile-repo brick of the user's Bash
    tool, requiring no code execution and entirely unaffected by the `perl` drop. The
    reasoning that produced the `perl` drop applies here verbatim.
  - *Acceptance*: a checked-in layer attempting to introduce a check or set a disposition
    has no effect on the decision, and the attempt is visible in the diagnostic.

- **FR11 — A self-inflicted deny is recoverable.** A deny produced by any check must be
  repairable without using a tool that check denies, and the repair path is named in the
  deny reason or in the shipped documentation.
  - *Precedent*: the write-guard's no-brick guarantee comes from **scope, not leniency** —
    only crown-jewel paths are ever denied, so the repair path is always open. A
    fail-closed check here should earn its safety the same way.
  - *Acceptance*: with a fail-closed check denying, an operator can still reach and correct
    the configuration.

- **FR12 — The limits of fail-closed are shipped, stated once.** The conditions under which
  a fail-closed check does **not** deny — because the hook did not run at all — are stated
  in user-facing documentation and cross-referenced rather than restated.
  - *Target*: `.cwf/docs/sandboxing.md` already carries the "CWF advises; the OS enforces;
    the operator overrides" position and enumerates bypasses; `.cwf/docs/tool-check-rules.md`
    carries the fail-open contract. The residual belongs in one of these, referenced from
    the other — not as a third parallel statement.
  - *Acceptance*: a reader of the shipped documentation can name at least the timeout/kill
    and not-registered cases without reading this task's files.
  - *Rationale*: `on_error: deny` governs only in-hook failure; the harness fails open when
    the hook is killed or absent. A knob named for a guarantee it cannot give is a
    misfeature unless the residual is written beside it.

- **FR13 — The naming collision is resolved, not inherited.** "check" is already bound to
  the whole framework by `CWF::ToolCheck`, `.cwf/docs/tool-check-rules.md`, `tool-check-seed`
  and `t/tool-check.t`, and `.cwf/docs/glossary.md` has an entry for neither sense.
  - *Acceptance*: either the sub-unit takes a noun not already bound, or `glossary.md`
    gains the disambiguating entries and `tool-check-rules.md` is reworded to match.

- **FR14 — The diagnostic reports the multi-check state, and only that.** The human-facing
  `--check` diagnostic reports, per check, its dispositions, activation state, configuration
  layer status and effective rules; it exits non-zero when any check is misconfigured.
  - *Bound*: it reports configuration and status only. It never emits `tool_input` or any
    captured payload content — for an allow-on-match check the rule set *is* the protection
    boundary, and the diagnostic is the obvious place someone would later add "and the last
    captured payload".
  - *Acceptance*: with two checks configured, one misconfigured, the diagnostic names both,
    distinguishes them, reports the failure kind and originating layer from FR3's structured
    verdict rather than by parsing message text, and exits non-zero.

### User Stories
- **As a CwF maintainer** I want to add a deny-capable check that shares the `Bash` matcher
  with the existing one **so that** their interaction is governed by a rule I wrote rather
  than one I would have to discover by experiment.
- **As a CwF user** I want a restriction I rely on for safety to say plainly where it stops
  working **so that** I do not build a security assumption on a knob that cannot hold it.
- **As a CwF user** I want a repo I cloned to be unable to configure a check that denies
  everything **so that** cloning stays a safe act.
- **As a CwF user** I want the existing Bash guidance behaviour to keep working exactly as
  it does **so that** a framework change does not start blocking my own commands.
- **As a CwF maintainer** I want to see the actual hook payload for a subagent call **so
  that** the follow-up work rests on evidence rather than on documentation.

## Non-Functional Requirements
### Performance (NFR1)
- The whole-hook wall-clock budget does not increase to accommodate more checks: the
  in-process bound stays at its current value and the harness `timeout` stays at 5s. This
  is a **deliberate trade**, not an oversight — more checks share one budget and starvation
  is a verdict (FR5), rather than a reason to grow the budget. `c-` must not quietly relax
  it.
- No additional filesystem reads per layer beyond the single pass the hook already makes; a
  check contributes reads only for its own configuration.
- A configuration with no checks present remains a strict no-op — no compile, no match, no
  state I/O.

### Usability (NFR2)
- A misconfigured check is diagnosable from `--check` output alone, naming the check, the
  layer and the failure kind.
- The disposition names state behaviour rather than implementation, and a reader can tell
  which deactivation removes a protection.
- Existing configuration files continue to work with no edit.
- Every failure message `--check` can emit is documented, since NFR2 makes it the sole
  diagnosis route.

### Maintainability (NFR3)
- Composition and per-check verdict logic are unit-testable without invoking a live hook,
  matching the existing policy-in-library / IO-in-hook split of both `CWF::ToolCheck` and
  `CWF::PlanningGuard`.
- Adding a further check later requires no change to the composition logic.
- `prove -r t/` passes; new behaviour has tests; no existing test is disabled or edited to
  accommodate the change (FR6).

### Security (NFR4)
- The checked-in-layer `perl` drop is preserved and applies to every check accepting a
  code-shaped matcher; provenance is supplied by the reader, never read from rule content.
- No configuration-supplied regex is matched with code-block evaluation enabled.
- A deny reason is the matched rule's guidance verbatim or a fixed enumerated token; no
  check reflects any part of `tool_input` into the reason.
- The kill-switch trust boundary (project-local and user-global; checked-in excluded) is
  not weakened, and FR10 extends the same boundary to the dispositions.
- **Unreviewed**: the curated best-practice sources for security requirements and security
  design are both stubs. This block was assessed against no external reference and must be
  treated as unreviewed rather than as compliant.

### Reliability (NFR5)
- Fail-open remains the default for any check that does not declare otherwise, and remains
  the behaviour of the existing Bash check.
- No failure mode prevents a legitimate tool call when every present check is fail-open —
  the "never brick Bash" property is retained.
- A fail-closed check's safety rests on narrow scope (FR11), following the write-guard's
  precedent, rather than on the absence of failures.

## Constraints
- Perl, core modules only; `use utf8;` in every `.cwf/` Perl file; POSIX-only. This excludes
  both `Try::Tiny` and, in practice, the feature-gated `try`/`catch` — see FR3.
- The hook is on the critical path of every matching tool call.
- Recorded permissions are an upper bound; new or edited hashed scripts are chmod'd to the
  recorded value and hashes re-recorded through the sanctioned path.
- Hook *registrations* are session-cached: a registration change is not live in the running
  session, so testing a new registration requires a fresh session. Hook *scripts* are
  re-read per invocation and can be tested in place.
- The observe-only capture stays a separate hook (owner's explicit constraint).
- This task delivers the mechanism; the agent-scoped reviewer allowlist and the
  `review-report-write` helper are the recorded follow-up task.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes — capture, composition, documentation.
- [x] **Risk**: high-risk components needing isolation? Yes — the live hook.
- [ ] **Independence**: separable? Sequential, not parallel.

**Verdict**: unchanged — one task; FR8's capture is the stop-and-reassess gate.

## Acceptance Criteria
- [ ] **AC1**: Three checks compose per the shipped fold; permuting evaluation order changes
      no outcome for runs that complete within budget. *(FR1, FR4)*
- [ ] **AC2**: With the budget exhausted, a fail-closed check denies and a fail-open check
      does not; a pathological matcher in one check does not starve a later one. *(FR5)*
- [ ] **AC3**: The frozen test list in FR6 passes unmodified, and a single-check
      configuration is behaviourally indistinguishable from today. *(FR6)*
- [ ] **AC4**: A captured PreToolUse payload from a subagent call is on disk in a location
      no subagent routinely reads; the task states which caller-identity fields this build
      supplies, including "none"; a failing capture allows the call and emits nothing.
      *(FR8)*
- [ ] **AC5**: A checked-in layer cannot introduce a check or set a disposition, and the
      attempt is visible in the diagnostic. *(FR10)*
- [ ] **AC6**: An absent fail-closed check denies nothing; a present-but-unreadable one
      denies; an unrecognised disposition resolves open and is reported as an error. *(FR3)*
- [ ] **AC7**: With a fail-closed check denying, the configuration remains reachable and
      correctable. *(FR11)*
- [ ] **AC8**: Shipped documentation names the conditions under which a fail-closed check
      does not deny, states what each activation state means per match disposition, and does
      so in one place with cross-references. *(FR9, FR12)*
- [ ] **AC9**: `--check` reports both checks, their dispositions, activation and layer
      status from structured verdict data, emits no `tool_input` or payload content, and
      exits non-zero when one is misconfigured. *(FR14)*
- [ ] **AC10**: A check declaring a scope the registration does not deliver fails
      validation. *(FR7)*

## Open Questions Raised by Review (for `c-`)
1. FR5's budget partitioning versus FR4's order-independence — which side gives.
2. Whether dispositions are configuration at all, or fixed in each check's code. FR10 bounds
   the trust either way, but "fixed in code" makes the whole class of attack unreachable and
   is the simpler answer if nothing needs the flexibility.
3. Whether the sub-unit noun changes (FR13) or the glossary absorbs both senses.
4. Whether the second check built to prove the mechanism is the real agent-scoped allowlist
   or a minimal one — the reviewer restriction itself is the follow-up task.

## Review Note
The improvements reviewer recommended trimming to ~9 FRs by removing duplication. Four of
its five trims were applied (FR5-into-FR3 folding, FR1's duplicated clause, the NFR5
restatement, the standing-rule AC). The FR count nonetheless rose to 14, because the
security, robustness and misalignment columns added requirements that are load-bearing
rather than decorative — the disposition trust boundary, the repeat-bypass conflict, the
per-check bound, recoverability, and the naming collision. That is a real tension and is
recorded rather than smoothed: `c-` should look for opportunities to collapse FRs whose
implementations turn out to be the same mechanism.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and NFR was exercised. Two that had no assertion behind them at the end of `f`
were closed in `g` rather than presumed: **FR3**'s fail-closed error path (a caller must
*act* on `$err` even when `$state` is usable — TC-14 pinned only that distinct `kind`
values come back from `load`) and **NFR1** (an allow leaves no state behind).

The "What already exists" survey corrected a factual error carried from `a-`: this is one
of three registered PreToolUse hooks and one of two sharing the `Bash` matcher, not the
only one. That correction narrowed the plan's own merge-rule premise, and — read again at
retrospective — it was the first evidence that the multi-hook composition question was
answerable by inspection rather than assumption.

## Lessons Learned
- **A requirement can be met by the code and unasserted by the suite, and a green run says
  nothing about a test that was never written.** FR3 and NFR1 were both satisfied by the
  implementation and covered by nothing. Finding them meant walking the FR list against
  the test file, not reading a pass count.
- The "What already exists" section earned its place by contradicting the parent plan.
  A survey that only confirms the plan it serves is not doing work.
