# Capture reviewer reports, not acknowledgements - Testing Execution
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.2
- **Review Anchor**: a9b8e2f5bf4555595f3a5f8afbe5b084f3ee1021
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready — **except TC-L1/TC-L2, which need a fresh session**
- [x] Execute test cases sequentially — Pass 2 runs every TC-HB, TC-2H and TC-R case
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

*(Everything from here to "## Pass 2 Results" is Pass 1, against the Branch-A plan. It is
retained as the audit trail. **Pass 2 is the live record.**)*

## What this phase could and could not execute

`e-testing-plan.md` already anticipated this: its Status line carries
**"Blockers: TC-1 and TC-3–TC-9 need the probe's candidate key names — placeholder until
`d-` Step 1 closes"**. `f-implementation-exec.md` records why Step 1b did not close in this
session — hook registrations load at session start, and `.claude/settings.json` is
sandbox-denied to this session's Bash tool — so that blocker stands unchanged and this phase
executes the probe-independent subset. Nothing is descoped; the bar is recorded as written
and scored against as written.

One thing this phase does that the plan did not ask for: it runs the **new** apparatus's own
tests, which did not exist when `e-` was written. They were added in `f-`'s round-2 fixes and
are recorded here rather than folded silently into a pre-existing TC number.

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Report preserved when the turn ends on an acknowledgement | Artefact holds report bytes | Artefact holds the acknowledgement | **RED (expected)** | `TC-SELECT-1`. Red banked verbatim in `f-`; now under `local $TODO` so the suite stays a gate. Runs every time; reports loudly if it ever unexpectedly passes. |
| TC-2 | Ack-only stop still writes `error` **and** still blocks with `$REEMIT_REASON` | Both halves | Both halves | **PASS** | Covered today by `TC-H2` (`:200-214`) and `TC-2` (`:317-343`). Not re-authored — the Task 162 recovery is intact and unmodified. |
| TC-3 | Two verdict-bearing candidates → precedence decides | — | — | **BLOCKED** | Needs the probe's key names. |
| TC-4 | Quoted-in-prose verdict block does not outrank the real report | — | — | **BLOCKED** | Same. |
| TC-5 | Known-excluded key not selected even when non-`error` | — | — | **BLOCKED** | Same. |
| TC-6 | Unlisted key carrying a real report is **not** selected | — | — | **BLOCKED** | Same. The closed-set case; the one that matters most. |
| TC-7 | Hashref / arrayref / `undef` / empty string skipped, never coerced | — | — | **BLOCKED** | Same. |
| TC-8 | All named keys absent → cause token + fallback, exit 0 | — | — | **BLOCKED** | Same. |
| TC-9 | TC-8 and TC-2 produce **different** cause records | — | — | **BLOCKED** | Same. |
| TC-10 | Newline-bearing candidate yields exactly one log line | — | — | **BLOCKED** | Same. See note below — the *analogous* property is now proven on the probe hook. |
| TC-11 | Forced internal failure warns before the fallback | — | — | **BLOCKED** | Same. See note below. |
| TC-12 | TC-M5 **amended**: no block on the monotonic refusal | — | — | **BLOCKED** | Amendment target is `:469-499`; it is correct against today's code and must not be amended until the selection step exists. |
| TC-13 | Payload-supplied path refused, not read | — | — | **N/A** | Branch B only; Branch A is the standing expectation. |
| TC-14 | Monotonic non-upgrade refusal | Refuse | Refuse | **PASS** | `TC-M1` (`:392-406`), `TC-M2` (`:408-420`). Run unchanged. |
| TC-15 | `foreign-run` straggler refusal | Refuse | Refuse | **PASS** | Run unchanged. |
| TC-16 | `missing:` behaviour, incl. "unreadable is `error`, never also `missing:`" | — | — | **PASS** | `t/security-review-classify.t`, run unchanged. |
| TC-17 | Per-cause diagnostic tokens, both log destinations | — | — | **PASS** | `TC-31a–e`, run unchanged. |
| TC-18 | `read_existing` three-way return | — | — | **PASS** | Run unchanged. |
| TC-19 | `review-report-preserve` byte-exactness, closed cause vocabulary | — | — | **PASS** | Run unchanged. Also exercised **live** this session — 5 of 5 reports preserved in `f-`'s round. |
| TC-20 | Live multi-reviewer round, all five terminal, `run-attribution: ok` | — | — | **BLOCKED** | Needs a fresh session for the probe. See the note below on why `f-`'s round does **not** discharge it. |
| TC-21 | Content predicate — artefact holds report bytes | — | — | **BLOCKED** | Same, and this is the one that actually tests the fix. |

**Added this task, not in `e-testing-plan.md`** — the probe apparatus's own coverage, written
in response to the changeset review:

| Test ID | Test Case | Status |
|---------|-----------|--------|
| TC-SPC-1 | Default off, both shapes (no block; explicit `false`) → no sink, silent, exit 0 | **PASS** |
| TC-SPC-2 | Armed → exactly one record, `0600`, nothing inside the repo tree, silent | **PASS** |
| TC-SPC-3 | Key shapes uncapped and complete **under truncation** | **PASS** |
| TC-SPC-4 | Types reported without coercion (`hash`/`array`/`bool`/`undef`/`scalar:N`) | **PASS** |
| TC-SPC-5 | Malformed stdin → `capture-error` record in the sink, exit 0, silent | **PASS** |
| TC-SPC-6 | The matcher names **exactly** the shipped reviewer agents | **PASS** |
| — | The sibling's knob does **not** arm this one | **PASS** (`t/tool-check-registration.t`) |

**TC-10 and TC-11's properties are proven, but on the wrong subject.** TC-SPC-2 pins
"exactly one record — a newline-bearing payload cannot forge a second", and TC-SPC-5 pins
"a failure is recorded, not swallowed". Those are the same two properties TC-10 and TC-11
ask for, asserted against `subagentstop-payload-capture` rather than
`subagentstop-changeset-review-capture`. They are recorded as **evidence that the pattern
holds**, not as a discharge of TC-10 or TC-11, which remain blocked. Reading them as a
discharge would be exactly the substitution `e-` § "The one property the unit suite cannot
reach" warns about.

### Non-Functional Tests

- **Performance (NFR1)** — not reachable. The lazy precedence walk does not exist yet, so
  there is nothing to measure. The probe hook's own cost is one extra per-stop fork, which
  mirrors the accepted sibling pattern.
- **Security (NFR4)** — **the strongest result of this phase, and it came from the review,
  not the suite.** The security lens found the first revision read `$TMPDIR` to derive its
  sink, breaching this task's own FR8 ("no `$TMPDIR` or other environment value may steer
  it", acceptance: *no new environment read appears in the changeset*). Fixed to an
  EUID-derived path, which also deleted a third copy of the derivation. The matcher was
  narrowed to the reviewer roster and the knob is committed `false`. TC-SPC-1 and the
  registration subtest are the standing assertions.
- **Usability (NFR2)** — the cause vocabulary is untouched and its tests run unchanged.
  `capture-error` is new, and it lands in the sink rather than on any stream, so the
  hook's silence invariant is intact (TC-SPC-5).
- **Reliability (NFR5)** — no path traps a subagent. Every probe-hook case asserts exit 0,
  including malformed stdin and an unarmed knob.

## Test Failures

**One, and it is the intended one.** `TC-SELECT-1`'s two assertions fail against HEAD:

```
not ok 147 - TC-SELECT-1: the acknowledgement was NOT captured # TODO blocked on Step 1b probe: $REPORT_KEY is a placeholder
not ok 148 - TC-SELECT-1: the REPORT bytes are at the artefact path # TODO ...
```

Reproduction: `prove -v t/subagentstop-changeset-review-capture.t`, grep `TC-SELECT-1`. The
third assertion in the same block — "something was captured (hook did not error out)" —
**passes**, which is what distinguishes "the acknowledgement was stored" from "the hook
died". No other failure anywhere in the suite.

## Suite result and assertion-count delta

**Deliberately not headed "Coverage Report"** (best-practice finding 3). What follows is a
suite result and a count of assertions, which is not a statement about which branches the
tests reach. Naming it coverage would invite a later reader to take 2315 as evidence of
reach; `Devel::Cover` would answer the real question but is non-core, which this project's
Perl constraint rules out, so the honest move is the label rather than the tool.

`prove -r t/` → **Files=115, Tests=2317, Result: PASS.** Up from Files=114, Tests=2285 at
the start of `f-`: one new file and thirty-two new assertions, all on the probe apparatus,
its registration gate and its matcher.

`cwf-manage validate` → **OK.**

**What is not covered, stated plainly** — two things, not one:

1. **The selection rule**, because it does not exist. Every green number above measures the
   apparatus built to answer a question, plus the regression surface that must survive the
   answer.
2. **The registration-to-fire link.** TC-SPC-1 to TC-SPC-5 all invoke the hook *directly*.
   Nothing in this phase proves that the harness, having merged the registration, actually
   delivers a SubagentStop event to it. Per the best-practice lens this matters more than it
   looks: a mis-registration is **silent**, and an empty sink is indistinguishable from
   "this build supplies no such key" — burnt on the fresh session that thirteen blocked
   cases are queued behind. **TC-SPC-6 was added in response**, pinning the hook's
   hand-written matcher alternation to exactly the ten reviewer agents under
   `.claude/agents/`, so a renamed or added reviewer fails the suite instead of silently
   dropping out. That closes the *matcher* half. The *delivery* half is only provable in
   the fresh session itself, and is recorded here as the first thing to confirm there.

**AC status, per requirement** (best-practice finding 2 — the previous wording named nine
of ten ACs and let AC4's omission read as a discharge):

- **AC4 — half-discharged, and not by this phase.** Its byte half was measured in
  `f-implementation-exec.md` (279 / 380 against 512). Its **turns** half is delegated by
  `d-implementation-plan.md` to AC5's live round, which is TC-20, which is **BLOCKED**. So
  AC4 is open.
- **AC1–AC3 and AC5–AC10** — untouched by this phase.

**And why `f-`'s live round does not discharge TC-20.** That round did produce five terminal
states with `run-attribution: ok` and 5-of-5 preservation — but `e-` § "The one property the
unit suite cannot reach" says in terms that those predicates are satisfiable by the bug,
because neither inspects what was written. TC-21's content predicate exists for exactly this,
and it is not met: three of the five reviewers returned acknowledgements, which is the
behaviour under repair, not evidence against it.

## Pass 2 Results — Branch C

### Suite

`prove -r t/` → **Files=116, Tests=2436, Result: PASS**, **no `$TODO`** (see below — that
claim was false when first written and is now true). Skips: the `git not available` guards,
plus TC-HB-14's new `permissions_enforced` gate, which skips only where permission bits are
not enforced (not here).

- `t/pretooluse-changeset-review-capture.t` — **97 assertions**, all green.
- `t/subagentstop-changeset-review-capture.t` — **166 assertions** (was 148), all green.

**The Pass-1 figure in this file disagrees with itself and I cannot settle it.**
§ "Suite result and assertion-count delta" records Pass 1 as `Tests=2317` with "thirty-two
new assertions"; § "Actual Results" records `2315` and "30 assertions". One is wrong, both
were written in the same pass, and the run they describe cannot be re-taken. **Recorded as
a discrepancy rather than resolved by picking one** — the section that carries them renamed
itself away from "Coverage Report" precisely so a count could not be mistaken for evidence,
and quietly harmonising two numbers would be the same error in the other direction.
The figures either side of it are first-hand from this pass: 2285 pre-task, **2436** now.

### Functional — the hand-back hook (TC-HB)

| Case | Subject | Result |
|---|---|---|
| TC-HB-1 | red first, then the artefact exists | **PASS** (red recorded verbatim in `f-`) |
| TC-HB-2 | byte-exact capture of `tool_input.message` | **PASS** |
| TC-HB-3 | `handback-no-tool-input` | **PASS** |
| TC-HB-4 / 4b | same token for an arrayref **and** a plain scalar — the `ref $ti eq 'HASH'` guard, no die inside the eval | **PASS** |
| TC-HB-5 | `handback-no-message` | **PASS** |
| TC-HB-6 | `handback-message-not-text`; artefact never holds `HASH(0x…)` | **PASS** |
| TC-HB-7 | `handback-message-empty`, asserted **distinct** from TC-HB-5's token | **PASS** |
| TC-HB-8 | `handback-no-agent-id` | **PASS** |
| TC-HB-9 | roster gate — no write, and **asserted silence** | **PASS** |
| **TC-HB-9b** | **NEW** — a non-reviewer that *also* trips a field guard | **PASS** |
| TC-HB-10 | stdout empty + exit 0, table-driven over every path | **PASS** |
| TC-HB-11 | diagnostic interpolation — exactly one line, message never interpolated | **PASS** |
| TC-HB-12 | monotonic non-upgrade — first artefact unchanged | **PASS** |
| TC-HB-12b | the upgrade that must still work | **PASS** |
| TC-HB-13 | `foreign-run` refusal through the new front door | **PASS** |
| TC-HB-14 | fail-open is not fail-silent (unwritable leaf) | **PASS** |
| TC-HB-15 | registration directives, `0500` manifest entry, `.pm` with **no** `permissions` key | **PASS** |
| **TC-HB-16** | **NEW** — `handback-empty-stdin`, `handback-payload-not-object`, `handback-internal-error` | **PASS** |

**TC-HB-9b and TC-HB-16 are new to this pass**, added in response to the changeset review
rather than planned in `e-`. Both exist because a case that *was* planned could not fail:
TC-HB-9's fixture passed a well-formed `message`, so every field guard succeeded and only
the happy path ever reached the roster gate — which is why it stayed green over a hook that
logged five diagnostics *before* that gate. Recorded here rather than folded into TC-HB-9,
so the blind spot is visible and not merely patched.

**TC-HB-13 needed a fixture correction, recorded because it passed for the wrong reason at
first.** Its foreign run id was `a-different-run-entirely`, which the ledger reader rejects
as malformed — so the case took the fail-open `unledgered` branch and captured, rather than
exercising the refusal. A well-formed-but-different run id fixes it. A malformed fixture in
a refusal test is the same class of mistake as TC-HB-9's.

### Functional — the two-hook turn (TC-2H)

| Case | Subject | Result |
|---|---|---|
| TC-2H-1 | verdict present → no block; the `ack_reason` arm is unreachable on the primary path | **PASS** |
| TC-2H-2 | verdict absent → **`$REEMIT_REASON` never fires** — the loss, pinned | **PASS** |
| TC-2H-3 | fallback path — both block arms reachable, and only here | **PASS** |
| TC-2H-4 | hooks exclusive on the **initial** write | **PASS** (claim narrowed, see below) |
| TC-2H-5 | matcher-miss detectability — `handback-capture-missing` | **PASS** |
| **TC-2H-6** | **NEW** — the cross-hook **upgrade** lands and is *not* a matcher miss | **PASS** |

**TC-2H-4's claim was wrong and is narrowed.** It asserted "exactly one write per reviewer
per round across both hooks". The monotonic gate admits an initial write *plus* one
`error`→verdict upgrade, so the bound is **two** — and the case could not have caught its
own error, because its fixture writes a verdict-bearing report first, making every later
writer a non-upgrade by construction. `TC-HB-12b`, in the sibling file, already demonstrated
two writes in a round. **TC-2H-6 is the missing case**: the second write performed by the
*other* hook. `d-` Step 4 and both hook headers carried the same over-strong claim and are
corrected; `CWF::ReviewCapture`'s header now owns the derivation and the others point at it.

### Regression — run unchanged (TC-R)

| Case | Subject | Result |
|---|---|---|
| TC-R-1 | monotonic non-upgrade refusal | **PASS**, unchanged |
| TC-R-2 | `foreign-run` straggler refusal | **PASS**, unchanged |
| TC-R-3 | `missing:` behaviour, incl. "unreadable is `error`, never also `missing:`" | **PASS**, unchanged |
| TC-R-4 | per-cause tokens and both log destinations (TC-31a–e) | **PASS**; **TC-30a/b amended** |
| TC-R-5 | `read_existing`'s three-way return | **PASS**, unchanged |
| TC-R-6 | `review-report-preserve` byte-exactness and cause vocabulary | **PASS**, unchanged |
| TC-R-7 | suite green **across** the extraction, as two runs | **PASS** — 2390 before, 2438 after |

**The ten cases `e-` § Regression predicted would stay green did**: TC-H1, TC-H2, TC-H2b,
TC-H3, TC-H7, TC-1, TC-2, TC-3, TC-M4, TC-M5 — run, unamended, all green. Decision (a) is
vindicated on this point: under option (b) every one would have gone red.

**TC-30a/b were amended, against TC-R-4's "run unchanged".** TC-30a asserted "a
newline-laden `agent_id` adds at most ONE log line" — a **proxy** for "no line was forged".
The new matcher-miss detector makes that path legitimately add two lines, so the proxy broke
while the property held. Both cases now assert the property directly (no added line carries
the injected content) with the count bound kept at its legitimate maximum. Stronger than
what it replaces: the old bound never said the one line was clean.

### System / Acceptance (TC-L) — EXECUTED IN PASS 3, AND THE FIX WORKS

**Pass 3 ran in a fresh session with the hand-back hook registered** (`d2839269`). This is
the measurement the whole task was gated on. The capture log is the evidence, four lines,
in order:

```
capture: …/best-practice-review-output-testing-exec.out predates this review run — OVERWRITING a previous round's report for best-practice
capture refused: …/best-practice-review-output-testing-exec.out already holds 'findings', incoming 'error' is not an upgrade for best-practice
capture: …/security-review-output-testing-exec.out predates this review run — OVERWRITING a previous round's report for security
capture refused: …/security-review-output-testing-exec.out already holds 'findings', incoming 'error' is not an upgrade for security
```

Read it in order: **the hand-back hook wrote first**, putting a `findings`-classified report
in each slot; **the stop hook tried second and was refused**, because what it carries —
`last_assistant_message` — classified `error`. That second line is the defect, caught in
the act and failing to do any damage. Under the pre-Task-279 code that `error`-classifying
message was the *only* capture, and it was what landed on disk.

**`handback-capture-missing` does not appear in this round.** All eight occurrences in the
log are at lines 7397–7429, from the previous session's rounds before the registration
landed; Pass 3's lines are 7437–7440 and carry none. That is the proof the stop hook did
**not** create either artefact — the detector is gated on a `create`, so it would have
fired if it had.

| Case | Result |
|---|---|
| **TC-L1** (liveness) | **MET.** Both reviewers terminal (`findings` / `findings`), `run-attribution: ok`, `changeset-context: present`, **zero** `missing:` lines, no re-run needed. Two lenses, not five — this phase's MAP is two by design (`%PHASE_LENS_OVERRIDE`), so that is the correct denominator, not a shortfall |
| **TC-L2** (the content predicate) | **MET, and more strongly than asked.** The bar was "at least one reviewer that ended its turn on an acknowledgement". **Both** reviewers' `last_assistant_message` classified `error`, and **both** artefacts hold the full report — 10306 and 9016 bytes |
| **TC-L3** (AC4) | Turn clause met; byte clause **N/A**, no `tool_input` rewrite attempted (Step 0c not taken) |

**TC-2H-1 and TC-2H-2 are confirmed in production**, not just in fixtures: write first,
refuse second, no block, and the refusal reason is exactly the non-upgrade the unit cases
predicted.

**Success criterion 1 is CLOSED.**

*(The "predates this review run — OVERWRITING" half is the Task 277 stale-overwrite path
working as designed: the slot held Pass 2's artefact, which had already been preserved.)*

### The TC-L record this replaces — why it said NOT EXECUTED

- **TC-L1 (liveness)** — **BLOCKED.** Needs `.claude/settings.json` to carry the
  `SubagentHandback` registration and a **fresh session** (registrations load at session
  start). Both are owner actions; `f-` § "Owner actions owed" holds the verified command.
- **TC-L2 (the content predicate)** — **BLOCKED**, same cause. **This is the one test that
  can close success criterion 1**, and it is the one this phase cannot run.
- **TC-L3 (AC4)** — **turn clause met, byte clause N/A.** The measured ~47 KB/round baseline
  is cited rather than re-taken; no `tool_input` rewrite landed, because `d-` Step 0c's
  observation 4 was not taken. Per `e-` TC-L3 this is recorded as *not applicable*, **not**
  as a red — scoring an unattempted reduction as a failure would be scoring the wrong thing.

**This phase's round does not discharge TC-L1 or TC-L2, and it is worth being exact about
why.** The round below preserved 5 of 5 with `run-attribution: ok`, and every preserved
artefact held the reviewer's **report** rather than its acknowledgement — which is the TC-L2
predicate, met. But **the hand-back hook was unregistered throughout**, so that outcome came
from the *old* SubagentStop path working (report at the first stop → block → acknowledgement
at the second → refused as a non-upgrade). It is evidence the defect is **intermittent**,
which is worth recording, and it is evidence about **nothing this task built**.

### Acceptance criteria

| AC | State |
|---|---|
| AC2 | **Met, as re-expressed.** The red was an absent-file red — nothing registered to handle a `SubagentHandback` payload. `e-` § "AC2's red is an absent-file red" records the re-expression; AC2 carries no licence for it, so it is stated rather than assumed |
| AC4 | **Turn clause met; byte clause N/A** (TC-L3) |
| AC5 | **Met in Pass 3**: TC-L1/TC-L2 |
| AC7 | **Met** — FR7's bound re-derived and asserted (TC-2H-4, TC-2H-6) |
| AC9 | **Met** — rooted registration (`t/validate-hooks.t`), manifest entries, ten doc homes |
| AC10 | **Met** — TC-R-6; the preserved-report properties are unchanged by the writer moving |
| AC11 | **Met** — `prove -r t/` PASS, `cwf-manage validate` OK |
| Criterion 1 | **Met in Pass 3**: TC-L2 |

## Review rounds — Pass 3's states are the record

*Three rounds ran in this phase. Pass 1 is at `a9b8e2f5bf45-1789937589`, Pass 2 at
`a9b8e2f5bf45-1790084528`, both summarised as prose below each section. The **Review
Anchor** in the header still reads `a9b8e2f5…`: `cwf-checkpoint-commit` left it, correctly,
because this file already carried one — so every round is anchored where Pass 1 left it and
is correspondingly wide (54 files, 6849 lines in Pass 3).*

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/testing-exec/a9b8e2f5bf45-1790089388/security.md`
Summary: a new test's subprocess driver uses single-argument exec, which Perl hands to /bin/sh whenever the interpolated hook path carries a metacharacter, while the comment beside it claims the shell was removed; a sibling driver is edited to take a second interpolated path through a backticked shell string

**Both applied, and finding 1 is worse than the report states — I measured it.**

1. **`exec($hook)` is the one-argument form and reaches `/bin/sh`.** My driver's comment
   said "a fork with chdir and a list-form exec removes the shell entirely". It did not:
   a single string is handed to `/bin/sh` the moment it carries a metacharacter. **Verified
   independently rather than taken on trust** — a hook at
   `<tmp>/a;echo PWNED >…/pwned;b/hook`:

   ```
   one_arg: exit=127 stderr='sh: 1: …/a: not found' / 'sh: 1: b/hook: not found'
   two_arg: exit=0   stdout='RAN_DIRECTLY'
   pwned file created: YES — a shell ran
   ```

   So it is not merely word-splitting: the shell **executed the injected command**. A
   checkout path containing `;` would have been arbitrary command execution from a path
   name. Fixed to `exec {$hook} $hook` in both drivers, with the reasoning written where
   the next reader will copy it.

2. **The twin driver was left backticked while gaining a caller.** `run_hook_at` in
   `t/subagentstop-changeset-review-capture.t` kept
   `` `cd '$cwd' && '$hook' < '$path' 2>'$epath'` `` and Pass 2 *widened* it to take `$hook`
   as a fifth interpolation — in the same changeset that documents the form as unsafe two
   files away, and with `run_handback` feeding the new hook through it. Converted to the
   same shell-free driver. **This is a correction to Pass 2's own record**, which claimed
   the driver was "a fork + `chdir` + list-form `exec` with **no shell at all**": true of
   one file, false of its twin, and false in a second way about the `exec` form itself.

3. **Recorded, not actioned — the `permissions.allow` twin.** `.claude/settings.json` gains
   `Bash(.cwf/scripts/hooks/pretooluse-changeset-review-capture)`, which pre-authorises
   direct invocation of a path that *writes the evidence the closure gate reads*. The lens
   is explicit that this is the standing convention (`cwf-claude-settings-merge:243` emits a
   twin for every hook, and the stop hook's has been allowlisted since Task 239) and that
   this change adds an instance rather than a class. **Its follow-up question is a good
   one and is not mine to settle here**: whether evidence-writing hooks should get a twin at
   all, given the repo's own contrary reasoning about `cwf-record-code-review-disposition`
   (only `--halt` allowlisted). Owner decision.

### Pass 2, superseded

*Prose, deliberately: a second `**State**:` line inside this section makes the round
undecidable to `CWF::TaskState` and `cwf-checkpoint-commit` refuses to close on it — found
by that refusal in Pass 2, which is the gate working.*

Pass 2's security round was **findings**, at
`changeset-reviews/testing-exec/a9b8e2f5bf45-1790084528/security.md`.

1. **Shell strings from interpolated paths.** `run_hook` and the fixture's `git init` both
   forced a shell via `cd`, with four interpolated `File::Temp` paths. Safe today, but
   single quotes are not an escaping mechanism and `File::Temp` honours `$TMPDIR`. The
   driver became a fork + `chdir` + `exec` — **incompletely, as Pass 3 finding 1 shows** —
   and `git init` is `system('git','-C',$repo,'init','-q')`. The child uses
   `POSIX::_exit`, never `exit()`
   — an `exit()` there runs inherited `END` blocks and `File::Temp`'s cleanup would rmtree
   the parent's tempdirs.
2. **`handback-internal-error` claimed to carry no payload bytes — false, and measured.**
   JSON::PP quotes the offending input in a decode error, so `$@` is untrusted text. The
   comment now says so, names the whitespace collapse as the actual line-forging control,
   and a 200-character cap is added to match the sibling recorder's house rule. The two were
   asserting opposite facts about the same thing.
3. **"Nothing logged before the roster check" is true of five paths, not eight.** Three
   causes I added this session — `handback-empty-stdin`, `handback-payload-not-object`,
   `handback-internal-error` — necessarily precede the gate, because on those paths there is
   no decoded payload to take an `agent_type` from. The claim is narrowed in **all three
   homes** to "every path where `agent_type` is obtainable", with the exception and its cost
   stated rather than left to be rediscovered. The three diagnostics are **kept**: a silent
   decode failure would otherwise be misdiagnosed as `handback-capture-missing`.
   *This is the second round running in which an absolute invariant I wrote turned out to
   have exceptions the prose denied.*

### Pass 1, superseded

*Recorded as prose, deliberately: a second `**State**:` line inside this section makes the
round undecidable to `CWF::TaskState` and `cwf-checkpoint-commit` refuses to close on it.
Found by that refusal, which is the gate working.*

Pass 1's security round was **findings**, at
`changeset-reviews/testing-exec/a9b8e2f5bf45-1789937589/security.md` — five findings-bearing
exec lens verdicts crossed into this phase with no Summary line, so the previous round's
security findings arrived as bare paths and a later reviewer inherited none of them.

**Applied.** The plan-phase writer emits `Summary:` (parsed at
`security-review-changeset:1294`) and the exec-phase path does not, so `f-`'s five lenses
reached this phase as bare paths. `Summary:` lines were added. The underlying gap is in the
**writer**, so it is recorded in `BACKLOG.md` as *"Exec-phase review sections omit the
Summary line, so findings do not cross the phase boundary"* rather than absorbed here.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/changeset-reviews/testing-exec/a9b8e2f5bf45-1790089388/best-practice.md`
Summary: the shell-quoted subprocess driver survives in the sibling test and now drives the new hook, a chmod-denial case skips the existing permissions-enforced precondition guard, and an mtime-equality check cannot fail

**Note the state: `findings`, not `error`.** Pass 1 and Pass 2 both classified this lens
`error` because the defect stored its acknowledgement; Pass 3 stored its report. Same
reviewer, same phase, and the difference is the fix.

**Four applied, one recorded.**

1. **The uncorrected twin driver** — converged with the security lens's finding 2; see that
   section. Both lenses found it independently, and both noted that this file's own record
   claimed the correction was complete.

2. **`TC-HB-14` asserted a chmod denial without the precondition guard.** Under root,
   `CAP_DAC_OVERRIDE`, or a filesystem that does not enforce permission bits, the hook
   writes happily and the case goes red **for the environment rather than a defect**.
   `CWFTest::Fixtures::permissions_enforced` exists for exactly this and three other test
   files already gate on it — and I had imported `mode_guard` from that very module while
   walking past it. Now a `SKIP:` block gated on the precondition.

3. **`TC-2H-4`'s mtime assertion could not fail.** `stat` returns whole-second mtime and all
   four invocations land in the same second, so a file that *was* rewritten would show an
   identical mtime and the assertion would pass. Replaced with an **inode** comparison —
   `atomic_write_text` renames a fresh temp file into place, so any real write changes it.
   **This is the third unfalsifiable assertion in this phase's own work** (after TC-HB-7's
   two literals and TC-2H-4's original one-write claim), and the pattern is now recorded in
   Lessons Learned rather than fixed three times in silence.

4. **Bare `or die $!` in new fixtures** — four sites now name the operation and the path,
   per `io.md` 129. A setup helper that opens two different paths and dies with
   `No such file or directory` makes the reader guess which.

5. **Recorded, not actioned — `TC-SPC-6` derives its roster from a filename regex.** The
   lens explicitly does not raise it as a divergence: the case is a *drift detector* and
   naming-coupling is a defensible shape for one. Noted so the coupling is deliberate.

**Still not applied, and unchanged from Pass 2**: moving `scratch_tree` / `plant_ledger` /
`marker_body` into `t/lib/CWFTest/Fixtures.pm`. The lens is right that these *are* the
run-attribution apparatus and that divergence would silently weaken the straggler cases.
It remains a cross-file refactor of two mature test files that wants its own red/green,
and it is **recorded as owed** rather than done half-way at the end of a phase.

### Pass 2, superseded

*Prose, for the same reason as the security section above.*

Pass 2's best-practice round was **error**, at
`changeset-reviews/testing-exec/a9b8e2f5bf45-1790084528/best-practice.md`.

**`error` was the honest state, and it was THIS TASK'S DEFECT, caught live for the second
time in this phase.** The preserved artefact is **406 bytes** whose entire body is
`Report delivered.` — no `cwf-review` block, so `security-review-classify` correctly
returned `error`. The reviewer's **full ~10 KB report arrived through the hand-back
channel** and is what the eight findings below are taken from. Both halves observable at
once, again. By contrast the security lens's artefact is **9258 bytes** — its real report —
because its turn ended differently. **This is the sharpest evidence the task has**: two
reviewers, one round, one capture path, and the outcome decided by which message each
happened to end its turn on. It is recorded, **not repaired** — hand-copying a report into
the run directory carries no run attribution and stays refused.

**Applied — six of eight.**

1. **A test whose assertion could not fail.** TC-HB-7's second block was
   `isnt('handback-message-empty', 'handback-no-message', …)` — two string literals written
   in the test file. It passed if the hook emitted the same token for both, or neither, or
   was deleted. **It now drives the hook** and compares the two real stderr outputs. An
   assertion that cannot fail is measuring its own source, and it inflated the count I then
   reported as evidence.
2. **TC-SELECT-1 deleted, and my "no `$TODO`" claim was false when I wrote it.** The case was
   left running under `$TODO` while the comment beside it said its assertions "can never
   pass" — and § Suite asserted the suite carried no `$TODO`. Both could not be true.
   `$TODO` means *expected to fail for now*, not *permanently unsatisfiable*. The case is
   **deleted**; TC-HB-2 replaces it at the path that actually carries the report.
3. **Fixture duplication — partly applied.** The third copy of the subprocess driver is
   gone: `run_hook_at($hook, …)` is now parameterised and `run_handback` is a two-line
   wrapper over it. **Not applied**: moving `scratch_tree`/`plant_ledger`/`marker_body` into
   `t/lib/CWFTest/Fixtures.pm`. The lens is right that the run-marker and ledger fixtures
   *are* the run-attribution apparatus and that divergence would silently weaken the
   straggler cases — but that is a cross-file refactor of two mature test files during a
   testing phase, and it is the kind of change that wants its own red/green. **Recorded as
   owed**, with the carve-out reasoning, rather than done half-way here.
4. **`payload()`'s unused escape hatch.** The documented `tool_input => undef` path had no
   caller while six cause cases hand-built their JSON. The dead branch is gone and the cause
   cases go through `payload()` / a small `payload_without()`.
5. **`mode_guard` instead of an inline `chmod` pair.** TC-HB-14 chmod'd a directory and
   restored inline — unrestorable if anything between dies, and `File::Temp` cannot clean a
   directory it cannot enter, so the tempdir survives and poisons later runs. The project's
   own guard already existed and is now used.
6. **Dead setup in TC-HB-10** — an outer tree and ledger built, then discarded by a loop that
   makes its own. Removed.
7. **The Pass-1 count disagrees with itself** (2315 vs 2317). **Recorded, not resolved** —
   see § Suite. The run cannot be re-taken and harmonising the numbers by choosing one would
   be a worse error than leaving the disagreement visible.
8. **SKILL.md Undelegated Detail — applied.** My own edit had pushed the hook name, the
   event and the payload field into two always-loaded skill bodies. Both now say the
   artefact appears and point at `stop-hooks-framework.md` for the mechanism.

### Pass 1, superseded

*Prose, for the same reason as the security section above.*

Pass 1's best-practice round was **error**, at
`changeset-reviews/testing-exec/a9b8e2f5bf45-1789937589/best-practice.md` — the captured
artefact was a 229-byte acknowledgement carrying no `cwf-review` block, because this task's
own defect stored the reviewer's post-hand-back summary instead of its report.

**`error` was the honest state then too, and the cause was the same — measured instance #8.**
The capture hook stored a 229-byte line ("Report delivered: `state: findings` — three
findings…") in place of the report, so `security-review-classify` found no `cwf-review`
block and correctly returned `error`. **The report itself was not lost to this session**: it
arrived in full through the subagent hand-back channel, which is precisely the divergence
`a-task-plan.md` names — the hand-back carried the report while `last_assistant_message` held
a later, shorter message.

That makes this the **most direct evidence the task has yet gathered**, because both halves
are observable at once: the full report and the 229 bytes that replaced it on disk. It is
recorded here as evidence, not repaired — hand-copying a report into the run directory is
refused, since a hand-placed file carries no run attribution and would be indistinguishable
from a forgery. The preserved artefact holds the 229 bytes and says so.

The three findings were dispositioned from the hand-back text, with that provenance stated:

1. **The matcher is a hand-copied literal no test pins to the shipped roster** — **applied**,
   `TC-SPC-6`. The reviewer's framing is what makes it urgent rather than tidy: a
   mis-registration is silent, and the empty sink it produces is indistinguishable from the
   probe's own negative answer, on the one scarce fresh session.
2. **AC4's status is never stated, and the omission reads as a discharge** — **applied**; the
   AC accounting above now names AC4 first and says it is open.
3. **"Coverage Report" reports volume, not coverage** — **applied**; section renamed, with
   the reason stated rather than the label quietly swapped. Its own note that `Devel::Cover`
   does not transfer (non-core) is correct and is why no tool change follows.

## Status
**Status**: Finished
**Next Action**: `/cwf-retrospective 279` — and `CHANGELOG.md` needs rewriting from scratch, not amending (see below)
**Blockers**: None. TC-L1 and TC-L2 ran in Pass 3 and both passed; success criterion 1 is closed.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**The fix is proven in production, not just in fixtures.** Pass 3 ran in a fresh session
with the hand-back hook registered, and the capture log shows the hand-back hook writing
each reviewer's report first and the stop hook being refused second, its
`last_assistant_message` classifying `error`. No `handback-capture-missing` line. Both
artefacts hold full reports — 10306 and 9016 bytes. **TC-L1 and TC-L2 met, success
criterion 1 closed.**

**Every unit and regression case is green.** `prove -r t/` PASS at Files=116, Tests=2436;
`cwf-manage validate` OK. TC-HB-1…16, TC-2H-1…6 and TC-R-1…7 all pass, with the ten
regression cases `e-` predicted would stay green under decision (a) run unamended.

**The strongest evidence for the fix, and for the review process, is the same data.** The
best-practice lens classified **`error` in Pass 1 and Pass 2** — its acknowledgement stored
in place of its report, 229 bytes then 406 bytes — and **`findings` in Pass 3**. Same
reviewer, same phase, same changeset window; the only variable is whether the hand-back hook
was registered. Pass 2 is the sharpest single frame: the best-practice artefact read
`Report delivered.` while the *same round's* security artefact held its full 9258-byte
report, the outcome decided by nothing but which message each reviewer happened to end on.

**All three review rounds found a defect in what this phase itself had just produced**, and
none of them was caught by the cases meant to cover it:

- Pass 2: a test comparing two string literals, and an invariant asserted absolutely in
  three files that held on five paths out of eight.
- Pass 3: `exec($hook)` — the one-argument form, which I had commented as shell-free.
  **Measured**: with a `;` in the path it did not merely word-split, it *executed the
  injected command*. Beside it, the twin driver left backticked while gaining a caller,
  under a record in this file claiming the correction was complete.

## Lessons Learned

*Pass 3:*

**A comment asserting a safety property is a claim, and claims get checked.** "A fork with
chdir and a list-form exec removes the shell entirely" was written above a one-argument
`exec`. The comment was the reason the next reader would have copied the driver. Both lenses
found it; one verified by execution. **Write the mechanism, then test the mechanism** — and
when the mechanism is "no shell", the test is a path with a metacharacter in it.

**Fixing one of two copies and recording it as fixed is worse than fixing neither.** The
phase record said the driver was now shell-free. It was, in one file. The twin not only
survived but was *widened* in the same change — and the record made it less likely anyone
would look.

**Three unfalsifiable assertions in one phase is a pattern, not three slips.** Two literals
compared to each other; a write-count bound whose fixture made a second write impossible;
an mtime equality where every write lands in the same second. Each time the assertion
restated the fixture instead of interrogating the code. The check is cheap: *what would have
to change for this line to go red?* If the answer is "nothing reachable", it is decoration.

**A precondition is not a given.** TC-HB-14 asserted that a `chmod 0500` denies a write —
true here, false under root or a non-enforcing filesystem, and the project had already
written `permissions_enforced` for exactly that. I imported `mode_guard` from that module
and walked past it.

---
*Pass 2:*

**An assertion between two literals is not a test.** TC-HB-7 compared
`'handback-message-empty'` with `'handback-no-message'` — both written in the test file. It
would have passed over a deleted hook. It also inflated the assertion count I then reported
as evidence of coverage, which is the second time in this task a count has been mistaken for
reach.

**`$TODO` is "expected to fail for now", not "can never pass".** TC-SELECT-1 was kept under
`$TODO` beside a comment saying its assertions were permanently unsatisfiable — a case with
no state in which it informs anyone — while this file claimed the suite carried no `$TODO`.
Deleted.

**A fixture can make an over-strong claim unfalsifiable** (also in `f-`): TC-2H-4 asserted a
bound of one write, with a fixture that made any second write a non-upgrade by construction.

**The same invariant, asserted absolutely in three files, was wrong in both rounds.** First
the roster gate ran after five diagnostics; then, after the fix, three more diagnostics
necessarily precede it and the prose still said "nothing". Writing an invariant in more
places does not enforce it — and the lens that caught it both times did so by *running the
hook*, not by reading it.

---
*Pass 1:*

**This phase caught the defect the task exists to fix, live.** Measured instance #8: the
best-practice reviewer's full report arrived via the hand-back channel while a 229-byte
acknowledgement landed on disk in its place — both halves observable in the same stop.
It cost nothing because the task uses the subsystem it is repairing. Where a task's
subject is the workflow itself, the workflow is a live test bench.

**The recovery stayed refused.** Hand-copying the report into the run directory carries
no run attribution, so the `error` classification is recorded as-is rather than papered
over.

**~~`local $TODO` over a disabled test.~~ WITHDRAWN in Pass 2.** This said `TC-SELECT-1`
was "the right shape for a test blocked on evidence rather than on effort". The evidence
then arrived and showed the case could never pass — it named a payload key that does not
exist — at which point `$TODO` was hiding a case that could not inform anyone. The lesson
survives only in its narrow form: `$TODO` is right for *not yet*, never for *never*.

**The registration-to-fire link is the one thing the unit suite cannot reach.** TC-SPC-6
pins the matcher to the shipped roster and closes the *matcher* half; the *delivery* half
is only provable in the fresh session, and an empty sink there is ambiguous between "no
such key" and "never delivered". Confirm delivery before reading anything from the sink.

**Name a section for what it reports.** "Coverage Report" over a test count invites a
later reader to take 2317 as evidence of reach.
