# Capture reviewer reports, not acknowledgements - Implementation Plan
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement Capture reviewer reports, not acknowledgements following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Ordering — and the gates that precede any code

**REWRITTEN FOR BRANCH C.** The probe has fired, the branch is chosen (`c-` D11), and the
design phase is closed. The superseded ordering below the rule is kept for the record.

**The first step is a session boundary, and it is its own step with nothing built on top of
it.** That is the direct application of `a-`'s lesson: the previous pass recorded a
fresh-session constraint as prose in this section and prose reorders nothing. This time the
registration change **is** step 0a and the session ends there.

1. **Step 0a — arm the measurement. Registration only. Then stop.** Point
   `pretooluse-payload-capture` at `SubagentHandback`. Nothing else in the same session,
   because a `PreToolUse` registration genuinely does load at session start — unlike the last
   claim of this shape, which was false because that hook was *already* registered.
2. **Step 0b — new session: one reviewer round, four observations.** These gate everything
   after them, and one of them decides whether a success criterion is achievable at all.
3. **Step 1 — red run and baseline** against the unmodified tree.
4. **Step 2 — the `CWF::ReviewCapture` extraction**, as a behaviour-preserving refactor with
   the existing suite green across it, *before* any new caller exists.
5. **Steps 3–6 — the new hook, its tests, the documentation, validation.**

**The observations of Step 0b, and what each decides. Observation 0 was missing and it is the
one the whole branch rests on:**

| # | Question | What it decides |
|---|---|---|
| **0** | **Does the `PreToolUse` matcher fire for `SubagentHandback` at all?** | **Whether Branch C exists.** Everything below presupposes a payload arrived. |
| 1 | Does the `SubagentHandback` payload carry `agent_id`? | FR5 attribution. Task 241 measured it present on `Bash`; if absent here, Branch C needs another correlation handle or falls back to D5. |
| 2 | Does stdin carry `message` **whole** for a report at the top of the observed range? | Whether capture is byte-faithful. Truncation removes the **verdict block first** — this task's bug with the verdict missing. |
| ~~3~~ | ~~Where does a STDERR line go?~~ | **DELETED — every outcome leads to the same action.** Step 3 and `c-` D12(b) already commit unconditionally to the capture log. |
| 4 | Can a `PreToolUse` hook **rewrite `tool_input`** before the tool runs? | **Success criterion 2.** If yes, replacing `message` with `report written to <path>` after capture closes the ~19× parent-visible overshoot with no new parts. If no, criterion 2 is out of reach here and becomes an explicit owner decision. |

**Observation 4 is the highest-value measurement left in the task** — but the claim that it
"costs nothing extra: same hook, same round" was **wrong and dangerous, and is withdrawn.**

**Why it cannot ride along.** Observation 4 means *writing on the permission channel*.
`pretooluse-payload-capture` makes the opposite a security-critical invariant in terms:
*"Nothing on stdout or stderr on ANY path"* (`:43-47`), and Step 3 of this very plan explains
why — stdout carries `hookSpecificOutput.permissionDecision`, so anything JSON-shaped there
turns an observe-only hook into a tool gate. Taking observation 4 on the armed instrument would
mean editing a `0500`, hash-recorded, `validate`-covered hook to emit on that channel for
**every `SubagentHandback` in the session** — and Step 0b compounded it by requiring a *real*
review round. **A malformed or misread stdout object on that path denies or rewrites a genuine
reviewer's hand-back: losing a real report, in the task whose subject is losing real reports.**

**Observations 1–3 and observation 4 are therefore separate instruments and separate rounds:**

- **1–3 ride the armed `pretooluse-payload-capture`**, which stays **byte-exact**. Observe-only,
  no stdout, no integrity window.
- **4 uses a throwaway hook registered for a probe session only**, never the shipped recorder,
  and **never on a round whose review is closed on its evidence**. If the registered hook is
  instrumented instead, the four-part window gate from the superseded Branch-A Step 1 applies in
  full and is restated here rather than left in the `<details>`: `cwf-manage validate` recorded
  **green before**; window as short as possible; hook restored **byte-exact**; `validate`
  recorded **green after**; and **no real review round may be closed on evidence captured
  inside the window**.

That discipline existed in the superseded plan and the rewrite dropped it. Carrying the cost
openly is the point — "costs nothing extra" was what hid it.

**Observation 0, and why its absence was the plan's most dangerous gap.** The evidence for
`SubagentHandback` is that it appears as a `tool_use` block **in the subagent's transcript**.
That establishes the subagent *calls* something by that name. It does **not** establish that
`PreToolUse` raises for it. The best-practice corpus is explicit that only the tool events match
on tool name, that the subagent-scoped events are `SubagentStart`/`SubagentStop` matching
**agent type**, and that a matcher written for the wrong event **silently never fires**.
`SubagentHandback` appears nowhere in that corpus as a tool.

**The failure would have been misdiagnosed.** With no observation 0, a matcher that never fires
produces an empty sink — which the plan routed straight into observation 1's disposition
("`agent_id` absent → Branch C needs another correlation handle, or D5 becomes live"). That
sends the task hunting for an identity field when the actual problem is the event, and costs a
design round to discover. Step 1's red test does not cover it either: it is red *because
nothing is registered*, which is a synthetic payload and binds nothing about the live matcher —
the same necessary-but-not-sufficient gap this plan already identifies for the live round.

**Record observation 0's answer as exactly one of three**, each with a different disposition:
- **fired**, tool named exactly `SubagentHandback` → proceed to observations 1–3.
- **did not fire — the tool is named something else** (record the name) → matcher fix, re-run
  Step 0b. Cheap.
- **did not fire — `PreToolUse` does not raise for subagent-internal tool calls** → **Branch C
  is dead**; re-enter design, and D5 (Branch B) becomes live with the constraints already
  attached to it. Expensive, and the reason D5 was retained as an argued fallback rather than
  deleted.

Conflating any of these with "`agent_id` absent" costs a design round, which is precisely what
the retained-fallback discipline exists to avoid.

<details>
<summary>Superseded Branch-A ordering (retained for the record)</summary>

**Step-ordered, not branch-ordered**: Steps 0–2 run regardless of outcome; only Step 3 forks.

1. **Step 0 — the red run and the baseline**, both against the **unmodified** hook. Their
   value is destroyed if taken after the probe has touched anything or after the selection
   step exists.
2. **Step 1 — the D0 probe**, whose technique is an **owner decision**.

**Unpriced cost, surfaced at the branch point**: Step 1 writes its record into
`c-design-plan.md` (AC1's home), which means re-entering the design phase and its five-lens
review round. — *This happened, and it cost two full review rounds.*

</details>

## Files to Modify

**REWRITTEN FOR BRANCH C.** The previous list named one production file. Branch C names four,
and the extraction is the one the earlier draft could not have known about — `c-` asserted
`capture_report` was reusable "unchanged" when it is a private sub with no module home.

### Primary Changes
- **`.cwf/lib/CWF/ReviewCapture.pm` — NEW.** Receives `capture_report` (`:309`) and the helpers
  it depends on: `warn_nonwrite` (`:146`), `belongs_to_run` (`:237`), `read_existing` (`:283`),
  `diag` (`:108`). **Bodies unchanged; home moves.** Follows the project's existing
  thin-hook/policy-lib split (`CWF::ToolCheck.pm:15-19`), which this hook already uses for
  `CWF::SecurityReview` and `CWF::ArtefactHelpers` (`:83-85`).

  **`ack_reason` is NOT in the move list** — it is not a dependency of `capture_report`, which
  never calls it, and its only call site is `:438` in the retained stop hook. Under Step 4's
  decision (a) that caller **survives**, so `ack_reason` is live code with exactly one caller,
  in the file that owns it. Moving a single-caller sub out of its own file is how a module ends
  up exporting something no other file imports. It stays.

  **SCOPE DECISION TAKEN: (ii) — the whole block moves, `ack_reason` excepted.** The module
  receives `capture_report`, `diag`, `warn_nonwrite`, `belongs_to_run` and `read_existing`.

  **The reasoning reversed twice and the audit trail matters more than the outcome.** An early
  revision justified the module as "the only shape that lets two hooks share the monotonic gate
  without duplicating it". That was then **falsified by Step 4 as originally drafted**, which
  retired the SubagentStop hook's write path: with nothing but the new hook reaching the gate
  (`read_existing` → `classify_message` → `atomic_write_text`, `:357-408`), `capture_report`
  would have had exactly one caller, and a shared-library argument for a single caller is not an
  argument. That left a genuine choice between (i) a four-helper module with `capture_report`
  staying in the new hook, and (ii) moving the whole block on testability grounds.

  **Step 4's owner decision (a) settles it by restoring the premise.** Keeping the block branch
  keeps `:427`'s `capture_report` call, so the sub has **two real callers on two different hook
  fronts** — the original sharing justification is reinstated, not rescued. (i) would now mean
  either duplicating the write path or having the stop hook reach through the module into
  `read_existing` and reimplement the monotonic check around it, which is the exact bypass the
  interface paragraph below exists to prevent. Scope (i) is therefore not merely smaller, it is
  wrong under (a).

  **What this does NOT rest on**: the testability argument for (ii). It is real — a write path
  in a script is harder to unit-test than one in a module — but it is not load-bearing here and
  the decision would be the same without it. See `e-testing-plan.md` § Test Levels: no separate
  module test is planned, because both callers are covered end-to-end as processes and a third
  assertion site is a drift source. Add one when a third caller appears or when the gate's
  upgrade rule changes, not before.

  **And the `c-` D11 staging caveat is discharged, not ignored**: a shared library built for a
  caller you plan to delete would be the wrong shape, but decision (a) defers that deletion
  behind a trigger ("the missing-review problem is reliably fixed"), so the second caller is not
  scheduled for demolition on any known date. If and when it goes, the module drops to one
  caller and scope (i) becomes the right shape again — **that is part of the retirement's cost,
  and it is recorded in Step 4 rather than discovered then.**

  **Interface, not just a destination.** The module declares one: `use Exporter 'import';` with
  an explicit `our @EXPORT_OK` and `our $VERSION` — the house style in **16 of 16** modules
  under `.cwf/lib/CWF/`. **Public: `capture_report` and `warn_nonwrite`** — the new hook's five
  `handback-*` cause tokens are emitted through `warn_nonwrite` before `capture_report` is ever
  reached (§ Code Changes), so it is part of the contract, not an internal. **Private: `diag`,
  `belongs_to_run`, `read_existing`** — verified by call-site audit: after the move, every call
  to those three is from inside `capture_report` or from each other, and neither hook calls them
  directly. This is not style: an undeclared
  boundary is what lets a future caller reach past `capture_report` into `read_existing` or
  `belongs_to_run` and bypass the monotonic check the extraction exists to protect.

  **Permissions — a `.pm` is NOT a hook.** `script-hashes.json` records `use`d modules with
  `path` + `sha256` and **no `permissions` key** (`CWF::Common`, `CWF::SecurityReview`). Only
  the hooks carry the `0500` ceiling. Clamping the module to `0500` is the wrong ceiling and
  breaks the non-owner read path — the Task 164 mistake, and it is already in this project's
  recorded guidance.
- **`.cwf/scripts/hooks/pretooluse-changeset-review-capture` — NEW.** Matched on
  `SubagentHandback`. Reads `tool_input.message`, asserts `agent_id`, calls
  `CWF::ReviewCapture::capture_report`. Thin dispatch: no selection, no transcript read, no
  containment anchor. Fail-open, exit 0, **stdout empty unconditionally on every path**.
  Registered **unconditionally** — no `tool-check.*` knob, despite the `pretooluse-` prefix
  (the knob-gated siblings are observe-only recorders; this is the production path).
- **`.cwf/scripts/hooks/subagentstop-changeset-review-capture` — MODIFIED, retained.** Its
  `capture_report` and helpers move out; it `use`s the new module. Its **block/re-emit branch is
  KEPT** — Step 4's owner decision (a), retirement deferred behind a trigger — and `ack_reason`
  stays with it. Its absence-detection stays, and it gains the new cause token for "the
  PreToolUse path should have written and did not". It remains registered as the **matcher-miss
  detector**, which under (a) is also the only path on which its block arms are still reachable
  (`e-testing-plan.md` TC-2H-3) — `c-` D11 explains why retiring it entirely would make a renamed tool a silent
  total no-op. Its header's `:44-45` rationale ("only if a registration has drifted") is
  **updated in the same commit**: under a tool-name matcher that premise is false by design.
- **`.claude/settings.json`** — the `PreToolUse` registration, written by
  `cwf-claude-settings-merge` from the new hook's own `cwf-hook-event` / `cwf-hook-matcher`
  directives. Not hand-edited.
- **`t/pretooluse-changeset-review-capture.t` — NEW, and a PRIMARY change.** Three lenses
  flagged its absence. The project's convention is uniform — **8 hooks, 8 test files**, and
  every shared module has its own (`t/artefacthelpers.t`, `t/security-review-module.t`,
  `t/tool-check.t`). Step 3's "stdout empty unconditionally, **asserted by test**" and its four
  named cause tokens currently have **no home**. This file holds Step 1's red case, the
  cause-token assertions, the empty-string and ref boundary cases, and the stdout-silence
  assertion. A module test accompanies it if scope (ii) is taken.
  **AC10's properties move with the writer**: the provenance header, fence neutralisation,
  symlink discipline and "could not tell" never collapsing into "absent" are today asserted by
  driving the *stop* hook as a process. After Step 4 that hook is not the writer, so those
  assertions stop binding the production path even though the code is identical.
- **`t/validate-hooks.t`** — registration-validation coverage for the new hook. Named as an
  obligation in the superseded plan and dropped in the rewrite with no reason given; either it
  is covered here or the plan states why it is no longer owed.
- **`.cwf/scripts/command-helpers/review-report-preserve` and
  `.cwf/docs/skills/plan-review.md` — replace the hardcoded writer name, do not rename it.**
  Both stamp the literal `Model-generated text captured by subagentstop-changeset-review-capture.`
  into the header of **every** preserved report (script and doc mirror each other; verified as
  the only two source occurrences). Renaming it to the new hook keeps a doc/script mirror that
  must be kept in step, and guarantees `c-` D11's later retirement task reopens both files plus
  the stamped header of every future artefact. **Use a writer-neutral phrase** — "captured by
  the CwF review-capture hook". The line's purpose is provenance and the DATA-NOT-INSTRUCTION
  framing, not which script ran, so no information is lost and a whole class of future churn
  disappears.
- **`.cwf/security/script-hashes.json`** — new entries for the module and the hook, refreshed
  sha256 for the modified hook, all in the same commit. The extraction changes a `0500`
  hash-recorded control and is declared as such. **Two entry shapes**: hooks take the `0500`
  `permissions` ceiling; the `.pm` takes `path` + `sha256` and no `permissions` key.
  **Per-file pre-refresh verification is restated here, not left in the superseded section.**
  It was applied last round and the rewrite stranded it, just as the number of hash-recorded
  paths being changed grew from one to three. Per file, in order:
  `git log --oneline <last-hash-set-commit>..HEAD -- <path>` confirming the intervening commits
  are the intended ones → `sha256sum <path>` → edit the entry in the same commit →
  `cwf-manage validate`. **Separately**, `cwf-manage fix-security` clamps permissions and
  **never touches a digest** — the two must not be slashed together, which is the smoothing
  reflex `hash-updates.md` exists to block. If any probe step instrumented a registered hook,
  the per-file `git log` is the one check that catches instrumented bytes being recorded as
  reviewed.

### Supporting Changes
- `t/subagentstop-changeset-review-capture.t` — new cases per Step 2, and an **amendment** to
  the existing TC-M5 (see Step 2).
- `.cwf/docs/workflow/stop-hooks-framework.md` — the claim that the hook writes
  `last_assistant_message` verbatim, plus the payload field list.
- `.cwf/docs/skills/security-review.md` — the same claim, stated again.

**The "checked and expected unaffected" list below was built by `grep last_assistant_message`,
and that was the wrong search.** It answers "which docs name the payload field", when the
change that actually lands is **the writer moving** — which is a rename in every respect that
matters, and needs a grep for the *hook name*. Run properly
(`git ls-files | grep -v ^implementation-guide/ | xargs grep -l subagentstop-changeset-review-capture`)
it returns **20 files**. Two of the entries below are wrong as a result, and two more files
were missing from the plan entirely:

- `.cwf/docs/skills/plan-review.md` — **AFFECTED, listed as unaffected below.** `:484` names
  the hook as what writes the report, and **`:761` is the preserved-report header template**
  that stamps the hook's name into every artefact — including the ones this task's own
  reviewers are handed.
- `.cwf/docs/skills/best-practice-review.md:131` — **AFFECTED, listed as unaffected below.**
- `.claude/skills/cwf-implementation-exec/SKILL.md:120` — **absent from the plan.** Names the
  hook *and* the SubagentStop event as the writer.
- `.claude/skills/cwf-testing-exec/SKILL.md:103` — **absent from the plan.** Same.
- `.cwf/docs/tool-check-rules.md` (§ at `:397`) — documents the PreToolUse hook family's
  registrations and knobs; gains the new hook, with its unconditional registration stated.
- `.cwf/docs/workflow/stop-hooks-framework.md:3` — enumerates the subagent-scoped hooks CwF
  ships. It is also the **only** hooks-framework doc and is stop-scoped, so it or a sibling
  must gain a home for a `PreToolUse` capture hook — otherwise FR10/AC9's audit scores a gap
  as complete.
- `.cwf/lib/CWF/Common.pm`, `.cwf/scripts/command-helpers/review-report-preserve` — name the
  hook in comments and contract prose.

**These three are LIVE, not superseded** — they were written under a "superseded list" heading
that told a reader to disregard them, which the misalignment lens flagged and which is why they
are re-headed here:

- `.cwf/docs/glossary.md` — `acknowledgement` and `preserved report` never name the payload
  field, but **both still need an edit under Branch C**, plus § `launch ledger` (`:505-510`),
  whose recorded rejection of transcript parsing is reconciled rather than reversed (`b-` FR10).
  Not covered by `c-` D10's table.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — **stays TRUE and UNCHANGED.** An earlier
  revision argued that under Branch C the re-emit contract becomes "largely moot", because the
  report is taken from the tool input and what the reviewer says afterwards is irrelevant to
  capture. **The owner's Step 4 decision reverses that**: the block branch is kept, so the
  correction request the contract promises can still be made and the contract still describes
  what happens. The edit belongs with the *retirement*, which is deferred — not with this
  change. Recorded because two revisions of this file reached opposite conclusions and the
  behavioural decision, not the prose, is what settles it.
- `security-review-classify`, `review-report-preserve`, `CWF::Common`, `CWF::SecurityReview` —
  unchanged in behaviour per `c-` D2. `CWF::Common` still needs its comment reference updated,
  and `review-report-preserve` takes the writer-neutral provenance phrase (above) rather than a
  rename.

FR10 names contract *homes*; showing a home unaffected discharges it exactly as an edit does
(AC9's wording permits this) — **but only if the home was actually checked**, which is the
lesson of the two wrong rows above.

*(No `- **Deletes**:` line for the extraction: `capture_report` keeps its signature and its
body, and moves home. The SubagentStop hook's block/re-emit branch **is** removed — declared
here so the removal is a decision, not a diff artefact.)*

## Implementation Steps

**Branch C steps 0a–6 below supersede the Branch-A steps that follow them.** The old Step 1
(the D0 probe) is **done** — it fired, and its record is in `c-` § MEASURED.

### Step 0a: Arm the measurement — registration ONLY, then end the session
- [ ] Add a `cwf-hook-matcher: SubagentHandback` registration for
      `.cwf/scripts/hooks/pretooluse-payload-capture` via `cwf-claude-settings-merge`, and set
      its knob true. The hook already exists, is hash-registered, opt-in and observe-only; its
      header records that the `Bash` matcher is a deliberate narrowing, **not** a structural
      limit, so this is a matcher change and not a new instrument.
- [ ] **Change nothing else in this session.** A `PreToolUse` registration loads at session
      start, so the observation cannot be taken here. This is the one genuine session boundary
      in the task, and `a-`'s lesson is that recording it as a constraint does not enforce it —
      making it a step does.
- [ ] Record in `f-` that the session ended here deliberately.

### Step 0b: New session — one reviewer round, four observations
- [ ] Run **one** five-reviewer round (any phase needing review anyway; do not manufacture one).
      **Observations 1–3 only** — observation 4 takes its own instrument and its own round, and
      is never taken on a round whose review is closed on its evidence.
- [ ] **RAISE THE CAP FIRST, or observation 2 returns a wrong answer.**
      `pretooluse-payload-capture` applies `cap_text(..., CAPTURE_RECORD_MAX_CHARS)` with
      **`CAPTURE_RECORD_MAX_CHARS => 8192`** to the payload *before* JSON encoding (`:64-68`).
      Measured reports in this task run **6928–8713 bytes** — straddling that cap, so some
      reports would be captured whole and some truncated by **our own instrument**. Observation
      2 would then read harness truncation where there is none, and conclude "not whole" for
      exactly the wrong reason. Either raise the cap for the probe session (recording the sink
      ceiling alongside it) or **compare every captured length against the cap before drawing
      any conclusion**. This is the measurement instrument corrupting the measurement.
- [ ] From the sink, answer and record in `f-`, with the evidence:
      0. **Did the matcher fire?** One of the three dispositions above. Answer this **first**;
         an empty sink is not evidence about `agent_id`.
      1. **`agent_id` present?** If absent *and* observation 0 says the matcher fired, stop and
         re-enter design — Branch C needs another correlation handle, or D5 becomes live.
      2. **`message` whole?** Assert captured length equals handed-back length for the largest
         report in the round, **against the cap check above**. Three outcomes, each with its
         own action — the earlier draft named one and left the worst undefined:
         *whole* → proceed; *undecidable* → a reported condition, not a silent capture;
         ***truncation observed* → STOP and re-enter design, D5/Branch B becomes live.** That
         last case is the failure D11 itself names as removing the **verdict block first**,
         i.e. reproducing this task's bug through the fix for it. It gets the same disposition
         as observation 1, and leaving it unstated was the gap.
      3. ~~**STDERR destination?**~~ **DELETED — it decides nothing.** Step 3 and `c-` D12(b)
         both already commit unconditionally to `.cwf/changeset-review-capture.log` as the
         load-bearing record, so the plan does the same thing whatever the measurement returns.
         An observation whose every outcome leads to the same action is not an observation.
- [ ] **Dispose of the dump, and record the disposal.** Two lenses raised this independently,
      and the discipline already existed in the superseded plan before the rewrite dropped it:
      the raw dump is written `0600` and **deleted once the observations are recorded in `f-`**,
      with the deletion recorded there. **Disarming the knob stops further writes and removes
      nothing.** The residue here is strictly worse than Branch A's was: this dump holds a live
      round's `tool_input.message` values — by construction *the five full reviewer reports*,
      and observation 2 guarantees they are the **largest** ones — plus session and transcript
      fields, on the host, indefinitely. Hooks run unsandboxed; the Bash sandbox constrains Bash
      and its children only.
- [ ] **Disarm the probe knob afterwards.** Opt-in and default-false by design; leaving it armed
      ships a live recorder.
- [ ] **Restore `pretooluse-payload-capture` byte-exact** if the cap was raised, and record
      `cwf-manage validate` green afterwards.

### Step 0c: Observation 4 — separate instrument, separate round
- [ ] **Can a `PreToolUse` hook rewrite `tool_input` before the tool runs?** Use a throwaway
      hook registered for this probe session only. Do **not** instrument
      `pretooluse-payload-capture`, whose "nothing on stdout or stderr on ANY path" invariant is
      security-critical.
- [ ] **Never on a round whose review is closed on its evidence.** A malformed stdout object on
      the permission channel can deny or rewrite a genuine hand-back.
- [ ] If the registered hook is instrumented instead: `validate` green **before**, shortest
      possible window, restored **byte-exact**, `validate` green **after**, and no real review
      round closed on evidence from inside the window.
- [ ] Record the answer either way — a negative closes the question permanently and is worth as
      much as a positive.
- [ ] If positive, **surface it to the owner as a scope decision before building it**: it closes
      success criterion 2, but it changes what the parent receives, which is a behaviour change
      beyond repairing the capture path.

### Step 1: Red run and baseline, against the unmodified tree
- [ ] The red test drives a **`SubagentHandback` `PreToolUse` payload** and is red because
      nothing is registered to handle it. **Not** a stop against the unmodified SubagentStop
      hook — that stays red forever and is not what gets fixed (this was the old AC2's error).
- [ ] Record the red output verbatim in `f-`.
- [ ] **AC4 baseline**: parent-visible bytes per reviewer — **hand-back message plus tool
      result**, not the acknowledgement line — and sampled turns per report. **Cite the
      measured ~47 KB/round figure rather than re-taking it**: nothing in Branch C changes
      parent-visible bytes unless observation 4 returns positive, so a controlled re-take
      measures a number that cannot have moved. Take a post-change number **only if** a
      `tool_input` rewrite actually lands.

### Step 2: Extract `CWF::ReviewCapture` — behaviour-preserving, suite green across it
- [ ] Move `capture_report` and its helpers into the module. **Bodies unchanged.**
- [ ] `t/subagentstop-changeset-review-capture.t` drives the hook **as a process**, so those
      tests should pass untouched across the move. **That is the check, not the assumption** —
      run them before and after and record both.
- [ ] Refresh `script-hashes.json`; restore working perms to the **recorded** `0500`.
- [ ] Commit this step on its own. A refactor mixed into a feature commit cannot be reviewed as
      a refactor.

### Step 3: The new hook and its registration
- [ ] Write `pretooluse-changeset-review-capture`: read `tool_input.message`, assert `agent_id`,
      call the module. Named cause tokens for `tool_input` absent, `message` absent, `message`
      not a defined non-ref scalar (an empty string must **not** collapse into "absent", and a
      `HASH(0x…)` must never be written as a report), `agent_id` absent.
- [ ] **stdout empty unconditionally**, asserted by test. This channel carries
      `hookSpecificOutput.permissionDecision`; anything JSON-shaped on it turns an observe-only
      hook into a tool gate.
- [ ] Diagnostics go to `.cwf/changeset-review-capture.log` as the load-bearing record, per
      Step 0b observation 3.
- [ ] Registration via the header directives, unconditional, no knob.

### Step 4: Keep the block/re-emit branch (retirement deferred), keep the detector

**STOP — this step carries an unannounced behavioural loss, and it must be an owner decision
rather than a diff.** D11 justified the retirement with "capture-then-block-re-emit exists
*because* the old mechanism could not see the report". That is true of the **acknowledgement**
case and **false of the case the branch was actually built for**. The live code has two:

```perl
my $reason = (defined $token && $token ne 'error')
           ? ack_reason($target)            # verdict present → short reply
           : $REEMIT_REASON;                # verdict absent  → Task 162 correction
```

`:439` is the **only trigger in the system for asking a reviewer that handed back a genuine
report with no valid verdict block to correct itself** (tests TC-H2, TC-2, TC-3). Under Branch C
that hand-back is captured at PreToolUse, classifies `error`, and then **nothing asks for a
correction** — the SubagentStop block *was* the asker. The monotonic gate's `error`→verdict
upgrade path survives with no mechanism left to exercise it, so **a verdict-less report becomes
terminally `error`**.

**This is a deliberate loss, not a forced one.** The sequencing still works if the branch is
kept: hand-back captured at PreToolUse → stop → block → second `SubagentHandback` upgrades the
slot. So the options are real:

- **(a) Keep the block branch** for the verdict-absent case only; drop only the
  `ack_reason` arm, which Branch C makes redundant. Preserves the correction loop; keeps
  `stop_hook_active` in play and D7's bound must then be re-derived rather than declared absent.
- **(b) Retire it and accept terminal `error`** for verdict-less reports, with the disposition
  named and `cwf-agent-shared-rules.md` § "If you are asked to re-emit" updated to stop
  promising a correction request it can no longer make.

**`d-` does not choose between these.** § Files to Modify already calls that contract "largely
moot" — that is the *documentation* half of a question whose *behavioural* half is unanswered,
and answering it by editing the doc would be the wrong way round.

**OWNER DECISION TAKEN: (a) — keep the block branch. Deletion is deferred, not declined.**
Rationale, in the owner's terms: the correction trigger is retired *once the missing-review /
missing-report problem is reliably fixed*, not in the same change that is trying to fix it.
Removing a recovery mechanism while its replacement is unproven is the wrong order, and this
task has already demonstrated twice that "the new path works" is a claim best made after a
green live round rather than before one.

**What this decision changes, and three of them reverse findings applied earlier this round:**

- **D7's loop bound is NOT structurally absent, and `c-` overclaims it.** That was Branch C's
  cleanest win — "the chain is structurally absent, not bounded" — and it holds only if the
  block branch goes. Keeping it means `stop_hook_active` and the monotonic rule remain a
  **coupled pair**, and FR7's terminating bound must be **re-derived** for the new two-hook
  arrangement rather than declared absent. The re-derivation is now genuinely harder than
  either single-hook case, because a PreToolUse capture and a SubagentStop block are in play on
  the same turn. **This is the real cost of (a) and it is not small.** `c-` D7 and D11's "R3
  dividend" are both corrected in step.
- **`ack_reason` is NOT dead after all** — its caller at `:438` survives, so the misalignment
  lens's "zero in-tree callers" finding is **reversed by this decision**, and it goes back into
  the `CWF::ReviewCapture` move list if scope (ii) is taken. Same for `$REEMIT_REASON`,
  `$BLOCK_FAMILY` and `capture_report`'s `$family` return, which `:431` still consumes — so
  § Code Changes destructures `$family` again.
- **The ~10 red block assertions mostly stay green.** TC-H1, TC-H2, TC-H2b, TC-H3, TC-H7,
  TC-1, TC-2, TC-3, TC-M4 and TC-M5 were red only under (b). Under (a) the test disposition
  shrinks to: what changes because capture now happens at PreToolUse *before* the stop, and
  what the two hooks do on the same turn. That is a large saving and it is a point in (a)'s
  favour that the decision did not depend on.

- [ ] **Do NOT remove the block/re-emit path.** Keep absence-detection and the per-cause
      diagnostics, as under either option.
- [ ] **Do NOT drop the `ack_reason` arm either — VERIFIED, and the verification changed the
      answer.** This bullet said "drop it if it is genuinely redundant; verify rather than
      assume". `e-testing-plan.md` TC-2H-1 and TC-2H-2 did the verification against the live
      code and the result cuts deeper than "redundant":
      `capture_report` returns `undef` on a non-upgrade refusal (`:395`) and the stop hook's
      `:430` is `return unless defined $target`. So once the PreToolUse hook has written,
      **neither arm fires** — not the `ack_reason` one *and not `$REEMIT_REASON` either*. The
      block was gated on a stop-time write that no longer happens.
      **Both arms remain reachable on exactly one path**: when the PreToolUse capture did **not**
      write (TC-2H-3 — any `handback-*` cause, or the hook unregistered). So the retained branch
      is precisely a **matcher-miss fallback**, and both arms are kept because that path needs
      both. Dropping `ack_reason` would leave the fallback able to demand a re-emit but unable to
      acknowledge a good report.
      **This is a better justification for (a) than the one the decision was recorded with** —
      evidence-backed rather than precautionary — and it carries a real caveat the decision did
      not anticipate: **the Task 162 correction request no longer fires on the primary path.**
      Keeping a code path is not the same as keeping a capability. If the capability is wanted
      there, the trigger must move to the PreToolUse hook or the block must be decoupled from a
      stop-time write. **Open for `f-`; not resolved here.** TC-2H-2 asserts the loss so it is
      pinned by a test rather than found in production.
- [ ] **FR7's bound: re-derived, DONE — see `e-testing-plan.md` TC-2H-4.** The two hooks are
      mutually exclusive with respect to writing (the monotonic gate refuses whichever is
      second), so at most one write per reviewer per round across both, and the chain terminates
      in ≤ 2 with `stop_hook_active` never set. Neither the old coupled-pair argument nor Branch
      C's structural-absence one is inherited. TC-2H-4 asserts the **write** count, not the block
      count — the write count is what makes the exclusivity checkable.
- [ ] **Record the retirement as a scheduled follow-up**, gated on the missing-review problem
      being reliably fixed, so the deferral is a decision with a trigger rather than a
      permanent accretion. `cwf-agent-shared-rules.md` § "If you are asked to re-emit" stays
      **true and unchanged** under (a) — the contract change belongs with the retirement.
- [ ] **Test disposition, enumerated — not "an amendment to TC-M5".** The block decision is
      pinned by **TC-H1, TC-H2, TC-H2b, TC-H3, TC-H7, TC-1, TC-2, TC-3, TC-M4 and TC-M5**
      (`t/subagentstop-changeset-review-capture.t:190-510`). Under option (b) every one goes
      red. **Disposition settled in `e-testing-plan.md` § Regression: all ten stay GREEN and are
      run unchanged, not amended.** They were red only under (b). The superseded "TC-12 amends
      TC-M5" instruction is **withdrawn** — it was derived from Branch B's stop-hook re-pick,
      which does not happen — so the dead Branch-A reasoning it carried ("selection re-picks R,
      the monotonic gate refuses") is dropped rather than restated. TC-M5's assertions hold as
      written, because the TC-2H cases add a *second writer* rather than changing what the stop
      hook does when it is the only one. Discovering ten red tests at Step 6's `prove -r t/` is
      not a plan; neither is amending ten green ones.
- [ ] **Dead-code audit — DISCHARGED under (a), and it is an audit that found nothing dead.**
      `ack_reason` (`:198`), `$REEMIT_REASON` (`:179`), `$BLOCK_FAMILY` (`:168`) and
      `capture_report`'s second return value `$family` (consumed at `:431`) are **all live**,
      because the branch they serve is kept. So: `ack_reason` **stays in the stop hook** (one
      caller, `:438`, in its own file — not module material), and § Code Changes **does**
      destructure `$family` in the new hook.
      **The audit is re-owed in full when the retirement fires**, together with the module
      dropping to one caller and scope (i) becoming the right shape — recorded here so the
      retirement task inherits the list rather than rediscovering it.
      *(Under option (b), for the record: all four would have been deleted with the branch, and
      `ack_reason` deleted rather than moved, or `CWF::ReviewCapture` is born exporting a sub
      with zero in-tree callers.)*
- [ ] Add the matcher-miss cause token: artefact absent or still acknowledgement-shaped where
      the PreToolUse path should have written.
- [ ] **Record the alternative `c-` D11 never weighed, because it bears on whether this hook
      is kept at all.** `review-report-preserve:296` already assigns **`capture-absent` per
      lens** at the point the round is reconciled from disk — where the REDUCE and a human are
      already looking. A matcher miss therefore produces **all five lenses `capture-absent` in
      one round**, which is about as unmistakable a signature as the hook-side log line D11
      wants to preserve. D11 argued the SubagentStop hook is the *only* detector; that is
      overstated and the plan should not rest on it.
      **The honest counter, so this is a weighing and not a reversal**: the parent-side signal
      says "no artefact", not "the hook never fired", and cannot separate a matcher miss from a
      reviewer that never handed back. Under Branch C both produce no artefact, so the
      distinction is largely notional — but D11 also gates retirement on one green live round,
      which is defensible staging. **If D11 stands, say in the plan that the retained hook is a
      bridge with a scheduled demolition**, and size the module (above) accordingly.
- [ ] Update the `:44-45` header rationale, now false under a tool-name matcher.
- [ ] **Rewrite the header's loop-bound derivation — and NOT as "structurally absent".** This
      bullet previously said "per `c-` D7 — the chain is now structurally absent, not bounded",
      which was drafted against option (b) and is **false under decision (a)**: it sat four
      bullets below the decision that falsifies it, instructing the implementer to write an
      untrue claim into a shipped file's header. The replacement derivation is
      `e-testing-plan.md` TC-2H-4 and it is stronger than the one it replaces, because it is
      asserted rather than argued: **the two hooks are mutually exclusive with respect to
      writing** — whichever writes first, the monotonic gate refuses the second — so there is
      **at most one write per reviewer per round across both hooks**, and the block chain
      terminates in ≤ 2 with `stop_hook_active` never set. **No worse than today, and the two
      hooks are exclusive rather than additive.** Write that, and cite the test that pins it.

### Step 5: Documentation and integrity, same commit
- [ ] Every row of `c-` D10's **re-derived** table, including the two previously mis-recorded
      as unaffected and the two skills omitted entirely.
- [ ] **Three live obligations promoted out of the superseded blocks**, where a reader is told
      to disregard them and therefore will. None is discharged by D10's table:
      - **`.cwf/docs/glossary.md`** — `acknowledgement`, `preserved report`, and
        § `launch ledger` (`:505-510`), whose recorded rejection of transcript parsing is
        reconciled rather than reversed (`b-` FR10). D10's table does not list glossary.
      - **`.cwf/docs/skills/cwf-agent-shared-rules.md`** — the re-emit contract, whose fate is
        **Step 4's owner decision**, not a doc edit taken in advance.
      - **The `design-alignment.md` § "Rename audit checklist"** — named only at the end of the
        dead Branch-A step. (It is the *rename audit* checklist; a reader grepping for
        "add-an-artefact checklist", as an earlier revision called it, will not find it.)
- [ ] `cwf-manage validate` green with the manifest refreshed in the same commit.

### Step 6: Validation and the live round
- [ ] `prove -r t/` green (AC11).
- [ ] A live five-reviewer round: all five terminal, `run-attribution: ok`, **and the preserved
      artefacts are reports rather than acknowledgements** — which is criterion 1, and which
      every round in this task so far has failed.
- [ ] Matcher-miss detectability and the two-hand-back refusal each demonstrated.
- [ ] **AC4's post-change half, which the rewrite dropped.** The superseded plan folded the
      post-change comparison into this round and Branch C's Step 6 lost it, leaving a baseline
      taken and never compared. AC4 requires "the post-change measurement meets a **stated
      numeric byte budget** with unchanged-or-fewer sampled turns" — and **no numeric budget
      is stated anywhere in this file**. State it, and note it depends on observation 4: if the
      rewrite is impossible, the turn clause is met, the byte clause is red, and that is the
      owner decision `c-` Constraints already names rather than a criterion `d-` can satisfy.
- [ ] **AC2's re-expression recorded against AC2.** Step 1's red run is red because *nothing is
      registered* — an absent-file red, which is the "harness error" class the superseded Step 0
      explicitly excluded, and it demonstrates nothing about the defect. The substitution is
      defensible under Branch C, but AC2's wording carries no "re-expressed in the new
      mechanism's terms" licence (AC5 has one; AC2 does not). Record the re-expression against
      AC2 explicitly rather than leaving it implicit.
- [ ] **Commit boundary**: Steps 3 and 4 are separate steps, so there is an interval in which
      the new hook captures and the old one still blocks. If Steps 3–5 are not one commit, say
      so and state what that interval does.



**One clause is carried forward from the Branch-A plan** (deleted from this file; retrievable
at `ad489542` and `183d2a6c`) **because it is the sharpest thing in it and Branch C does not
retire it**: a live round reporting five terminal reviewers and
`run-attribution: ok` is **not sufficient**, because neither predicate inspects what was
*written*. A matcher that does not mean what was assumed would leave the SubagentStop path
capturing acknowledgements and still report green. **The content predicate is mandatory**: for
at least one reviewer, assert the captured artefact holds that reviewer's report bytes and not
an acknowledgement. Carried into Step 6.

## Code Changes

**Branch C.** The old before/after is retained beneath, because the call-site shape is the one
thing that genuinely survives the branch change.

### Before — SubagentStop hook, today
```perl
my $msg = $data->{last_assistant_message};    # the acknowledgement, in 22 measured instances
return unless defined $msg && !ref $msg;
my ($target, $family) = capture_report($data->{agent_type}, $data->{agent_id}, $msg);
```

### After — new PreToolUse hook
```perl
# Each failure is its OWN named cause. An earlier revision of this snippet wrote
# `return unless defined $msg && !ref $msg && length $msg;` — which collapses all
# four causes into one silent return, the exact collapse Step 3 forbids two
# paragraphs below it. The snippet is what gets transcribed, so it shows the branches.
my $ti = $data->{tool_input};
return warn_nonwrite('handback-no-tool-input')   unless ref $ti eq 'HASH';
my $msg = $ti->{message};
return warn_nonwrite('handback-no-message')      unless defined $msg;
return warn_nonwrite('handback-message-not-text') if ref $msg;
return warn_nonwrite('handback-message-empty')   unless length $msg;
return warn_nonwrite('handback-no-agent-id')     unless defined $data->{agent_id};

my ($target) = CWF::ReviewCapture::capture_report(          # signature unchanged
    $data->{agent_type}, $data->{agent_id}, $msg);
```

**`ref $ti eq 'HASH'` is not defensive padding**: `$data->{tool_input}{message}` **dies** rather
than naming a cause when `tool_input` is present but not a hashref, and a die inside the outer
`eval` is fail-**silent** — which NFR2 forbids even while FR7 requires fail-open.

**`$family` is not destructured**, because after Step 4 its only consumer (`:431`) is gone. An
earlier revision still took it here, which would have been a dead binding on day one.

**The roster gate is inside `capture_report` and must stay its first statement.**
`reviewer_and_family_from_agent_type($agent_type)` at `:312` is the **only** authorisation gate
on this path, and `c-` D12(a) makes it load-bearing: under a *tool-name* matcher every subagent
of every type reaches this hook as the **normal** case, so nothing may be read, logged or
written before it. Step 2's "bodies unchanged" carries it — **but a hook author reading Step 3
alone would not know a roster gate exists**, so it is named here and
`agent_type not on the roster` joins Step 3's cause-token list.

`capture_report`'s inputs are visibly unchanged — the argument that made the Branch-A diff
reviewable applies here too. What changed is **where `$msg` comes from**: a key that held the
report only when the model happened to end its turn with it, versus the tool input that *is*
the report. That is success criterion 3 discharged structurally rather than by selection rule.

The `length $msg` guard is not cosmetic: `c-` D12 and the robustness lens both require that an
empty `message` report its own cause rather than collapsing into "absent", and that a ref never
reaches the artefact as `HASH(0x…)`.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**The branch point is CLOSED — this section's deferral framing is superseded.** Branch C is
chosen (`c-` D11). Its cost is **accepted and itemised**, not deferred: a second hook, a
registration, a shared module, two new test files, a manifest entry with two entry shapes, and
the rename audit. The Branch-B deferral text is retained one paragraph below only because D5
remains the argued fallback if Step 0b's observation 0 or 2 returns negative.

*Superseded framing:* Branch B is a file parser inside a fail-open hook, which
`hooks-requirements.md` § "When to Use Hooks" flags as a case where a hook is not appropriate;
Branch C is a second hook plus registration, manifest entry and the design-alignment checklist.
*Both were owner decisions at Step 1's branch point; that point has passed.*

**Owner decisions that remain open, and they are NOT deferrals** — each must be answered before
the step that depends on it runs:
1. ~~**Step 4**: keep the block branch, or retire it.~~ **DECIDED: keep it.** Retirement is a
   scheduled follow-up gated on the missing-review problem being reliably fixed. FR7's bound had
   to be re-derived for two live hooks rather than declared structurally absent; that is now
   **done** (`e-testing-plan.md` TC-2H-4) and the result is no worse than today. The decision's
   real residue is different and larger: **both block arms are unreachable on the primary path**
   — see Step 4.
2. ~~**The `CWF::ReviewCapture` scope** — four helpers, or the whole block.~~ **DECIDED: the
   whole block, `ack_reason` excepted** (§ Primary Changes). Coupled to (1) as predicted, but
   the coupling runs the **opposite** way to the guess recorded here: an earlier revision of
   this line said retaining the block branch "argues mildly for the smaller scope". It argues
   for the larger one. Keeping the branch keeps `:427`'s `capture_report` call, so the sub has
   two callers on two hook fronts and the sharing justification is restored; the smaller scope
   would force either a duplicated write path or a reach-past into `read_existing`.
3. **If observation 4 is positive**: whether to take the `tool_input` rewrite, which closes
   success criterion 2 but changes what the parent receives.

**Corrected**: an earlier revision of this section deferred "whether
`cwf-agent-shared-rules.md` should soften 'end on your report'" as a *separate owner decision,
not part of this task*, pointing at a section that no longer carries that name. Under Branch C
it **is** part of this task and it is decision (1) above — the contract change follows the
behavioural choice rather than standing apart from it.

## Plan Review — implementation

Plan revision reviewed: `d8f4fa1360a8cb8a7763f4b9632d3311c8fdd52b`
Run key: `d8f4fa1360a8-1789986060`

**Four of five captures failed; one lens survived, so the round is not evidence-free.**
Instances #23–#26. `run-attribution: ok`. All five reviewers returned substantive reports and
between them found a safety hazard, an internal contradiction and the unexamined assumption the
whole branch rests on. Findings and dispositions are in each lens file's `# Author Response`.

### Security Review

**State**: error

error: capture preserved a 413-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Four findings plus a minor, all applied; see this lens file's Author Response. Notably: the probe step would have had an observe-only hook emit on the permission-decision channel during a live reviewer round, where a malformed object denies or rewrites a genuine hand-back.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/implementation/d8f4fa1360a8-1789986060/security.md`

### Best-Practice Review

**State**: error

error: capture preserved 862 bytes — a fragment rather than the bare acknowledgement, but still not the report. Four findings, all applied; see this lens file's Author Response. Notably: **observation 0** — nothing measured whether the `PreToolUse` matcher fires for `SubagentHandback` at all, and an empty sink would have been misdiagnosed as a missing `agent_id`.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/implementation/d8f4fa1360a8-1789986060/best-practice.md`

### Improvements Review

**State**: error

error: capture preserved a 417-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Seven findings, six applied and one deferred with a stated trigger; see this lens file's Author Response. Notably: the new module's justification is falsified by the plan's own Step 4, which leaves `capture_report` with one caller.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/implementation/d8f4fa1360a8-1789986060/improvements.md`

### Robustness Review

**State**: error

error: capture preserved a 415-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Seven findings, all applied; see this lens file's Author Response. Notably: retiring the block branch deletes the only trigger for asking a verdict-less reviewer to correct itself, and ~10 existing block assertions go red against one budgeted amendment.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/implementation/d8f4fa1360a8-1789986060/robustness.md`

### Misalignment Review

**State**: findings

Summary: a helper with no remaining caller is moved into the new shared module while the branch that used it is deleted; the new hook and new module have no test file named against a uniform per-hook/per-module test pattern; and three still-live obligations (the add-an-artefact audit checklist, a glossary edit, a reviewer-contract consequence) sit only inside blocks the plan labels superseded

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/implementation/d8f4fa1360a8-1789986060/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None. Both owner decisions are taken — Step 4's block branch is **kept** (retirement deferred behind a trigger), and the `CWF::ReviewCapture` scope is **the whole block, `ack_reason` excepted**. The D0 probe is discharged. One question is handed to `f-` rather than left open here: whether to move the Task 162 correction trigger to the PreToolUse hook, now that TC-2H-2 shows it no longer fires on the primary path.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**First pass** (superseded, and wrong in its central claim): recorded Steps 1b–5 as blocked
because "the probe cannot fire in its authoring session". It could, and it did — the
registration had landed at the start of that same session, and the probe fired roughly eleven
hours later. Step 0 (red run and baseline) and Step 1a (probe apparatus) were genuinely
complete.

**Second pass.** The old Step 1 is **discharged**: the probe fired, all six questions are
answered, and its record is in `c-` § MEASURED. Branch A is dead; Branch C is chosen. This plan
is rewritten around it — Steps 0a–6 replace the Branch-A sequence, and § Files to Modify grows
from one production file to four, because `c-`'s claim that `capture_report` was reusable
"unchanged" was false and the extraction it forces was invisible until the design round.

§ Ordering's warning that Step 1b would re-enter the design phase **was correct and it
happened** — it cost two full five-lens rounds, and those rounds changed the design materially
rather than rubber-stamping it. That is the warning working, not the warning being wrong.

**The round-2 review then found three classes of defect in the rewrite itself**, none of which
were visible from inside it: a **safety hazard** (observation 4 would have written on the
permission-decision channel during a live reviewer round), an **internal contradiction** (the
module justified by sharing a gate that Step 4 leaves with one caller), and an **unexamined
premise** (nothing measured whether the `PreToolUse` matcher fires for `SubagentHandback` at
all — the assumption the entire branch rests on). Two owner decisions are now open and named
rather than absorbed: Step 4's block-branch fate, and the module's scope.

## Lessons Learned

**An ordering constraint recorded in prose does not reorder anything.** § Ordering named the
session boundary and the task still ran aground on it — not because the boundary was real (it
was not), but because naming a constraint is not the same as arranging the work around it.
This revision applies the fix structurally: the registration change is **Step 0a**, it is the
only thing in its session, and Step 0b cannot start before it. A step ends a session; a
sentence does not.

**The plan asked for "a payload dump" and got shipped surface.** A hash-registered,
permission-recorded, opt-in hook with a manifest entry, a documentation section, three helper
edits and a 31-assertion test file. Each increment was justified by the sibling's precedent;
the aggregate was never put to the owner as a choice. **Where a plan step names an artefact
that the project's conventions will turn into shipped surface, the plan owes that fact up
front.** — This lesson stands unchanged and is the most transferable thing in the file.

**A plan can contradict itself across two sections and read fine in both.** § Files to Modify
justified the new module as "the only shape that lets two hooks share the monotonic gate", and
Step 4 — four screens further down — retires the second hook's write path, leaving
`capture_report` with exactly one caller. Neither sentence is wrong where it sits; together
they are incoherent. **The check that catches this is reading the plan as a whole against
itself**, not reviewing each section on its own terms, and it is what a fresh reviewer does
that an author revising in place does not.

**Coda, and it sharpens the lesson rather than softening it.** The contradiction was resolved
by the *other* section changing: decision (a) kept the block branch, which kept `:427`'s call,
which restored `capture_report`'s second caller and with it the sharing justification the
retirement had falsified. So the module's original rationale was right, then wrong, then right
again — and the open scope question it spawned had its **coupling direction recorded backwards**
("retaining the branch argues mildly for the smaller scope"; it argues for the larger).
**A cross-section contradiction does not tell you which section is wrong.** Naming the
dependency — "this rests on Step 4 retiring the write path" — is what makes the answer fall out
when the decision lands, and is cheaper than re-deriving it twice under pressure.

**"Cheap because it rides along" is where hidden costs go.** Observation 4 was scheduled as
"same hook, same round, costs nothing extra" — and it would have required an observe-only hook
to emit on the **permission-decision channel during a live reviewer round**, where a malformed
object denies or rewrites a genuine hand-back. In the task about losing reports. The phrase
that made it look free is the phrase that hid it; when a measurement is described as costless,
that is the moment to price it.

**A measuring instrument has its own failure modes, and they read as data.** The probe's
`CAPTURE_RECORD_MAX_CHARS => 8192` sits inside the 6928–8713-byte range of real reports, so
"is the message whole?" would have been answered by our own truncation in some cases and not
others. An instrument that clips exactly the thing being measured returns a wrong answer
confidently.

**Retiring a mechanism requires enumerating what it was for, not what it is called.**
Capture-then-block-re-emit was justified for retirement on the acknowledgement case. Its other
arm — `$REEMIT_REASON` at `:439` — is the only trigger in the system for asking a reviewer with
a verdict-less report to correct itself. One branch, two purposes, and only one was reasoned
about.

**And keeping a code path is not the same as keeping a capability — which only surfaced when
the tests were enumerated.** Decision (a) retained the branch; writing `e-`'s two-hook cases
showed Branch C makes **both** its arms unreachable on the primary path, because the block was
gated on a stop-time write that no longer happens. The branch survives as a matcher-miss
fallback — a real and arguably better justification than the precautionary one it was kept
with, but not the one recorded. **"Reachable how?" is a question a test plan forces and a
decision record does not**, which is an argument for writing the cases before believing the
decision.

**A file list is only as good as the question it was built from.** The superseded § Files to
Modify was assembled by grepping for `last_assistant_message`, which answers "which docs name
the payload field". The change that actually lands is the **writer moving**, and the grep for
that returns twenty files. Two entries were confidently wrong and two files were missing
outright — including the template that stamps the hook's name into every preserved report.
**Grep for what is changing, not for what you expect to find.**
