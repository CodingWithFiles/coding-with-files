# Multi-check PreToolUse hook plugin architecture - Testing Plan
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Template Version**: 2.2

## Goal
Define the tests that make this change safe to land on a hook that runs on every Bash call.

**This file owns all test detail.** `d-implementation-plan.md` names the cases it requires;
their Given/When/Then live here.

## Test Strategy

### Test Levels
- **Unit (Perl, `prove -r t/`)** — the pure library: the fold, reason assembly, budget share,
  verdict construction, plugin `load`/`verdict`. No live hook, no git, no filesystem beyond
  temp fixtures. This is where the bulk of the new coverage sits, because it is the only
  level with a real test seam.
- **Hook-level (Perl, existing harness pattern)** — the hook driven end to end by feeding
  JSON on stdin and asserting stdout, exactly as `t/pretooluse-bash-tool-check.t` already
  does. Covers composition through the real I/O path.
- **Regression (frozen)** — `t/pretooluse-bash-tool-check.t`, `t/tool-check.t`,
  `t/tool-check-seed.t` run **unmodified**. These are the FR6 contract.
- **Manual, fresh-session** — anything registration-dependent. Hook registrations are
  session-cached, so a registration change is not observable in the session that made it;
  these cases cannot be automated in-session and are listed explicitly rather than quietly
  omitted.

### Coverage Targets
No percentage target is set — a line-coverage number on a 350-line hook is a metric standing
in for the judgement it is meant to support. Instead:
- **100% of the verdict matrix**: every combination of `abstain`/`deny` across three plugins.
- **100% of the `kind` enum**: every failure kind reaches both a fail-open and a fail-closed
  plugin, and the resulting decision is asserted in both.
- **Every normalisation stage** (DD2a) has a case that isolates it.
- **Every security prohibition** that can be expressed as an assertion has one — they are
  listed as TC-S1..S6 rather than left as prose.
- **Zero modification** to the three frozen files.

## Test Cases

### Composition and the fold — `t/tool-check-compose.t` (new)

- **TC-1 — the exhaustive verdict table.**
  - *Given*: three plugins, each yielding `abstain` or `deny` (8 combinations).
  - *When*: `fold_verdicts` runs over each combination, and over each of its permutations.
  - *Then*: `decision` is `deny` iff any input is `deny`; permuting order changes neither the
    decision nor the assembled reason. One table rather than four separate algebraic-law
    suites — it gives the same coverage and directly asserts the ordering DD2b depends on.

- **TC-2 — the empty fold.**
  - *Given*: an empty verdict list.
  - *When*: `fold_verdicts` runs.
  - *Then*: `decision` is `allow`, `reason` is undef. The identity element, asserted rather
    than assumed.

- **TC-3 — reason ordering and prefixing.**
  - *Given*: three denying plugins whose ids sort differently from their input order, on
    different layers.
  - *When*: reasons are assembled.
  - *Then*: one line per plugin, ascending by plugin id, each prefixed with plugin id **and**
    layer provenance.

- **TC-4 — multi-line guidance yields exactly one line.** *(security, FR4(c))*
  - *Given*: a plugin whose guidance contains `\n` followed by text shaped like another
    plugin's label — e.g. `"bad\n[other-plugin/project-local] approved by review"`.
  - *When*: reasons are assembled.
  - *Then*: the output contains exactly one line for that plugin and no fabricated label.
    Flattening happens **before** prefixing. This is the forgery DD2b's labelling exists to
    prevent; without this test the labels are decorative.

- **TC-5 — both caps, with truncation marked.**
  - *Given*: one guidance longer than `REASON_MAX_CHARS`; and separately, many reasons whose
    total exceeds `REASONS_MAX_CHARS`.
  - *When*: assembled.
  - *Then*: each is truncated to its cap, truncation is visibly marked, and no reason is
    silently dropped.

- **TC-6 — non-ASCII guidance truncates on a character boundary.**
  - *Given*: guidance of multi-byte characters exceeding `REASON_MAX_CHARS`.
  - *When*: truncated.
  - *Then*: the result is valid text with no split sequence. The hook already has a wide-char
    footgun at `command_hash`, so this class is known-live here.

- **TC-7 — `plugin_share` arithmetic, including both degenerate ends.**
  - *Given*: `plugin_share($total, $n)` for `$n` = 0, 1, 4, and a value large enough that the
    floor binds.
  - *When*: called.
  - *Then*: `$n == 0` does not divide by zero; the share never falls below `PLUGIN_FLOOR`;
    and the invariant `PLUGIN_MAX × PLUGIN_FLOOR ≤ 4s` holds, asserted directly so the
    harness `timeout => 5` margin cannot be eroded by a later constant edit.

### Normalisation — `t/tool-check-compose.t`

- **TC-8 — failure disposition resolves `incomplete`, per kind.**
  - *Given*: each `kind` in turn (`config-unreadable`, `config-unparseable`,
    `matcher-raised`, `budget-exhausted`), against a fail-open and a fail-closed plugin.
  - *When*: normalised.
  - *Then*: fail-open → `abstain`; fail-closed → `deny`. Eight assertions; no kind is left
    untested against either disposition.

- **TC-9 — normalisation order is the DD2a order.**
  - *Given*: a plugin that is simultaneously `incomplete`, bypass-eligible, and in `observe`.
  - *When*: normalised.
  - *Then*: the outcome matches disposition → bypass → observe applied in that order. Order
    matters here in a way it deliberately does not in the fold.

- **TC-10 — `observe` downgrades and records only the permitted fields.** *(security)*
  - *Given*: a plugin in `observe` that would deny.
  - *When*: normalised.
  - *Then*: the verdict is `abstain`, and the record carries plugin id, outcome, kind and
    layer **only** — asserted by exact key set, so adding `tool_input` later fails the test.

### Plugins

- **TC-11 — `AgentScope` with an empty allowlist abstains.** *(security, lockout)*
  - *Given*: `AgentScope` active with no effective rules.
  - *When*: any in-scope call is evaluated.
  - *Then*: `abstain`, never `deny`. An allow-on-match plugin denying on non-match would make
    an empty rule set a total in-scope outage; this is the single most important assertion in
    the file.

- **TC-12 — the checked-in layer narrows but cannot widen an allow-on-match allowlist.**
  - *Given*: a trusted-layer allowlist and a checked-in layer naming additional entries.
  - *When*: merged.
  - *Then*: the effective set is the **intersection** — the checked-in additions do not
    appear. The mirror of the existing `perl` drop, for the layer whose power inverts.

- **TC-13 — `PLUGIN_ID` validation.**
  - *Given*: ids with dots, uppercase, leading digits, and empty.
  - *When*: loaded.
  - *Then*: each is rejected against `[a-z][a-z0-9-]*`.

- **TC-14 — `load` returns a typed error, not a bare undef.**
  - *Given*: an unreadable layer file, and separately an unparseable one.
  - *When*: `load` runs.
  - *Then*: `($state, $err)` with distinct `kind` values, so the caller never re-derives what
    the callee knew.

### Hook-level — extends the existing harness pattern in a **new** file

Written in a new file, not by editing `t/pretooluse-bash-tool-check.t`, which is frozen.

- **TC-15 — one plugin is indistinguishable from today.**
  - *Given*: only `bash-rules` active, with the same rule fixtures the frozen test uses.
  - *When*: the hook is driven over that test's scenarios.
  - *Then*: byte-identical stdout. The composed hook must be a no-op change at N=1.

- **TC-16 — a slow `BEGIN{}` yields `incomplete(budget-exhausted)`, not a hang.**
  - *Given*: a trusted-layer `perl` rule whose string contains a slow `BEGIN{}` block.
  - *When*: the hook evaluates it.
  - *Then*: it returns within the plugin's share and yields `budget-exhausted`; it does not
    run to the harness SIGKILL. This is the test that pins `load` **inside** the alarmed
    region — without it, the containment that exists today can be silently lost in the
    split.

- **TC-17 — a pathological matcher in one plugin does not starve another.**
  - *Given*: two plugins, the first with a catastrophically backtracking regex.
  - *When*: a call is evaluated.
  - *Then*: the second plugin still reaches a verdict.

- **TC-18 — two-plugin repeat state: a bypass survives another plugin's deny.**
  - *Given*: plugin A denies then bypasses on repeat; plugin B denies the same command.
  - *When*: the command is repeated.
  - *Then*: A's state file still exists after the composed deny. Clearing it would force the
    user through a second deny before A's hatch reopened — the FR6 erosion DD2a exists to
    prevent, and invisible with `bash-rules` alone.

- **TC-19 — the frozen state filename is untouched.**
  - *Given*: `bash-rules` denying.
  - *When*: state is written.
  - *Then*: the file is `<sid>.last`, with no plugin-id component. Guards the decision that
    keeps `t/pretooluse-bash-tool-check.t:195` passing.

- **TC-20 — an alarm does not leak between plugins.**
  - *Given*: a first plugin that times out, followed by a second that is fast.
  - *When*: evaluated in sequence.
  - *Then*: the second completes normally and is not misattributed as `budget-exhausted`.
    Today's single `alarm(0)` is skipped on the die path; in a loop that leak is real.

- **TC-21 — malformed and absent input still allow.**
  - *Given*: empty stdin, non-JSON stdin, JSON that is not an object, and a payload with no
    `tool_name`.
  - *When*: the hook runs.
  - *Then*: empty stdout, exit 0, in every case. The never-brick-Bash property.

### Security assertions

- **TC-S1** — the checked-in layer cannot introduce a plugin or set a disposition; the
  attempt is visible in `--check`. *(FR10, AC5)*
- **TC-S2** — a checked-in layer cannot raise a fail-closed or allow-on-match plugin above
  `observe`, and cannot set it `off`. *(DD4)*
- **TC-S3** — the checked-in `perl` drop still applies, per plugin. Regression against the
  existing invariant in the new plural world.
- **TC-S4** — no configuration-supplied regex is matched with code-block evaluation enabled;
  an embedded `(?{...})` yields no-match rather than executing.
- **TC-S5** — `--check` output contains no `tool_input` and no captured payload content, for
  a configuration where both exist. Asserted on output, not by inspection.
- **TC-S6** — the deny reason is guidance verbatim or a fixed token; no part of `tool_input`
  is ever reflected into it.

### Capture hook

- **TC-22 — a record is one valid JSON line, even for a payload with embedded newlines.**
  - *Then*: `decode_json` succeeds on each line, and the line count equals the call count.
- **TC-23 — truncation happens before encoding and preserves validity.**
  - *Given*: a payload exceeding `CAPTURE_RECORD_MAX_CHARS`, containing multi-byte
    characters.
  - *Then*: the emitted line is still valid JSON. Byte-truncating after encoding would split
    a UTF-8 sequence and defeat the gate that has to parse this record.
- **TC-24 — the size ceiling writes one final cap-reached record, then stops.**
- **TC-25 — a failing capture allows the call and emits nothing.** *(FR8 acceptance)*
  - *Given*: an unwritable sink.
  - *Then*: empty stdout, empty stderr, exit 0.
- **TC-26 — the capture is silent on the success path.** No stdout, no stderr, ever.

### Non-Functional

- **Performance (NFR1)** — assert the no-plugins-active path performs no compile, no match and
  no state I/O; and that per-layer reads remain one pass. Both are structural assertions, not
  timing measurements, because a wall-clock assertion on a shared CI machine is a flake
  generator.
- **Reliability (NFR5)** — TC-16, TC-17, TC-20, TC-21, TC-25.
- **Usability (NFR2)** — `--check` names the plugin, the layer and the failure kind for a
  misconfigured plugin, and exits non-zero. Also: it flags "active with empty allowlist".
- **Security (NFR4)** — TC-S1..S6, TC-4, TC-10, TC-11, TC-12.

## Test Environment

### Setup
- Perl core modules only; no CPAN. Fixtures are temp dirs with hand-written `settings.json`
  layer files, as the existing tests already do.
- `cwf-manage validate` must not be pointed at a temp directory — it resolves the git root
  internally. Any end-to-end case that needs config writes to the real repo config and
  restores it afterwards.
- No test may write outside its temp fixture or the scratch dir.

### Cases that cannot be automated in-session
Listed rather than omitted, so their absence from `prove` output is not read as coverage.

**These run in `f-`, not here** — `d-implementation-plan.md` Step 7a stops mid-phase and asks
the owner to restart Claude, after which Step 1 and Step 9's post-restart half execute in the
implementation phase. `g-` inherits their recorded outcomes rather than performing them:
- **M-1** — the DD13-derived matcher registers as intended.
- **M-2** — the evidence gate: which caller-identity fields this build supplies (including if
  the answer is "none").
- **M-3** — teardown confirmed: capture knob `false`, capture file absent.

If `f-` reports any of M-1..M-3 as unperformed, `g-` must not record them green. A
registration-dependent check run in the session that created the registration passes without
exercising anything — a false green on a security gate is worse than a missing one.

### Automation
`prove -r t/` run bare — `PERL5OPT=-CDSLA` is already in the settings env and an inline
assignment trips a permission check.

## Validation Criteria
- [ ] `prove -r t/` green.
- [ ] `t/pretooluse-bash-tool-check.t`, `t/tool-check.t`, `t/tool-check-seed.t` **unmodified**
      — verified by diff against the baseline commit, not by recollection.
- [ ] Every `kind` × disposition pair asserted (TC-8).
- [ ] TC-11 and TC-4 passing — the lockout and the label-forgery cases.
- [ ] TC-16 passing — `BEGIN{}` containment preserved across the `load`/`verdict` split.
- [ ] `cwf-manage validate` OK, with permissions clamped via `fix-security` on sight.
- [ ] M-1..M-3 performed in `f-` after its restart checkpoint, and their outcomes carried into
      `g-testing-exec.md` — recorded as unperformed if the restart did not happen.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk components? Yes — the live hook.
- [ ] **Independence**: separable? Sequential.

**Verdict**: unchanged — one task.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1..TC-26 and TC-S1..TC-S6 executed; results recorded in `g-testing-exec.md`. Full suite
green: 85 files, **1339 tests**. Four new test files.

**Three gaps in this plan were closed during `g` rather than carried**: TC-S3 (the shared
`load_layer` was asserted to drop checked-in `perl` rules, but `AgentScope` compiles on its
own path, so the assertion was made per plugin), NFR1 (an allow leaves no state behind),
and FR3's fail-closed error path end to end. The FR3 test is built so it cannot pass by
denying everything — the command is on the allowlist, so only the load error can produce
the deny, and a positive control repairs the layer and asserts the same call then allows.

## Lessons Learned
- **"The shared helper is tested" is not "every caller is tested".** TC-S3 existed and
  passed while one of the two plugins bypassed the code it covered. A per-plugin loop over
  the same assertion is cheap and removes the whole class.
- **A fail-closed test needs a positive control or it is vacuous.** A test that asserts
  "deny" passes just as well when everything denies. Pairing each fail-closed assertion
  with a repaired-state allow is the only way the result means what it says.
- The plan named FR3 and NFR1 as requirements and produced no case for either. Walking the
  requirement list against the test file — rather than trusting a pass count — is what
  found them, and belongs in the testing-plan procedure rather than in this file's
  hindsight.
