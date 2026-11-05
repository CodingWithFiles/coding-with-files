# Capture reviewer reports, not acknowledgements - Design
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment
- **Off-record evidence**: ad8bfbe3d159 Round 4b1e2adaa475-1789980792 ran; 5/5 captures took acknowledgements (defect under repair). Findings per lens Author Response; transcript paths in Plan Review block. Owner authorised.

## Goal
Define architecture and design decisions for Capture reviewer reports, not acknowledgements.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
[Design](../../.cwf/docs/workflow/workflow-steps/design.md) for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## D0 — The gate, and the acceptance conflict it currently carries

FR1 requires the source to be chosen on recorded evidence. That evidence does not exist yet,
and **AC1 names this file as the record's home**. So this design is, as it stands,
*provisional*: D4's candidate key list cannot be filled in, and Branch B survives only because
the probe has not run.

**This is a stated conflict, not a resolved one.** Task 243 § D0 is precedent for the
branch-shaped *form*, but 243's requirements did not name `c-` as the record's home and this
task's do. Deferring the probe to `d-` therefore misses FR1/AC1 as written, and it keeps alive
a whole contingency branch that running the probe would delete. The probe's technique is an
**open owner decision** (below), which is why the design stops here rather than choosing.

### What is already known, so the probe measures only the delta

- **Task 239, Step 1** (`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:36-44`):
  `SubagentStop` fires for a backgrounded subagent; `agent_type` carries the launcher's
  `subagent_type` verbatim; `last_assistant_message` then carried the **full** report; the
  event has **no** `updatedToolOutput`.
- **`.cwf/docs/workflow/stop-hooks-framework.md`** documents three payload fields —
  `agent_type`, `last_assistant_message`, `stop_hook_active` — plus `agent_id` from Task 273.
  Four fields are *used*; the full key set has never been enumerated.
- **The curated corpus** documents the event and its agent-type matcher, but nothing about the
  payload, the exit-code contract or the decision protocol.

`last_assistant_message` carrying the report was true when measured. What changed is that the
harness gained a hand-back channel, so a reviewer's turn now routinely ends *after* the report
rather than *with* it.

### D0 probe — six questions, not one

1. The complete top-level key set of the `SubagentStop` stdin payload in this build.
2. Whether the handed-back report text is present under any key other than
   `last_assistant_message`.
3. **Per-key provenance**: for each key, who authored its content — this subagent's own
   assistant turns, tool results, user/prompt text, or harness-inserted text. D4's
   admissibility rule turns on this, so key/type/length alone is not a sufficient record.
4. **Whether the payload carries any ordering or recency information** over the candidates.
   `JSON::PP` decodes to a plain hashref, which has **no key order**, so if the answer is "no"
   then "most recent" is undefined and D4 degrades to a fixed precedence (see D4).
5. **The key set for each of the three stop shapes**, not one: the first hand-back stop, the
   post-block re-emit stop (changeset family only), and the plan-family stop. The plan family
   is where every measured loss has occurred, including both of this task's own rounds.
6. **Branch C's feasibility** (below): whether a subagent-side `PreToolUse` payload on the
   hand-back tool carries `agent_id`. Without it, ledger attribution has no input and FR5
   fails — so this one question decides a whole branch and costs nothing to ask in the same run.

**Record format** (FR1): structural only — keys, value types, lengths, provenance,
presence/absence. Fences neutralised; session/transcript/cwd elided or repo-relative. The raw
dump goes to `CWF::Common::scratch_dir($num)` per
[tmp-paths](../../.cwf/docs/conventions/tmp-paths.md) — **never** a hand-rolled `$TMPDIR` path
(Task 229) — and never enters git.

### Probe technique — preference order, and the owner decision

Stated as an order because it is a security ordering, not a convenience one. Running the
shipped hook in modified form converts an enforced integrity check into a convention for the
probe window, and that window covers **every reviewer stop in any concurrent session**, not
just the probe's own.

1. **A probe hook matched to a throwaway agent type.** Touches no shipped control. Costs a
   registration and a session boundary.
2. **A separately registered probe hook** alongside the real one. Same, slightly wider.
3. **Instrumenting the registered hook** — only with a recorded reason. Hook scripts reload at
   exec time so this needs no session boundary
   (`implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/f-implementation-exec.md:46-70`),
   but it runs a hash-recorded `0500` control modified, turns `cwf-manage validate` red, and
   leaves the guard's blocking behaviour unverified while it is in place.

**If 3 is taken**: the window is bracketed by a recorded `cwf-manage validate` before and
after, the hook is restored byte-exact, and **no real review round may be closed on evidence
captured during it**.

**RESOLVED — technique 1/2 was taken.** Options 1 and 2 both need a `settings.json`
registration, which is owner-controlled; option 3 modifies an integrity-checked control. The
probe ran as a **separate, opt-in, default-false, roster-matched hook with an EUID-derived sink
outside the repository tree** — no integrity-checked control was run in modified form, so
**the probe restore gate in § Validation is not owed**. Recorded explicitly because that gate is
conditional on technique 3 and an unnamed technique leaves nobody able to tell whether it
applies.

### Outcomes

- **Branch A — the report is payload-reachable.** The fix is local to the hook's input
  selection (D3/D4). No new path, no new file format, no change to what reviewers are or hold.
- **Branch B — it is not.** A bounded transcript read (D5), carrying a dependency this project
  has rejected once on the record.
- **Branch C — capture at hand-back instead of after it** (D6). Conditional on probe question 6.

**Not a branch: reviewer-as-producer.** Closed by FR9 — see D1.

### MEASURED — the gate fired, and both open questions are now answered

**Branch A is dead.** A five-reviewer round with the SubagentStop payload recorded beside each
stop produced five records, 10099 bytes. Fifteen top-level keys: `agent_id`,
`agent_transcript_path`, `agent_type`, `background_tasks`, `cwd`, `effort`, `hook_event_name`,
`last_assistant_message`, `permission_mode`, `prompt_id`, `scratchpad_dir`, `session_crons`,
`session_id`, `stop_hook_active`, `transcript_path`. **Exactly one key carries free text**, and
in five of five records it held the acknowledgement, not the report: 358, 17, 17, 17 and 330
bytes. No other key holds the report under any name. The cheap fix does not exist.

**Question 6 is answered, and it does not kill Branch C — it makes it the strongest branch.**
Two independent measurements, neither requiring a new session:

1. **The tool's registered name and payload shape**, read from this task's own five subagent
   transcripts at `<session>/subagents/agent-<id>.jsonl`. The tool is **`SubagentHandback`**,
   called **exactly once** per reviewer, and its `tool_input` has **one key, `message`**,
   carrying **the report itself** — 6928, 8536 and 8713 bytes across the sampled reviewers.
   D6's claim of "no selection rule at all" is therefore not an aspiration: the report is the
   whole of the tool input, by construction.
2. **Whether a subagent's PreToolUse payload carries `agent_id`** — already measured first-hand
   by Task 241 and recorded at
   `implementation-guide/241-feature-multi-check-pretooluse-hook-plugin-architecture/f-implementation-exec.md:124-132`:
   `agent_id` and `agent_type` are **present on a subagent tool call and absent on a
   main-agent one**, alongside `cwd`, `session_id`, `tool_input`, `tool_name`, `tool_use_id`,
   `transcript_path` and others. FR5's ledger attribution therefore has its input.

**The residual inference, named rather than glossed.** Task 241 measured `agent_id` presence on
**`Bash`** tool calls. That it holds for `SubagentHandback` is an inference — a strong one,
since `agent_id` is subagent context attached to the payload rather than anything tool-specific,
and the SubagentStop payload carries it too. It is nonetheless an inference, and per NFR3 it is
**pinned by a runtime assertion, not assumed**: the hook abstains with a named cause if
`agent_id` is absent. D11 records the confirming measurement as the first implementation step.

## Key Decisions

### D1 — Reviewer-as-producer stays closed (FR9)

Closed by `implementation-guide/243-feature-reviewer-writes-its-own-report/c-design-plan.md`
§ D0's three verified findings (64 KiB `CWF::ToolCheck` cap vs. allow-on-match AgentScope;
rules carry no `agent_type`; checked-in layer capped at `observe`). The mechanism that shipped
instead — capture-then-block re-emit — is the one now failing, so this task repairs 243's
Alternative A rather than reopening its Alternative B.

**Decision**: reviewers stay read-only. This design grants no write capability, so FR9's
location/provenance/verdict clauses and AC8 stay **unreached**. Reopening needs a recorded
owner decision plus discharge of all three findings and reconciliation with
[subagent-tool-selection](../../.cwf/docs/conventions/subagent-tool-selection.md).

### D2 — The hook stays the writer; neither consumer changes

Per FR6. The producer does not move, and the bytes at the path are still a reviewer's report,
so `security-review-classify` and `review-report-preserve` are **untouched**. Stated
positively so `d-` does not go hunting for consumer edits that are not there.

### D3 — The change is one function in front of an unedited `capture_report`

**Superseded by D11 in its placement, upheld in its principle.** The "unedited
`capture_report`" half is exactly what Branch C keeps, and for the same reason: FR5's three
properties stay pinned by their existing tests. What moves is *where the caller lives* — a new
PreToolUse hook rather than a selection function inside the SubagentStop one. The diagram below
describes Branch A and is retained for the reasoning, not as the shape being built.

```
stdin payload ─► select_report_text(payload) ─► $msg ─► capture_report (unchanged)
```

Everything `capture_report` does — roster validation, marker read, ledger attribution, scratch
resolution, path formation, newline assertion, the three-way `read_existing`, the cross-round
overwrite licence, the monotonic gate, the atomic write — is untouched. **That is the point of
the shape**: FR5's three properties are preserved by not being edited, so their existing tests
stay meaningful instead of being rewritten to match a new mechanism.

### D4 — The selection rule (FR3)

**NOT REACHED under D11's Branch C — there is no selection rule, because there is nothing to
select from.** `SubagentHandback`'s `tool_input` has a single key whose value is the report.
FR3's three cases (multi-candidate, no-candidate, quoted-block) do not arise: they are
properties of a candidate *set*, and the set has one member by construction. This is the
single largest reason Branch C won D11's argument, and it is worth stating as a decision rather
than as an omission — a later reader finding no selection rule should find out why, not assume
it was forgotten. Retained in full below because it binds the D5 fallback.

**Admissibility comes before ordering, and it is the load-bearing half.**

**(1) Provenance bound.** A candidate is admissible only if it was authored by **this
subagent's own assistant turns**. Any key carrying tool results, user or prompt text, harness
-inserted text, or raw transcript spans is excluded **on provenance, regardless of what it
contains**. This is not a refinement of the injection bound — it is the difference between
capturing a reviewer's report and capturing something the reviewer merely *read*. Reviewed
content routinely ends in a fenced `cwf-review` block: every preserved report does, and this
task's own `plan-reviews/` tree is full of them. Without this bound, a verdict the reviewer
never authored could be written, preserved and committed as that reviewer's report.

The excluded keys are named by name in `d-` from probe question 3, and the exclusion is by
key, not by inspecting the text.

**(2) Type bound.** A candidate is admitted only if it is a **defined, non-ref scalar** — the
generalisation of today's single `!ref $msg` guard, applied per candidate. A structured value
is **skipped, never coerced**: stringifying a hashref would capture `HASH(0x…)` as the report.
A key whose value is structured requires its extraction path named explicitly in `d-` and
type-checked at each hop.

**(3) Ordering.** Among admissible candidates, prefer the one **earlier in a fixed key
precedence** declared in the hook, justified from the probe and documented with its reason.
`JSON::PP` yields a plain hashref with no key order, so unless probe question 4 finds explicit
ordering, "most recent" is undefined and a precedence is what the rule actually is. Writing it
as a precedence keeps the hook free of judgement (a two- or three-entry list, not an N-key
scan) and gives NFR3's drift assertion a named key to assert on.

Answering FR3's three required cases:

- **(a) Two or more admissible verdict-bearing candidates.** The precedence decides.
  **This is an intra-payload tie-break only.** *Correction to an earlier draft of this design*:
  it is **not** "the same direction the monotonic gate encodes". The gate writes only when
  on-disk classifies `error` **and** incoming classifies non-`error` (hook `:388-389`), so
  verdict→verdict is always **refused**; Task 162's correction lands only because the first
  capture was verdict-less. Inter-stop arbitration stays that unchanged gate. Asserting both
  directions is how an implementer ends up relaxing the gate — which re-opens Task 277's
  destruction case *and* unbounds the chain (D7).
- **(b) No admissible verdict-bearing candidate.** Fall back to `last_assistant_message`:
  today's behaviour, today's `error`, today's re-emit block. Adds recovery where there was
  none; removes none where there was some. **Distinct from key absence — see D9.**
- **(c) A verdict block quoted inside reviewer prose.** Out of this rule's reach by
  construction: `classify_message` owns within-message parsing (last-block-wins); selection
  composes over whole candidates, never spans inside one.

**Residual risk, named**: the artefact slot locks on the first non-`error` capture, so a
mis-selection is **irreversible for the round**. Detection signal is the existing
`capture refused: … is not an upgrade` diagnostic. A test must show a quoted-block candidate
does not outrank the real report.

### D5 — Branch B: bounded transcript read — NOT TAKEN, retained as the argued fallback

**Status: rejected in D11 on measured costs.** Reachable only if D11's `agent_id` confirmation
fails and no other correlation handle exists. The constraints below are the five lenses'
output from the requirements round and bind *if this branch is ever entered* — they are kept
so the fallback does not have to be re-derived under pressure:

- **Anchor**: `getpwuid($>)`-derived home, project segment from `find_git_root()`, never
  `$ENV{HOME}` and never the payload's `cwd`. Narrowed to this project's transcript directory,
  not `.claude/projects/` at large.
- **Composition**: `path_contained` resolves through `Cwd::abs_path` and the file is then
  reopened, where `O_NOFOLLOW` guards only the final component. The resolve-then-open ordering
  must be stated, not assumed to compose.
- **Provenance**: `owned_and_private` is a precondition only and proves nothing here; identity
  is carried by correlating the record's `agentId` against the payload's `agent_id`.
- **Candidate set**: assistant-authored records of this agent only, filtered by record shape
  *before* any content is examined. Tool-result, prompt-snapshot and hook-attachment records
  are excluded structurally.
- **Source**: `agent_transcript_path` only; `transcript_path` is never a fallback.
- **Read**: record-wise iteration with bounded resident memory and a bounded per-record length
  and record count — not a whole-file byte cap.
- **Reconciliations owed**: `.cwf/docs/glossary.md:505-510` (rejected alternative) and
  `.cwf/docs/fork-prompt-cache.md:81-92` (automation fence).

Original text follows.

Inherits D1–D4 and adds four costs to argue, not assume — the first three per FR8/NFR1, the
fourth raised at design review:

- An undocumented file format, rejected once already for attribution in
  `subagentstart-changeset-review-ledger`. The precedent does not transfer automatically —
  there a strictly better alternative existed — but it must be argued.
- A path from the payload: canonicalise, `CWF::Common::path_contained`, `O_NOFOLLOW`.
- A bound exceeding the largest observed report by a stated margin; hitting it is reported,
  never silent; a truncated trailing record fails open.
- **A per-record provenance filter.** A transcript is the mixed-provenance source: a tail read
  spans assistant turns, tool results and user turns indiscriminately, so D4(1) must be applied
  by parsing to records and filtering to this `agent_id`'s assistant records **before** any
  candidate is formed — not by scanning the window's text. **If the format cannot support that
  filter reliably, that is an argument against Branch B**, and D5 must be argued against
  Branch C rather than against nothing.

### D6 — Branch C: capture the report as a tool input at hand-back

Raised at design review and not previously enumerated. The report exists as an **input to the
hand-back tool** before the turn ends, so a `PreToolUse` hook matched to that tool would see
the report by construction rather than by a selection rule.

- **Not Task 234's retired interceptor**, which fired parent-side on the `Agent` launch stub.
  This fires reviewer-side on the reviewer's own tool call.
- **Evidence it can fire inside a subagent turn**: the reviewers' bounded Bash is enforced by
  `pretooluse-bash-tool-check` through `CWF::ToolCheck`'s agent-scope layer, which demonstrably
  applies to reviewer subagents today.
- **Unconfirmed, and question 6 of the probe**: the tool's registered name, its payload shape,
  and whether it carries `agent_id`. **Without `agent_id`, FR5's ledger attribution has no
  input and this branch dies.**
- **Against Branch B**: strictly better if it holds — no undocumented format, no path from the
  payload (FR8 unreached), no growing-file bound (NFR1 unreached), no selection rule at all.
- **Against Branch A**: strictly worse — a second hook and a second registration, where
  Branch A changes one function.

**Decision**: if Branch A holds, record C as considered-and-unnecessary. If the probe returns
Branch B, C is the alternative B must be argued against.

### D11 — RESOLVED: Branch C is taken; Branch B is rejected on its costs

The probe returned Branch B, so by D6's own disposition B had to be argued against C. **B loses
that argument, and it is not close.** Both open questions in D6's bullet list are now measured
(see § MEASURED), so this is a decision on evidence rather than on preference.

**What Branch C costs — stated first, so the comparison is not rigged.**
- A second hook and a second registration, and a `PreToolUse` registration genuinely does need
  a fresh session (unlike this task's earlier, mistaken, fresh-session claim — that one
  concerned an *already-registered* hook, which is why it was wrong).
  **A cheaper host exists and was rejected on merit, not overlooked.** `pretooluse-bash-tool-
  check` is a plugin host whose registered matcher is *derived* from the union of shipped
  plugins' `SCOPE` constants, so a `Plugin::HandbackCapture` with
  `SCOPE => ['SubagentHandback']` would reuse the existing script and its single registration
  entry — no new hook, no new session boundary. It loses on three counts: the plugin algebra is
  a **deny/abstain verdict** framework and capture is a *side effect*, not a verdict; a plugin
  inherits the per-plugin wall-clock budget and its **fail-closed** budget-exhausted path,
  which is exactly backwards for a fail-open recorder; and it would drag the artefact write
  inside the control whose 64 KiB cap already killed Task 243's Alternative B (D1). Separate
  hook wins — but the cost above is "a second hook **because** the cheaper host's algebra is
  deny/abstain and its budget is fail-closed", not an unqualified second hook.
- **`CWF::ReviewCapture` — a new hash-registered file**, and a refactor of a `0500` control.
  Omitted from an earlier revision of this list, which stopped at "a second hook and a second
  registration".
- The capture fires *before* the tool runs, so what is recorded is the report the reviewer is
  handing back, not a completed hand-back. **This is NOT costless, and an earlier revision
  claiming it was "strictly more robust" was wrong.** The artefact slot locks on the first
  non-`error` capture (the monotonic gate refuses verdict→verdict, per D4(a)). Under
  SubagentStop the hook could only ever see the reviewer's *terminal* state; under PreToolUse
  it sees **every** `SubagentHandback` call, so a verdict-bearing **early or mistaken**
  hand-back permanently jams the slot against the real report that follows. "Exactly once per
  reviewer" is measured at n=5 on well-behaved runs — an observation, not a structural
  guarantee — and the agent contract's own correction/re-emit path explicitly contemplates a
  second hand-back.
  **Disposition: recorded as a named residual risk, not designed away.** Its detection signal
  is the existing `capture refused: … is not an upgrade` diagnostic, the same pattern D4 uses.
  The alternative — last-handback-wins — would require relaxing the monotonic gate, which D7
  step 2 depends on and Task 277 exists to protect. `e-` drives a two-hand-back case and
  asserts the refusal is visible rather than silent.
- **Two inferences, not one, and both are pinned rather than assumed.** (a) `agent_id` on
  `SubagentHandback` specifically — Task 241 measured it on `Bash`. (b) **That the hook's stdin
  carries `message` whole and unmodified** for a report at the top of the observed size range.
  § MEASURED read those sizes from the *transcripts*, not from a PreToolUse hook's stdin, so
  payload fidelity is measured nowhere yet. This is the same class of unnamed assumption this
  file's Lessons Learned already records, and the failure mode is specific: truncation removes
  **the verdict block first**, because it is the last element of every report — which is this
  task's own bug with the verdict missing. Both are confirmed in the first
  implementation step below, asserting captured length equals handed-back length; if the hook
  cannot tell, it reports rather than capturing silently.

**The confirming first implementation step — four observations, one round, zero extra cost.**
All four are read off the same armed PreToolUse capture on a single reviewer round:
1. Does the `SubagentHandback` payload carry **`agent_id`**? (Task 241 measured it on `Bash`.)
2. Does stdin carry **`message` whole** for a report at the top of the observed range?
3. **Where does a STDERR line written from this hook actually go** — the owner's terminal, the
   reviewer's own context, or nowhere? D12(b) turns on this.
4. **Can a PreToolUse hook rewrite `tool_input` before the tool runs?**

**Question 4 could close FR4's byte clause, and it is currently unmeasured.** The Constraints
section states that no branch reduces parent-visible bytes because `SubagentHandback`'s
`message` reaches the parent whatever the hook does. **That is an assumption about the harness,
not a measured fact** — and stating it as a property is the same over-reach this task's Lessons
Learned already records once. Searching this tree finds only `permissionDecision` /
`permissionDecisionReason` on the PreToolUse output channel; no `updatedInput`-style rewrite is
used anywhere, which is evidence of *absence of in-tree use*, not evidence the capability is
absent.
**If a rewrite is possible, Branch C delivers BOTH owner-named properties with no additional
parts at all** — same hook, same payload, `message` replaced by `report written to <path>`
after capture, and the measured ~47 KB/round overshoot closes. **If it is not, one line of
record closes the question for good** and the owner decides on evidence rather than assumption.
Either way it is one extra observation in a round already scheduled, and writing off half an
owner-named deliverable without asking is the larger step.

**What Branch B costs — every one of these measured or verified this round, not speculated.**
- **A containment anchor with no legitimate derivation in-tree.** All four existing
  home-derivation sites use `$ENV{HOME}`, which FR8 forbids; the only permitted derivation
  (`getpwuid($>)`) has no precedent here, so the sibling a developer clones is the prohibited
  one. This task has already made exactly that mistake once against FR8.
- **A provenance control that proves nothing.** The anchor is `drwx------` with every `*.jsonl`
  `0600` under umask `0077`, so `owned_and_private` is uniformly true across the whole
  candidate space — and its own header states it is *"NOT SUITABLE FOR $HOME OR ANY PATH THE
  PROGRAM DID NOT CREATE"*.
- **A candidate set contaminated with foreign verdict blocks.** Measured: 4, 7, 8 and 12
  `cwf-review` fences per transcript, across at least three record kinds — including
  `prompt_snapshot` attachments that, for a plan reviewer, contain *a prior round's preserved
  report, verdict block and all*. A mis-selection is committed byte-exactly by
  `review-report-preserve` and then served to the next phase as a trusted `prior_lens_review`.
- **A read bound with no good size.** Transcripts sampled 333490–958771 bytes, with the report
  at lines 110–121 of 124 — so a front-anchored cap loses it outright and a rear-anchored one
  can cut it mid-body, fail-open, which *is* this task's bug with a louder failure mode.
- **A dependency on an undocumented format that this project rejected once on the record**
  (`.cwf/docs/glossary.md:505-510`), and that collides with a standing fence forbidding
  automation from emitting transcript text (`.cwf/docs/fork-prompt-cache.md:81-92`).
- **A step change in hook complexity** against R3, pushing the hook past what the
  best-practice corpus says belongs in one.

**The decisive framing.** Branch C does not *mitigate* those six costs — it **never incurs
them**. There is no path from the payload, so FR8 is unreached. There is no file to read, so
NFR1's bound is unreached. There is no candidate set, so FR3's selection rule and NFR4's
scanning clause are unreached. `tool_input.message` *is* the report. Four requirements and two
acceptance criteria written this round for Branch B become inert.

**Decision: Branch C.** `subagentstop-changeset-review-capture`'s selection defect is fixed by
moving capture to a `PreToolUse` hook matched on `SubagentHandback`, which receives the report
as its tool input. **Branch B is retained in D5 as the documented fallback** — reachable only if
the `agent_id` confirmation fails *and* no other correlation handle is available — carrying
every constraint the five lenses established. It is not deleted, because a fallback that has
been argued is worth more than one that has to be re-derived under pressure.

**What this removes rather than adds — the R3 dividend, now with its gate.** Capture-then-
block-re-emit exists *because* the old mechanism could not see the report. Branch C can, so
the block/re-emit path is no longer needed for correctness. D7's coupled loop bound and
`stop_hook_active` reasoning both simplify, and the acknowledgement that started all of this
stops being load-bearing.

**DECIDED HERE, not deferred to `d-` — because the two options are not equally defensible.**
An earlier revision said "`d-` determines how much of that machinery is retired versus left
inert; both are defensible". That was wrong, and three lenses said so for the same reason:

- **The SubagentStop capture is retained as the drift detector.** `SubagentHandback` is an
  **undocumented harness tool name, measured once, in one build, across five samples**. If it
  is renamed, split, or the registration drifts from the `cwf-hook-matcher:` directive, a
  PreToolUse hook matched on it is **never invoked at all** — no cause token, no
  `warn_nonwrite`, no capture, nothing. That is *strictly worse* than the key-absence failure
  D9 was written to prevent, which at least runs the hook and names a cause. It is the same
  silent-loss class as the bug under repair, restored by the fix for it. The SubagentStop hook
  is the only thing that still fires at the end of a reviewer's turn, so it is the only place
  that can observe "the PreToolUse path should have written and did not".
- **What is retired is its block/re-emit branch only.** Absence-detection, the per-cause
  diagnostics and `foreign-run` attribution survive; the loop machinery goes. The R3 dividend
  is therefore claimed against a subtraction that is actually made, not against one deferred.
- **A new cause token joins D9's vocabulary** (`absent`, `expired`, `legacy`, `malformed`,
  `foreign-run`): the SubagentStop path finding no artefact, or one still acknowledgement-
  shaped, at a point where the PreToolUse path should have written. **A capture that never
  fired must stay distinguishable from a reviewer that never reported** — that distinction is
  FR5's absence-detectability property, and the matcher-miss case is the new way to lose it.
- **Retirement of the SubagentStop path is a later task**, gated on at least one live
  five-reviewer round measured green through the new path.

### D12 — Security posture for Branch C (FR4(a–e), NFR4)

**D8 was written for Branch A and is not re-derived by proximity.** It still names D4(1) as
"the actual control" — which D11 marks NOT REACHED — and still concludes that Branch A's lack
of a payload path is "a reason to prefer it". Branch C deletes Branch B's whole attack surface
(payload-derived path, transcript read, mixed-provenance candidate set) rather than mitigating
it, which is a genuine security win. But it adds surface of its own, assessed nowhere until
now. D8 stands as the Branch-A/B record; this is the posture for what is being built.

**(a) The tool-name matcher inverts a premise `capture_report`'s own code rests on.** The hook
comments at `:44-45` justify the silent return for a non-roster `agent_type` by saying the
matcher routes other subagents here "only if a registration has drifted". Under Branch C that
premise is **false by design**: the matcher is a *tool* name, and PreToolUse matchers cannot
express agent type, so **every subagent of every type in every session** reaches this hook with
its full `message` as the normal case — including a general-purpose agent that has just read a
credential file. This task's own probe hook narrowed its matcher to the ten-name reviewer
roster precisely to exclude that. Branch C takes the widening.
**The control, named because a widening needs one**: `capture_report`'s in-file roster
re-validation (`reviewer_and_family_from_agent_type`, `:312`) is the gate, it runs **first**,
and **nothing is read, logged or written before it**. The widening is judged acceptable on that
basis. The in-code "only if a registration has drifted" rationale is **updated in the same
commit**, or a later reader trusts a premise that no longer holds.

**(b) stdout is a permission channel and silence is a security invariant, not tidiness.** A
PreToolUse hook's stdout is parsed for `hookSpecificOutput.permissionDecision` — used in-tree
by `pretooluse-planning-write-guard:47-50` and `pretooluse-bash-tool-check:325-328`, and
`CWF::ToolCheck.pm:517` records that the model reads `permissionDecisionReason` as
authoritative tool feedback. **An "observe-only" hook that prints anything JSON-shaped becomes
a tool gate.** Both payload-capture siblings already make this explicit ("Nothing on stdout or
stderr on ANY path"). **Contract: stdout is empty unconditionally, on every path, including
every error path.**
**The `warn_nonwrite` decision, taken rather than inherited**: `capture_report` calls it
(`:149`) and it prints `[CWF] WARNING:` to STDERR on six paths. Under a PreToolUse caller
inside the reviewer's turn, that destination is **not the owner's terminal** as it was at
SubagentStop — it is plausibly the reviewer subagent's own context, which is both invisible to
the owner and a context cost inside a bounded reviewer. NFR2 requires the failure be visible in
the turn it happens, and fail-open must not become fail-silent. **`.cwf/changeset-review-
capture.log` is therefore the load-bearing record under this caller**, and the STDERR line's
destination is one of the measurements in D11's confirming first step.

**(c) FR4(d) — no environment variable gains path authority, stated rather than inherited.**
Constraints currently binds this to the *probe's* dump only. The new hook derives its scratch
path via `CWF::Common::scratch_parent()`/`scratch_dir()` — **never `$TMPDIR`, never `$HOME`**.
Stated explicitly because this task has already made exactly this mistake once by cloning a
sibling's `state_dir` (Lessons Learned), and because the payload-capture sibling needed a
dedicated header paragraph to avoid repeating it. Proximity is not a control.

**(d) Provenance is at its strongest here, and that is worth recording.** `tool_input.message`
is the subagent's own authored tool call — the narrowest provenance available, and it answers
by construction the question D4(1) needed a rule for.

### D7 — Loop safety, re-derived (FR7)

**Re-derived again under D11, and the bound gets stronger, not weaker.** A `PreToolUse` hook
that never blocks cannot form a stop-block-re-emit chain at all: it captures and exits 0, the
tool proceeds, and there is no second invocation to bound. `stop_hook_active` is not consulted
because no stop decision is taken. FR7's requirement that the bound be *re-derived rather than
inherited* is therefore met by the strongest available argument — the loop is structurally
absent, not merely bounded.

**The one thing `d-` must check rather than assume**: whether the existing SubagentStop
capture, left in place, can still fire and still block on the same round. If both hooks are
live, the SubagentStop path would find the artefact already written by the PreToolUse path and
refuse as a non-upgrade under the existing monotonic gate — which is the correct outcome and is
the same mechanism step 2 below relies on. That interaction is a test case, not an assumption.

The Branch-A derivation follows, retained because it binds the D5 fallback.

The bound is a coupled pair: `stop_hook_active`, and "block only behind a capture that wrote".
D3/D4 relax **neither** — the block still fires only behind a write, and the monotonic gate
still decides writes. Re-derived because selection changes *what* is written, not *whether*:

1. Reviewer hands back report R, ends with acknowledgement A. Selection picks R → capture
   writes R → block fires with the acknowledgement reason.
2. Reviewer replies A′. Selection still picks R → capture attempts R → on-disk already holds
   R's verdict → **not an upgrade** → refuse → **no write → no block.** Chain ends.

At most two blocks, `stop_hook_active` never consulted — the bound TC-M5 measures today,
reached by the same argument. **Step 2 depends on verdict→verdict being refused**, which is
exactly why D4(a) must not be read as licence to relax that gate.

The new failure mode to test is the opposite of a loop: selection re-picking an
already-captured candidate must be a **refusal**, not a rewrite.

### D8 — Security posture (FR4(c), FR8, NFR4)

- **The candidate set's bound is provenance, not count.** An earlier draft bounded it by
  saying only the classifier inspects a candidate and no candidate reaches a path, a shell or a
  block `reason`. That omits the sink that matters: **the selected candidate is written to the
  artefact and byte-exactly committed** by `review-report-preserve`, where later reviewers and
  the REDUCE read it. The classifier is the selector, not a containment boundary. D4(1) is the
  actual control.
- With D4(1), the widening is from one text to the small set of **this subagent's own**
  assistant texts — same provenance as today's single input, more of them.
- Block reasons stay fixed literals; `ack_reason`'s sole interpolation stays the hook-derived
  `$target` with its newline assertion. **Keep that invariant named in the hook header** when
  D7's derivation is rewritten, so a future reader does not reuse the reason-building pattern
  with a payload-derived string.
- Branch A introduces **no path from the payload at all** — a reason to prefer it beyond cost.
- The probe record cannot plant a verdict block (FR1, structural + fences neutralised).
- Symlink discipline, `0600`, and "could not tell never collapses into absent" live inside
  `capture_report` and are untouched by D3.

### D9 — Key absence is a named cause, distinct from "no verdict" (NFR2, NFR3, FR5)

Without this, a harness key rename degrades silently into D4(b)'s fallback — **today's bug,
restored, with no diagnostic**, and an `error` artefact indistinguishable from a reviewer that
never reported.

- **Every named candidate key absent** → a distinct cause token alongside
  `absent`/`expired`/`legacy`/`malformed`/`foreign-run`, emitted through `warn_nonwrite`
  (`[CWF] WARNING:` + the capture log), then fall open to `last_assistant_message`.
- **Candidates present, none verdict-bearing** → D4(b), no new diagnostic.
- Any failure *inside* selection routes through `warn_nonwrite` before the fallback. A die
  swallowed by the hook's outer `eval` would be fail-**silent**, which NFR2 forbids even while
  FR7 requires fail-open.

This is also FR5's "restate what a missing artefact means": under a widened candidate set,
missing additionally means *no admissible candidate*, and the closure gate reads that as
evidence-free exactly as it reads `capture-absent`.

### D10 — Documentation homes (FR10)

| File | What becomes wrong |
|------|--------------------|
| [stop-hooks-framework](../../.cwf/docs/workflow/stop-hooks-framework.md#subagentstop-hooks) | "writes `last_assistant_message` verbatim"; the payload field list |
| [security-review](../../.cwf/docs/skills/security-review.md#capture--subagentstop-one-path) | same claim, stated again — **missed in the first draft** |
| [glossary](../../.cwf/docs/glossary.md) — `acknowledgement`, `preserved report` | what the preserved artefact is derived from |
| [cwf-agent-shared-rules](../../.cwf/docs/skills/cwf-agent-shared-rules.md) — "What happens to your report", "If you are asked to re-emit" | what a reviewer is promised about its report |
| the hook's own header | the coupled-loop-bound argument (D7 replaces the derivation) |

**RE-DERIVED FOR BRANCH C — the table above was Branch-A-scoped and was wrong in both
directions.** Under Branch A the writer stayed `subagentstop-changeset-review-capture`, so
every document naming the hook or the event stayed true. Under Branch C the writer *moves*,
which is the same class of change as a rename — so the rename-audit procedure applies, and a
hand-list does not substitute for it. Audit run (`git ls-files`, excluding
`implementation-guide/`, for `subagentstop-changeset-review-capture`) — **20 files**, of which
these are contract homes this change falsifies and the table above omits:

| File | What becomes wrong |
|------|--------------------|
| `.cwf/docs/skills/plan-review.md:484` | names the hook as what writes the report — **recorded "unaffected" above, and that was wrong** |
| `.cwf/docs/skills/plan-review.md:761` | the preserved-report **header template**, stamping "captured by subagentstop-changeset-review-capture" into every artefact — including the ones this task's own reviewers are handed |
| `.cwf/docs/skills/best-practice-review.md:131` | same, **also recorded "unaffected" above** |
| `.claude/skills/cwf-implementation-exec/SKILL.md:120` | names the hook **and** the SubagentStop event as the writer — absent from the table entirely |
| `.claude/skills/cwf-testing-exec/SKILL.md:103` | same — absent from the table entirely |
| `.cwf/docs/tool-check-rules.md` (§ at `:397`) | where the PreToolUse hook family's registration and knobs are documented; gains the new hook, which is **not** knob-gated |
| `.cwf/docs/workflow/stop-hooks-framework.md:3` | its opening sentence enumerates the subagent-scoped hooks CwF ships; listed above only for the `last_assistant_message` claim, not for gaining a hook. It is also the **only** hooks-framework doc in the tree and is stop-hook-scoped — so it, or a sibling, must gain a home for documenting a PreToolUse capture hook, or FR10/AC9's audit scores a gap as complete |
| `.cwf/lib/CWF/Common.pm`, `.cwf/scripts/command-helpers/review-report-preserve` | reference the hook by name in comments/contract prose |

The two "unaffected" rows are the instructive ones: both **do** name the hook, and one of them
stamps its name into every preserved artefact. An audit by recall rather than by grep is how
that happens.

**Citation form**: these edits land inside `.cwf/docs/**`, which `CWF::Validate::SectionRefs`
scans, so they use markdown-link form per
[cross-doc-references](../../docs/conventions/cross-doc-references.md) — the `§ "Heading"` form
is retired (Task 253). This file's own citations are converted above.

**Vocabulary**: `candidate`, `candidate set` and `selection rule` stay **internal to the hook**
and are deliberately not glossary vocabulary — they name an implementation step, not a system
concept. Stated so the omission is a decision rather than an oversight.

**Contract consequence — restated for Branch C, and it is a larger change than the Branch-A
version claimed.** The paragraph this replaces said that under D3/D4 ending on an
acknowledgement was "no longer *wrong*", a preference rather than a correctness condition.
Under Branch C it goes further: the report is taken from the tool input, so **what the reviewer
says afterwards is irrelevant to capture entirely** — the re-emit contract in
`cwf-agent-shared-rules.md` § "If you are asked to re-emit" becomes largely **moot**, not
merely relaxed. That is a deliberate claim and it is stated as one.
**With one caveat that must travel with it**: because the monotonic gate only upgrades an
`error` artefact, a first hand-back carrying a valid-but-wrong verdict block locks the slot
against a corrected second one (D11's residual risk). So what § "If you are asked to re-emit"
can still promise a reviewer changes rather than simply disappearing, and that row is extended
rather than deleted.

## System Design

**Revised for Branch C (D11).** The Branch-A shape below — `select_report_text` in front of an
unedited `capture_report` — is superseded: there is nothing to select. What survives is the
half that mattered, `capture_report` untouched, which is still what keeps FR5's three
properties pinned by their existing tests rather than rewritten.

### Component Overview
- **`pretooluse-subagent-handback-capture` (new hook)** — matched on `SubagentHandback`.
  Reads `tool_input.message`; that *is* the report, so no selection, no ordering, no
  admissibility rule. Asserts `agent_id` present (NFR3) and abstains with a named cause
  otherwise. Fail-open, exit 0, never blocks the tool.
- **The transcript read, the containment anchor, the record filter — all absent.** Not
  simplified: never built. This is the R3 dividend D11 records.
- **`pretooluse-changeset-review-capture` (new hook)** — named into the
  `…-changeset-review-capture` family, **not** the `…-payload-capture` one. The latter are
  opt-in, default-off, knob-gated observe-only *recorders*; this is the production path that
  writes the artefact, and its sibling is `subagentstop-changeset-review-capture`. It is
  registered **unconditionally** and carries **no `tool-check.*` knob** — stated so `d-` does
  not clone the knob by association with the name.
- **`CWF::ReviewCapture` (new module) — the sharing mechanism, named because it is not
  optional.** Four of five design-round lenses found this independently. `capture_report` is defined **inside** the SubagentStop hook script at `:309`,
  alongside `warn_nonwrite` (`:146`), `ack_reason` (`:198`), `belongs_to_run` (`:237`) and
  `read_existing` (`:283`). **No module in `.cwf/lib/CWF/` holds any of them.** An earlier
  revision of this design said "`capture_report` (unchanged)" and called the new hook "a caller
  of proven code" — **there is nothing to call**, and that claim was wrong. The three available
  shapes are: extract to a module; `do`/`require` the hook script (which would run its
  top-level stdin read and `exit 0` — it is a script, not a library); or duplicate it (two
  capture paths that drift). **Only extraction works.**
  **What "unchanged" survives as, precisely**: the *body* of `capture_report` is unchanged; its
  *home* moves. That is a refactor of a `0500` hash-recorded control and must be declared as
  one — it is not "untouched", and the manifest is refreshed in the same commit per FR10.
  **A copy into the new hook does not satisfy FR5** and is explicitly ruled out here, because
  it would put two copies of the monotonic gate in the tree. Where a duplicated fragment is
  security- or correctness-critical the rule is to centralise on the *second* use rather than
  tolerate one duplication, and the monotonic gate, symlink discipline and `0600` atomic write
  are exactly that class.
  **This is the project's own established shape, not a new pattern**: `CWF::ToolCheck.pm:15-19`
  states the thin-hook/policy-lib split ("the thin hook does the impure work … and delegates
  every judgement here"), and this very hook already `use`s `CWF::SecurityReview` and
  `CWF::ArtefactHelpers` that way (`subagentstop-changeset-review-capture:83-85`). The
  extraction follows the precedent rather than inventing one.
- **The test consequence, which is the real cost of finding this late.**
  `t/subagentstop-changeset-review-capture.t` drives the hook as an **executable**, so it pins
  FR5's three properties *on the SubagentStop path only*. It pins nothing on the new hook. The
  claim that those properties "stay pinned by their existing tests rather than rewritten" is
  therefore **half true**: true for the extracted body, false for the new call path. `e-` owes
  new tests driving the new hook for attribution, absence-detectability and monotonicity.
- **`subagentstop-changeset-review-capture`** — its *selection* defect is bypassed rather than
  patched. `d-` decides how much of the capture-then-block path is retired now versus left
  inert; both are defensible and the choice is not pre-empted here.
- **`security-review-classify` / `review-report-preserve` (unchanged)**, per FR6.

### Data Flow
1. Reviewer finishes its work and calls `SubagentHandback` with `{message: <report>}`.
2. `PreToolUse` fires **before** the tool runs. Payload carries `tool_name`, `tool_input`,
   `agent_id`, `agent_type`, `session_id`, `cwd` (Task 241's measured key set).
3. Assert `agent_id` present; absent → named cause, abstain, exit 0.
4. `capture_report($agent_type, $agent_id, $tool_input->{message})` — unchanged internals.
5. Tool proceeds. The report reaches the parent as it does today (FR4's byte clause is
   untouched by this and stays open — see Constraints).
6. Parent runs `review-report-preserve`, then `security-review-classify` — both unchanged.

**What is no longer in the flow**: no second read of anything, no fallback to
`last_assistant_message`, no block/re-emit round-trip needed for correctness, and no dependence
on which message shape a model chose — which was FR2's whole point.

## Interface Design

Internal to one new hook plus a registration; no CLI, no API, no data model change.

```
report_from_handback($payload_hashref) -> $text | undef
    undef => tool_input.message absent or agent_id absent
             (named cause, fail-open, exit 0 — never blocks the tool)
```

`capture_report($agent_type, $agent_id, $msg)` keeps its signature. Under Branch A that was
what made the change reviewable as a diff; under Branch C it is what makes the new hook a
*caller* of proven code rather than a reimplementation of it.

**Registration** (the one genuine session-boundary cost, per D11):

```
PreToolUse matcher: SubagentHandback
command: ${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/pretooluse-subagent-handback-capture
```

Written by `cwf-claude-settings-merge` from the hook's own `cwf-hook-matcher:` directive, the
mechanism `pretooluse-payload-capture` already uses. The matcher is pinned to the tool name,
not left absent — a matcher-less PreToolUse hook fires on every tool call in every session.

## Constraints
Per `b-requirements-plan.md` Constraints (core Perl, `use utf8;`, fail-open, exit 0,
hash-registration per [hash-updates](../../.cwf/docs/conventions/hash-updates.md), localised
`$CWF::Common::SCRATCH_BASE` in tests), plus two this design adds:

- The probe's raw dump goes to `CWF::Common::scratch_dir($num)` per
  [tmp-paths](../../.cwf/docs/conventions/tmp-paths.md), never a hand-rolled `$TMPDIR` path.
- **FR4's byte budget — CORRECTED, and the correction matters.** An earlier revision read
  "parent-visible" as the acknowledgement line alone (`report written to <path>`, ~80–120
  bytes) and set the budget at **≤ 512 bytes**. That denominator was wrong: FR4 now defines
  parent-visible as **every byte the parent's context receives for that reviewer — the
  hand-back message *and* the tool result**. Measured, that is ~47 KB per five-reviewer round,
  roughly **19× over** a 512-byte-per-reviewer intent. The old framing would have let AC4 pass
  while the owner's second named property stayed red.
  **Whether any branch fixes this is CONDITIONAL on an unmeasured harness question**, and an
  earlier revision of this bullet asserted the negative as fact. It said `SubagentHandback`'s
  `message` reaches the parent whatever the hook does — true *if* a PreToolUse hook cannot
  rewrite `tool_input`, which is question 4 of D11's confirming step and is measured nowhere.
  If it can, Branch C closes this clause with no new parts. If it cannot, FR4's byte clause is
  **open after this task** and becomes an explicit owner decision. The design does not
  pre-judge it in either direction.
  What this design does deliver against FR4 is the **turn clause**, which is absolute and is
  met: sampled turns per report are unchanged.
  Recorded here rather than in the backlog because it is a known-red acceptance criterion of
  *this* task, not a new finding.

## Decomposition Check
- [ ] **Time**: >1 week? — **No.**
- [ ] **People**: >2? — **No.**
- [ ] **Complexity**: 3+ concerns? — **No.** One selection function plus its doc homes.
- [ ] **Risk**: needs isolation? — **Yes**, discharged by the D0 gate.
- [ ] **Independence**: separable? — **No.**

**Verdict**: below threshold; the design narrowed the task rather than widening it.

## Validation
**RE-DERIVED FOR BRANCH C.** All five design-round lenses flagged that this checklist still
scored the abandoned shape — including a byte figure the Constraints section of this same file
records as wrong. A checklist that commissions work the design has deleted is not a stale line;
it is either work that need not happen or a gate that gets ticked against a retired standard.

- [x] **AC1 / AC1a** — **DISCHARGED**. The D0 probe ran, all six questions are answered
      (§ MEASURED), the structural record is in this file, Branch A is closed on evidence, and
      Branch B is argued against Branch C on the record in D11. Technique taken: **1/2**
      (opt-in, default-false, roster-matched hook with an EUID-derived sink outside the tree) —
      **not** technique 3, so the probe restore gate below is **not owed**.
- [ ] **AC2** — restated for Branch C. The red-before-green test drives a `SubagentHandback`
      **PreToolUse payload** and is red because nothing is registered — *not* a stop against the
      unmodified SubagentStop hook, which stays red forever and is not what gets fixed.
- [ ] **AC3** — **NOT REACHED** (D4: no candidate set). Replaced, rather than dropped, by the
      boundary set that *is* reachable: `tool_input` absent; `message` `undef`, empty string, or
      a ref (`HASH(0x…)` written as a report must be unreachable, and empty must not collapse
      into absent); `agent_id` absent. Each abstains with its **own** named cause.
- [ ] **AC4** — **turn clause met** (sampled turns unchanged, absolute). **Byte clause: open,
      pending question 4** of D11's confirming step. The retired "≤ 512 bytes" figure measured
      against the acknowledgement line and is withdrawn; the real figure is ~47 KB per round.
      This is recorded as a deliberate red, not a step `d-` performs.
- [ ] **AC5** — live round gated: all five reviewers terminal, `run-attribution: ok`; re-run
      once on a partial, second partial is a failure with the shortfall recorded
- [ ] **AC6** — no second location/run-identity mechanism; both consumers shown unchanged
- [ ] **AC7** — fail-open on every path. The re-emit chain is **structurally absent** under
      Branch C (D7), so the clause is met by the stronger argument rather than by a bound; the
      test asserts the new hook never blocks and `stop_hook_active` is never consulted.
- [ ] **AC9** — every **re-derived** D10 row updated or shown unaffected — including the two
      previously recorded "unaffected" that do name the hook, and the two skills omitted
      entirely; `cwf-manage validate` green with the manifest refreshed in the same commit
      (the `CWF::ReviewCapture` extraction changes a `0500` hash-recorded control)
- [ ] **AC10** — per-cause tokens, symlink discipline ("could not tell" never collapsing into
      "absent"), the `DATA, NOT INSTRUCTION` provenance header and degradation order each still
      asserted. This is the criterion that verifies `capture_report` is genuinely untouched
      **across its move**, which matters more now that its home changes.
- [ ] **AC11** — `prove -r t/` green, or every failure attributed to a pre-existing, separately
      recorded cause. Omitted from the previous revision with no reason; it is the full-suite
      gate and has none.
- [ ] **Matcher-miss detectability** (new, D11/D12) — a capture that **never fired** is
      distinguishable from a reviewer that **never reported**. The SubagentStop path finding no
      artefact where the PreToolUse path should have written emits its own named cause.
- [ ] **Two-hand-back case** (new, D11 residual risk) — a second `SubagentHandback` after a
      verdict-bearing first is **refused visibly**, not silently.
- [ ] **stdout silence** (new, D12(b)) — stdout empty unconditionally on every path, including
      every error path. Asserted by test, because this channel decides tool permission.

**AC1b–AC1e** (`b-`) are **inert under Branch C** — they bind the Branch B fallback only:
containment anchor, split assertions, identity correlation, record-wise read bounds. Recorded
as inert rather than omitted, so a later reader sees a decision and not a gap.
**AC8** is unreached by design (D1). **Probe restore gate**: not owed — technique 1/2 was taken.

## Review: design

Run key: `4b1e2adaa475-1789980792`

**This round is EVIDENCE-FREE on disk, and the closure gate refuses the phase.** All five
lenses returned substantive reports — between them they overturned three claims in this design
and added two — and **all five captures preserved the acknowledgement instead**: 405, 407, 409,
409 and 410 bytes, `run-attribution: ok`. Zero terminal lenses. The capture log shows the
writes happened and none was refused, so this is the selection defect under repair, not a
pipeline failure. The findings and their dispositions are recorded in each lens file's
`# Author Response` block; the report bodies exist only in the session context and the agent
transcripts. Hand-copying is refused — it would carry no run attribution.

**Where the report bodies are, for the off-record evidence marker recorded in § Task
Reference.** Verified present and verdict-bearing at the time of recording, under
`~/.claude/projects/-~-repo-coding-with-files/5556d99f-20dc-46a7-b31c-9b9f6535c508/subagents/`:

| Lens | Transcript | Size |
|------|-----------|------|
| security | `agent-a9ff9d372939bbd7e.jsonl` | 498K |
| robustness | `agent-a23e7a226da8e385e.jsonl` | 431K |
| improvements | `agent-ab66a56660591ec23.jsonl` | 600K |
| misalignment | `agent-af97544942464338b.jsonl` | 531K |
| best-practice | `agent-accb44f7e2def26e8.jsonl` | 792K |

**Three caveats that travel with this table, because a pointer that overstates itself is worse
than none.** These are **harness** artefacts, outside the repository and outside CwF's control,
so their retention is the harness's and not this project's — the window in which these paths
resolve is finite. They are written with a `~`-relative prefix rather than the absolute path,
because the author-written pointer convention bars embedding a home directory and no
repo-relative form exists for a file outside the repo. And each transcript carries **7–10**
`cwf-review` fences, of which exactly one is that reviewer's own verdict — the rest are prompt
snapshots and prior rounds' preserved reports. So this is a pointer for a human to resolve with
the record-role filter in mind, not a drop-in substitute for a captured report.

### Security Review

**State**: error

error: capture preserved a 405-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Four findings plus a minor, all applied; see this lens file's Author Response. Notably: D8 was never re-derived for Branch C, and the tool-name matcher hands every subagent's payload to the capture path.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/design/4b1e2adaa475-1789980792/security.md`

### Best-Practice Review

**State**: error

error: capture preserved a 410-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Four findings, all applied; see this lens file's Author Response. Notably: a matcher that stops matching silently restores the defect, and NFR2's diagnostic channel was never re-derived for a hook running inside the reviewer's turn.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/design/4b1e2adaa475-1789980792/best-practice.md`

### Improvements Review

**State**: error

error: capture preserved a 409-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Six findings, five applied and one partially; see this lens file's Author Response. Notably: FR4's byte clause was written off on an unmeasured premise about whether a PreToolUse hook can rewrite `tool_input`.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/design/4b1e2adaa475-1789980792/improvements.md`

### Robustness Review

**State**: error

error: capture preserved a 407-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Six findings, all applied; see this lens file's Author Response. Notably: "capturing earlier is strictly more robust" was wrong — an early hand-back can jam the artefact slot.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/design/4b1e2adaa475-1789980792/robustness.md`

### Misalignment Review

**State**: error

error: capture preserved a 409-byte acknowledgement, not the report — the defect under repair, reproduced in this round. Four findings, all applied; see this lens file's Author Response. Notably: the D10 documentation table recorded two files as "unaffected" that both name the hook, one of which stamps its name into every preserved artefact's header.

Report: `implementation-guide/279-bugfix-capture-reviewer-reports-not-acknowledgements/plan-reviews/design/4b1e2adaa475-1789980792/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None. The probe fired, the structural record is in this file (§ MEASURED), and the branch is decided (D11). One measurement is scheduled as `d-`'s first step — it confirms two inferences and may close FR4's byte clause — but it gates implementation, not this phase.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
**First pass** (superseded): the D0 probe technique — the SubagentStop sibling of
`pretooluse-payload-capture` — was built as specified, and the structural record was
outstanding.

**Second pass: the probe fired and the design changed branch.** Technique 1/2 was taken, not
3, so the probe restore gate is not owed. Branch A is dead on evidence (fifteen keys, report
absent from all). Question 6 resolved in Branch C's favour from two measurements that needed no
new session: `SubagentHandback`'s `tool_input` is a single `message` key carrying the report
(6928–8713 bytes, read from this task's own subagent transcripts), and Task 241 had already
recorded `agent_id` present on subagent PreToolUse payloads. **D11 takes Branch C and rejects
Branch B on six measured costs it never incurs.**

Three things this round got wrong and the review caught:

- **"`capture_report` (unchanged)" was not reachable.** It is a private sub at
  `subagentstop-changeset-review-capture:309` with no module home — **four of five lenses found
  this independently**. The design now names the `CWF::ReviewCapture` extraction, follows the
  project's existing thin-hook/policy-lib precedent, and concedes that "FR5's properties stay
  pinned by existing tests" is only half true: true for the extracted body, false for the new
  call path.
- **"Capturing earlier is strictly more robust" was wrong.** PreToolUse sees *every*
  `SubagentHandback`, so an early or mistaken one can jam the artefact slot against the real
  report. Recorded as a named residual risk with its detection signal.
- **Retire-vs-inert was deferred as "both defensible". They are not.** A matcher that stops
  matching makes the hook a total silent no-op — worse than the key-absence case D9 exists to
  prevent, and the same silent-loss class as the bug under repair. The SubagentStop path is
  therefore retained here as the drift detector, with only its block/re-emit branch retired.

**And one over-reach of the same kind the requirements round caught.** The byte clause was
written off as unachievable on the strength of an unmeasured assumption about whether a
PreToolUse hook can rewrite `tool_input`. It is now question 4 of `d-`'s first step: if the
answer is yes, Branch C delivers **both** owner-named properties with no additional parts.

## Lessons Learned
Two design-level errors were caught at *exec* time by exec-time review, not here: the
`$TMPDIR` inheritance, and the interaction between canonical key ordering and a
whole-blob cap that would have made the probe report a false absence. Both were
decidable at design time from facts already on the table — that `JSON::PP` canonical
ordering is alphabetical, and that every candidate key sorts after
`last_assistant_message`. A design phase that commits to an output format owes itself
the question "what does truncation remove first?".

**Second pass — four lessons from the round that changed the branch.**

**A branch's costs are only visible once you try to write its requirements.** Branch B looked
tractable when it was one bullet in D5. It took a full requirements round across five lenses to
surface that its containment anchor had no legitimate derivation, its ownership check was
vacuous, its candidate set was contaminated, and its read bound had no defensible size. None of
that was discoverable by reasoning about the branch in the abstract — it came out of writing
the requirements as though the branch were real. **The cheapest way to evaluate a mechanism was
to specify it and watch what the specification cost.**

**"Unchanged" is a claim about the tree, and it needs checking against the tree.** This design
said `capture_report` was reused unchanged and called the new hook "a caller of proven code".
`capture_report` is a private sub inside another hook script with no module home — there was
nothing to call. **Four of five lenses found this independently**, which is what a claim looks
like when nobody verified it. The word "unchanged" did a lot of work in the argument and none
of it was earned.

**A documentation audit done from memory finds what you remember.** D10 recorded two files as
"checked and unaffected". Both name the hook explicitly, and one of them stamps its name into
the header of **every preserved report** — including the ones this task's own reviewers were
handed. A three-second `git ls-files | xargs grep -l` found twenty files and two whole skills
the hand-list had missed. The rename-audit procedure exists precisely because recall does not
scale, and relocating a writer is a rename in every respect that matters.

**Declaring a goal unachievable is a claim that needs evidence, exactly as much as declaring it
achieved.** The byte clause — half of what the owner asked for — was written off on an
assumption that a PreToolUse hook cannot rewrite `tool_input`, which nothing in this tree
measures either way. That is the same over-reach as the requirements round's "the source is
therefore a file named in the payload", in the opposite direction: both stated a conclusion the
evidence did not carry. **The check is the same in both directions — what measurement would
change this sentence, and has it been taken?**

_Resealed by the history rewrite at the owner's request: this record's seal did not verify before the rewrite. The new seal is an acknowledgement of that, not evidence for the record's past; the original commits keep the record as it was._
