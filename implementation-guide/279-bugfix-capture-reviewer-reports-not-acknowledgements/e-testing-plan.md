# Capture reviewer reports, not acknowledgements - Testing Plan
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Capture reviewer reports, not acknowledgements.

## Test Strategy

**This file is rewritten for Branch C** (`c-design-plan.md` D11: capture at `SubagentHandback`
via a `PreToolUse` hook). The superseded version planned against Branch A's
payload-key-selection rule and carried thirteen cases blocked behind a probe that has since
fired. Branch B (bounded transcript read) was **rejected**, so the cases that were conditional
on it are marked N/A rather than deleted — `c-` D5 retains B as the argued fallback, and if it
is ever taken those are the cases it owes.

### The one property the unit suite cannot reach

Every case below except the TC-L series drives a hook with a **synthetic payload**. That proves
the selection and guard logic and nothing about whether the real harness supplies the key the
logic reads. The failure this task exists to fix is precisely a divergence between what the
payload was *assumed* to carry and what it *does* carry — so a green unit suite is necessary
and not sufficient.

This is why TC-L2 carries a **content predicate**. Carried forward verbatim from the superseded
plan because Branch C does not retire it: *a live round reporting five terminal reviewers and
`run-attribution: ok` is not sufficient, because neither predicate inspects what was written.*
A matcher that does not mean what was assumed leaves the SubagentStop path capturing
acknowledgements and still reports green. This task has now produced **three** rounds that met
those predicates while losing the reports.

### Case-id namespace — deliberate, not cosmetic

`t/subagentstop-changeset-review-capture.t` already owns `TC-1`…`TC-43`, `TC-H*`, `TC-M*`,
`TC-P*`. The superseded plan numbered its new cases `TC-1`…`TC-21` **into that collision**,
which is why `f-`/`g-` silently renamed them (`TC-SELECT-1`, `TC-SPC-1…6`) and why the plan and
the suite could not be reconciled by grep. New cases here take distinct prefixes:

| Prefix | Subject | Home |
|---|---|---|
| `TC-HB-*` | the new PreToolUse hand-back hook, in isolation | `t/pretooluse-changeset-review-capture.t` (new) |
| `TC-2H-*` | what the two hooks do on the **same turn** | `t/subagentstop-changeset-review-capture.t` |
| `TC-R-*` | regression — run unchanged, not re-authored | existing files |
| `TC-L-*` | live round, manual | recorded in `g-` |

### Test Levels
- **Unit — new hook**: `t/pretooluse-changeset-review-capture.t`, driving the real hook as a
  subprocess with a synthetic `SubagentHandback` `PreToolUse` payload on stdin. Reuses the
  existing harness from the SubagentStop test: `isolated_repo`, `run_hook`, `payload`,
  `scratch_tree`, `marker_body`, `plant_ledger`. `scratch_tree`/`isolated_repo` localise
  `$CWF::Common::SCRATCH_BASE`; **no test writes into the live scratch dir** (Task 272
  destroyed five real reports that way).
- **Unit — module**: **no new file, and the scope decision does not change that.** `d-` has
  since taken scope **(ii)** — `CWF::ReviewCapture` receives the whole block (`capture_report`,
  `diag`, `warn_nonwrite`, `belongs_to_run`, `read_existing`), with `ack_reason` staying in the
  stop hook. An earlier draft of this bullet made a module test *conditional* on (ii); that
  conditional is **withdrawn as a non-sequitur**. The extraction is behaviour-preserving with
  bodies unchanged, both callers are exercised end-to-end as processes, and `d-` Step 2's check
  is "the existing suite green before and after the move" (TC-R-7). A third assertion site adds
  localisation — a break points at the gate rather than at "some case in one of two files" — at
  the cost of a place to drift. **Not worth it at two callers.** Add one when a third caller
  appears or when the monotonic gate's upgrade rule itself changes; neither is in this task.
- **Integration** — the hook's output as the two consumers see it: `security-review-classify`
  tokens and `review-report-preserve`'s byte-exact copy. Unchanged by design
  (`c-design-plan.md` D2), so these are regression runs, not new tests.
- **System / acceptance** — a real multi-reviewer round in a fresh session (TC-L series).

### Test Coverage Targets
- **Every guard on the new hook's input**: each of the five named cause tokens fires on its own
  input and on no other's, and none of them writes.
- **stdout empty on every path, unconditionally.** This is the security target, not a tidiness
  one: `PreToolUse` stdout carries `hookSpecificOutput.permissionDecision`, so anything
  JSON-shaped on it converts an observe-only hook into a tool gate.
- **The two-hook turn**: what the SubagentStop hook does once the PreToolUse hook has already
  written. This is where decision (a) — keep the block branch — is actually tested, and where
  it turns out to mean less than it reads like (TC-2H-2).
- **Regression**: the three properties `c-design-plan.md` D3 preserves by not editing
  (attribution, absence-detectability, monotonicity) keep their existing tests **passing
  unchanged** — run, not re-authored.
- **Red-first**: TC-HB-1 must fail before any production line lands (`f-` records the red
  output verbatim), with the caveat AC2 owes below.

### AC2's red is an absent-file red — recorded, not glossed

`d-` Step 1 makes the red run a `SubagentHandback` payload against a tree where **nothing is
registered to handle it**. That red is "no such hook", which is the harness-error class the
superseded Step 0 explicitly excluded as proving nothing about the defect. It is the right red
under Branch C — the defect is that the report is never seen at all — but **AC2's wording
carries no re-expression licence** (AC5 has one; AC2 does not). The substitution is therefore
recorded here against AC2 explicitly:

> **AC2 re-expressed**: "the report-vs-final-message test is red before the fix" becomes "the
> hand-back capture test is red before the fix, because the hand-back is not observed at all".
> The property under test is unchanged; the mechanism whose absence makes it red is not.

TC-2H-3 is what preserves the original AC2 shape: with the PreToolUse path disabled, the
SubagentStop hook still demonstrably captures the acknowledgement. That is the defect, still
reproducible, still asserted.

## Test Cases

### Functional — the new hand-back hook (TC-HB)

- **TC-HB-1 (AC2, RED FIRST)**: a `SubagentHandback` `PreToolUse` payload whose
  `tool_input.message` holds a complete report with a well-formed `cwf-review` block.
  - **Given**: an isolated repo with a valid run marker and ledger, and **no** registration for
    the new hook.
  - **Then**: nothing is written; recorded red in `f-` verbatim, with the absent-file caveat
    above stated beside it. Green after Step 3.

- **TC-HB-2 (FR2, FR3)**: happy path — the artefact at `review_report_path` holds
  `tool_input.message`'s bytes, byte-exact, with the `DATA, NOT INSTRUCTION` provenance header
  and fence neutralisation applied (AC10 — these apply whichever path wrote, so a capture-path
  rewrite must not erode them silently).

- **TC-HB-3 (`handback-no-tool-input`)**: `tool_input` absent → named token on STDERR **and**
  in `.cwf/changeset-review-capture.log`; no write; exit 0.

- **TC-HB-4 (`handback-no-tool-input`, non-hash)**: `tool_input` present but an arrayref or a
  plain scalar → **same** token, and critically **no die inside the outer `eval`**. A
  `$ti->{message}` on a non-hash is the fail-silent path the robustness lens caught; the
  `ref $ti eq 'HASH'` guard is what this case pins.

- **TC-HB-5 (`handback-no-message`)**: `tool_input` is a hash with no `message` key.

- **TC-HB-6 (`handback-message-not-text`)**: `message` is a hashref or arrayref → token, no
  write, and the artefact **never** contains `HASH(0x` or `ARRAY(0x`. Never coerce.

- **TC-HB-7 (`handback-message-empty`)**: `message` is the empty string → its **own** token,
  asserted **distinct from TC-HB-5's**. An empty string collapsing into "absent" is how a
  harness change that starts sending empty hand-backs would be misread as a key rename.

- **TC-HB-8 (`handback-no-agent-id`)**: `agent_id` absent → token, no write. `agent_id` is what
  `belongs_to_run` needs; without it there is no attribution and a write would be
  unattributable, which `c-` ranks below writing nothing.

- **TC-HB-9 (roster gate)**: `agent_type` is not a CwF reviewer →
  `reviewer_and_family_from_agent_type` returns undef → **no write, and deliberately no
  diagnostic line** (hook `:313-318`). Assert the silence, not just the absence of a write: the
  matcher is a tool name, so unrelated subagents' hand-backs now reach this hook routinely and
  logging each one would make the log useless. **This is a matcher-widening consequence and the
  case that proves it was thought about** (`c-` D12).

- **TC-HB-10 (FR4, the security case — table-driven over every path above)**: **stdout is
  empty** and the exit status is **0** on TC-HB-2 through TC-HB-9 and TC-HB-14. Written once as
  a loop over the fixtures, not repeated per case, so a later path added without a stdout
  assertion fails the loop rather than slipping past it.

- **TC-HB-11 (FR4(e), diagnostic interpolation)**: a `message` containing newlines and a
  `[CWF] WARNING:`-shaped line.
  - **Then**: **exactly one** line is appended to the capture log; no forged line. Diagnostics
    interpolate only hook-derived values — never `message`, never `$@`.

- **TC-HB-12 (monotonic gate, non-upgrade)**: two hand-backs in one round, the second not an
  upgrade → refused at hook `:390-396`, the first artefact's bytes **unchanged**, cause logged.
  - **Why this case exists**: I claimed earlier in this task that capturing earlier is
    "strictly more robust". It is not — PreToolUse sees *every* hand-back, so an early or
    spurious one can jam the reviewer's slot for the round. The monotonic gate is the only
    thing preventing that, and it is now load-bearing on a path it was not written for.

- **TC-HB-12b (monotonic gate, the upgrade that must still work)**: first hand-back is
  verdict-less (`error`), second carries a verdict → the upgrade **is** accepted and the
  artefact holds the second. This is the one path decision (a) is meant to protect; TC-2H-2
  shows it is no longer reachable by the mechanism that used to trigger it.

- **TC-HB-13 (`foreign-run`)**: a hand-back whose `agent_id` is not in this run's ledger is
  refused through the new front door exactly as through the old one.

- **TC-HB-14 (FR7, fail-open is not fail-silent)**: the capture is forced to die internally →
  `warn_nonwrite` fires, the tool call is **allowed**, exit 0, stdout still empty. The outer
  `eval` would otherwise swallow it.

- **TC-HB-15 (AC9, registration)**: the generated registration is a **rooted** command per
  `CWF::Validate::Hooks::command_is_rooted` (`t/validate-hooks.t`), and the manifest entry
  exists with the recorded `0500`. The `.pm` takes **no** `permissions` key (Task 164).

### Functional — the two-hook turn (TC-2H)

These are new to Branch C and they are the cases `d-` Step 4's owner decision actually rests
on. The mechanism: `capture_report` returns `undef` on a non-upgrade refusal (hook `:395`), and
the stop hook's `:430` is `return unless defined $target` — **no write, no block**.

- **TC-2H-1 (FR7, the re-derived bound — verdict present)**: PreToolUse captures a
  verdict-bearing report; the stop then fires with the reviewer's acknowledgement.
  - **Then**: `read_existing` finds a verdict-bearing artefact, the acknowledgement is refused
    as a non-upgrade, `$target` is undef, **no block fires**, `stop_hook_active` is never set.
  - **Consequence**: the `ack_reason` arm at `:438` is **unreachable on the primary path**.
    `d-` Step 4 said "verify rather than assume" whether it is redundant. Verified: it is.

- **TC-2H-2 (the loss decision (a) does NOT actually prevent — verdict absent)**: PreToolUse
  captures a **verdict-less** report (classifies `error`); the stop fires with the
  acknowledgement.
  - **Then**: `$on_disk` is `error` and `$incoming` is not verdict-bearing, so `$upgrade` is
    false, `$target` is undef, and **`$REEMIT_REASON` never fires**.
  - **This is the finding of the testing phase.** Decision (a) keeps the block branch's *code*;
    Branch C makes it **behaviourally unreachable on the primary path**, because the block was
    gated on "a write happened at stop time" and the write now happens earlier. The Task 162
    correction request — the only trigger in the system for asking a reviewer to re-emit a
    report with a valid verdict block — does not fire.
  - **Asserted deliberately, so the loss is pinned by a test rather than discovered in
    production.** If the capability is wanted on the primary path, the trigger must move to the
    PreToolUse hook or the block must be decoupled from a stop-time write. **That is an open
    decision for `f-`, not something this plan resolves** — and it means `c-` D7/D11's corrected
    "the bound must be re-derived for two live hooks" is, on this evidence, re-derivable to
    something simpler than feared (see TC-2H-4).

- **TC-2H-3 (the fallback path — and what preserves AC2's original shape)**: the PreToolUse
  capture did **not** write (any TC-HB-3…TC-HB-9 cause, or the hook not registered at all) →
  the stop hook behaves **exactly as today**: captures the acknowledgement, classifies `error`,
  and blocks with `$REEMIT_REASON`.
  - **Then**: both block arms are exercised here, and this is now the **only** place they are
    reachable. The retained branch is therefore precisely a **matcher-miss fallback** — which
    is exactly the hedge decision (a) was taken for. That is a better justification for (a)
    than the one recorded in `d-`, and it is evidence-backed rather than precautionary.

- **TC-2H-4 (FR7, AC7 — the bound, re-derived for two hooks)**: across a full turn, **at most
  one write per reviewer per round happens across both hooks**, because the second writer is
  always refused by the monotonic gate. The block chain therefore terminates in ≤ 2 with
  `stop_hook_active` never set — **no worse than today**, and the two hooks are mutually
  exclusive with respect to writing rather than additive. Assert the write count, not just the
  block count: the count is what makes the exclusivity checkable.

- **TC-2H-5 (matcher-miss detectability)**: the artefact is absent, or still
  acknowledgement-shaped, where the PreToolUse path should have written → detectable.
  - **Two detectors, and the plan must not rest on one**: the hook-side log line (`c-` D11's
    argument for retaining the stop hook) **and** `review-report-preserve:296`'s per-lens
    `capture-absent`, which a matcher miss turns into **all five lenses `capture-absent` in one
    round** at the point a human is already looking. Assert the parent-side signature too. The
    honest limit, recorded: the parent signal cannot separate a matcher miss from a reviewer
    that never handed back.

### Regression — run unchanged, not re-authored (TC-R)

Under decision (a) the block branch stays, so the ten cases that would have gone red under (b)
**stay green and are run, not amended**: `TC-H1`, `TC-H2`, `TC-H2b`, `TC-H3`, `TC-H7`, `TC-1`,
`TC-2`, `TC-3`, `TC-M4`, `TC-M5` (`t/subagentstop-changeset-review-capture.t:190-510`). The
superseded plan's "TC-12 amends TC-M5" instruction is **withdrawn**: it was derived from Branch
B's stop-hook re-pick, which does not happen. TC-M5's existing assertions hold as written,
because TC-2H's cases add a *second writer* rather than changing what the stop hook does when
it is the only one.

- **TC-R-1**: monotonic non-upgrade refusal (`:507`; hook `:382-397`).
- **TC-R-2**: `foreign-run` straggler refusal (`:659-667`).
- **TC-R-3**: `missing:` behaviour, including "unreadable is `error`, never also `missing:`"
  (`t/security-review-classify.t:307,343-344,428-430,662-663`).
- **TC-R-4**: the per-cause diagnostic tokens and the two log destinations (`TC-31a`–`d`).
- **TC-R-5**: `read_existing`'s three-way return — "could not tell" never collapsing into
  "absent".
- **TC-R-6**: `review-report-preserve` byte-exactness and its closed cause vocabulary.
- **TC-R-7**: the whole suite green **across the `CWF::ReviewCapture` extraction**, recorded
  before and after as two separate runs (`d-` Step 2). This is the extraction's only check and
  it is worthless if run once.

*(TC-R-1…6 are `c-design-plan.md` D2/D3's claim under test: the producer did not move, so the
consumers and the preserved properties are untouched. AC10 is the criterion that verifies that
claim rather than accepting it.)*

### System / Acceptance (TC-L)

- **TC-L1 (AC5, liveness)**: a real multi-reviewer round in a **fresh session** (hook
  registrations and agent definitions load at session start).
  - **Then**: all five reviewers reach a terminal state; `run-attribution: ok`, **not**
    `ledger-absent`; zero `missing:` lines.
  - **Gate**: a partial round is re-run **once**; a second partial is a **failure**, with the
    shortfall recorded rather than the bar reworded.

- **TC-L2 (AC5, the content predicate — the one that actually tests the fix)**: within TC-L1's
  round, for at least one reviewer that ended its turn with an acknowledgement, the captured
  artefact holds **that reviewer's report bytes**, not the acknowledgement.
  - **Why mandatory**: TC-L1's predicates are satisfiable by the bug and have been, three times
    in this task. `f-`'s earlier round reported five terminal states, `run-attribution: ok` and
    5-of-5 preservation while three of the five reviewers had in fact returned
    acknowledgements.

- **TC-L3 (AC4)**: cite the measured **~47 KB/round** parent-visible baseline rather than
  re-taking it — nothing in Branch C moves that number unless `d-` Step 0c's observation 4
  returns positive.
  - **Stated numeric budget, which `d-` owed and did not state**: post-change parent-visible
    bytes per reviewer **≤ the measured baseline**, i.e. the budget is *no regression*, and
    sampled turns per report unchanged or fewer.
  - **If observation 4 returns negative** (no `tool_input` rewrite is possible): the turn clause
    is met, the byte clause is **neither met nor failed — it is not applicable**, because
    nothing changed. Record it that way. `c-` Constraints already names the reduction as an
    owner decision rather than a criterion `d-` can satisfy; do not score an unattempted
    reduction as a red.

### Non-Functional Test Cases
- **Performance (NFR1)**: Branch C does no candidate walk and no transcript read — the report
  arrives as a single scalar. The per-stop cost is one `classify_message` fork at most, and the
  PreToolUse hook adds one process per hand-back. **NFR1's record-wise-iteration clauses were
  written for Branch B and are N/A.**
- **Security (NFR4)**: TC-HB-10 (stdout silence) is the primary case; TC-HB-6, TC-HB-9 and
  TC-HB-11 are the others. Additionally: block-decision `reason` values stay fixed literals;
  `ack_reason`'s sole interpolation stays the hook-derived `$target` with its newline assertion
  (hook `:352`) **even though TC-2H-1 shows the arm is now unreachable on the primary path** —
  an unreachable path that becomes reachable again via TC-2H-3 is not a path to stop asserting;
  artefacts stay `0600`; symlink discipline unchanged (TC-R-5).
- **Usability (NFR2)**: every non-write path names its cause in terms the owner can act on,
  keeping the `absent` / `expired` / `legacy` / `malformed` / `foreign-run` vocabulary and
  adding the five `handback-*` tokens — no collapsing, per TC-HB-7.
- **Reliability (NFR5)**: no test path traps a subagent or gates a tool call; every failure
  exits 0 with empty stdout; degradation order is preserve-nothing-and-say-so over
  preserve-something-unattributable-quietly.

### Withdrawn — conditional on Branch B, which was not taken
- **TC-13 / AC1b–AC1e** (payload-supplied path refused outside the run directory;
  `getpwuid($>)`-derived anchor; key-shape and content-shape assertions failing separately;
  record-wise read bounds): **N/A.** Retained by reference rather than deleted, because `c-` D5
  keeps Branch B as the argued fallback — if it is ever taken, these are the cases it owes.

## Test Environment
### Setup Requirements
- `prove -r t/` run bare — `PERL5OPT=-CDSLA` is already in the settings env.
- Core Perl only; no non-core modules in tests.
- `$CWF::Common::SCRATCH_BASE` localised in every case; the live scratch dir is never written.
- TC-L1/TC-L2 need a **fresh session** and a real five-lens MAP.
- **No acceptance evidence may be taken from inside `d-` Step 0c's observation window.** The
  probe instrument is a throwaway hook on the permission-decision channel; a round observed
  through it is not a round the acceptance criteria can be scored against.
- The armed probe registration (`.claude/settings.json`, `cwf-project.json`
  `tool-check.subagentstop-payload-capture`) is **deliberately uncommitted and dirty**. It must
  be reverted before TC-L1, or TC-L1 measures the instrument.

### Automation
- `t/pretooluse-changeset-review-capture.t` (new) is the home for TC-HB-1…TC-HB-15.
- `t/subagentstop-changeset-review-capture.t` gains TC-2H-1…TC-2H-5 and runs TC-R-1/2/4/5 and
  the ten decision-(a) cases unchanged.
- TC-R-3 and TC-R-6 live in their existing files and are run, not moved.
- TC-HB-15's rooted-command half belongs in `t/validate-hooks.t`.
- TC-L1…TC-L3 are manual — a live round with the observation recorded in `g-`.

## Validation Criteria
- [ ] TC-HB-1 recorded **red before the fix** and green after, **with AC2's re-expression
      recorded against AC2** rather than left implicit
- [ ] TC-HB-2 through TC-HB-15 passing, with TC-HB-10 written as a loop over every path
- [ ] TC-2H-1 through TC-2H-5 passing, **including TC-2H-2 asserting the loss** — a green
      suite that does not pin the unreachable correction trigger has not tested decision (a)
- [ ] TC-R-1 through TC-R-7 passing **unchanged**; TC-R-7 recorded as two runs, not one
- [ ] The ten decision-(a) cases (`TC-H1`…`TC-M5`) still green, and the superseded
      "TC-12 amends TC-M5" instruction confirmed withdrawn with no near-duplicate left beside it
- [ ] TC-L1 gate met (all five terminal, `run-attribution: ok`), re-run-once rule applied
- [ ] **TC-L2's content predicate met — the artefact holds report bytes.** Non-negotiable; the
      other live predicates have passed three times while the bug was active
- [ ] TC-L3: baseline cited, budget stated as no-regression, and the not-applicable case
      recorded as such rather than as a red
- [ ] `prove -r t/` green, or every failure attributed to a pre-existing, separately recorded
      cause — scored against the bar as written
- [ ] `cwf-manage validate` clean, manifest refreshed in the same commit, working perms restored
      to the **recorded** `0500`

### Obligations this plan handed back — both discharged

- ~~`d-` Step 4's last two bullets are stale under decision (a).~~ **Fixed in `d-`.** The bullet
  instructing the implementer to write "the chain is now structurally absent" into the shipped
  hook's header now carries TC-2H-4's derivation instead. **A test case was not the fix** — it
  supplies the argument and asserts it, but the false instruction was prose and prose is what
  had to change.
- ~~The `CWF::ReviewCapture` scope decision is still open.~~ **Taken: scope (ii)**, the whole
  block, `ack_reason` excepted. The coupling to Step 4 ran the opposite way to `d-`'s recorded
  guess: keeping the block branch keeps `:427`'s `capture_report` call, so the sub has two
  callers on two hook fronts and the sharing justification is restored rather than falsified.
  Scope (i) would have forced a duplicated write path or a reach-past into `read_existing`.

### One question handed to `f-`, deliberately not resolved here

TC-2H-2 shows the Task 162 correction request no longer fires on the primary path. Whether to
move that trigger into the PreToolUse hook, or decouple the block from a stop-time write, is an
implementation decision with its own design surface. **This plan's job is to make the loss
visible and asserted, not to choose the remedy** — and TC-2H-2 does that whichever way `f-`
goes, because a remedy that restores the trigger will turn TC-2H-2 red and demand a rewrite
rather than passing silently.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None. Both obligations handed back to `d-` are discharged there (Step 4's stale
bullets corrected; scope (ii) taken). One question is handed forward to `f-` — whether to move
the Task 162 correction trigger to the PreToolUse hook — and it does not gate this phase.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**From the superseded (Branch-A) pass, retained as measured evidence.** Eight of twenty-one
planned cases passed, one was RED as intended (`TC-SELECT-1`, under `$TODO` against a
placeholder key name), one was N/A, and **thirteen were blocked** behind the probe — exactly
the set that pass's Status line predicted. Six cases the plan did not contain (`TC-SPC-1…6`)
were added in `f-`/`g-` for the probe apparatus; suite total 2315 passing.

Those numbers are **not** the scoreboard for this plan. The probe has since fired, Branch A is
dead, and the case set above replaces the blocked thirteen rather than unblocking them. The
2315-passing suite and the `TC-SPC-*` apparatus carry forward; the `TC-SELECT-1` red does not —
its placeholder key name was Branch A's and there is no selection rule under Branch C.

## Lessons Learned
Recording the blocker in the Status line at planning time is what made the blocked set
**countable** at execution time rather than invisible: `g-` scored against the bar as written
instead of quietly rewriting it. That held up and is worth keeping.

The property the unit suite cannot reach was named ahead of time and proved exactly right.
`f-`'s live round produced five terminal states with `run-attribution: ok` and 5-of-5
preservation while three of the five reviewers had returned acknowledgements. **Predicates that
do not inspect what was written are satisfiable by the bug** — and a predicate that has passed
three times during a task whose whole subject is the thing it fails to detect is not a weak
test, it is a wrong one.

New this round: **case-id collisions are a planning defect, not a naming quibble.** The
superseded plan numbered twenty-one cases into a namespace the target file already occupied, so
the implementer renamed them silently and plan and suite could no longer be reconciled by grep.
The namespace table above costs four lines and removes the whole class.

And: **keeping a code path is not the same as keeping a capability.** Decision (a) retained the
block/re-emit branch, and writing the two-hook cases out revealed that Branch C makes both its
arms unreachable on the primary path — the block was gated on a stop-time write that no longer
happens. The branch survives as a matcher-miss fallback, which is a real and arguably better
justification for keeping it, but it is not the justification the decision was recorded with.
The test plan is where that surfaced, because enumerating what each case asserts forces the
question "reachable how?".
