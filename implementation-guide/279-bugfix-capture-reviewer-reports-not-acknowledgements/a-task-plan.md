# Capture reviewer reports, not acknowledgements - Plan
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Baseline Commit**: c23e74ec6b48e316655fb15493027fdd77e938fe
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make the review-capture path preserve a reviewer's **report** while keeping the report
**body** out of the parent agent's context — both properties at once, and neither by
depending on which message shape the reviewer model happened to choose.

**Why (intent):** The two properties are currently in conflict because both consumers read
the *same string*. `subagentstop-changeset-review-capture` captures
`$data->{last_assistant_message}`, and that same final message is what the harness hands the
parent as the subagent's tool result. `SubagentStop` carries no `updatedToolOutput`, so the
hook cannot rewrite what the parent sees. The design resolves the conflict by **sequencing**
— report first (captured), acknowledgement last (parent sees one line) — which only works if
the hook reads an *earlier* message than the parent does. It does not: it reads the same end.
So when a reviewer hands its report back and then acknowledges, the report lands in the
parent's context and the acknowledgement lands on disk, and **both** properties fail in the
same stop.

The consequence is not cosmetic. An all-`error` classification block is an evidence-free
round, so the closure gate refuses the phase even though every reviewer ran and reported. It
fails closed, which is the safe direction, but the only legitimate recoveries are a re-run or
an owner-recorded off-record marker — a hand-copied `.out` would be self-certification, and
carries no run attribution. Measured across Tasks 275.1 (requirements **and** design rounds),
275.2 (requirements and design; 4 of 5 lost in one round) and 275.3 (requirements,
2026-09-17, 5 of 5). A prompt instruction to end on the report did **not** prevent it, so
this is not reviewer non-compliance a prompt can fix. The resume workaround recovers the
reports but spends the round's age check (`run-attribution: ledger-absent`).

**Explicit request:** The owner asked, verbatim: *"how do we keep correct behaviour of 1) not
losing reports, and 2) not putting the whole report in the parent agent's context?"* — both
named deliverables, together, not one at the other's expense. The owner then approved opening
this task *"with fix 1 as a gating evidence milestone"*, where fix 1 is the BACKLOG entry's
third listed option: measure whether the handed-back text is reachable from the hook's own
stdin payload before committing to any restructure.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] **Criterion 1 (no lost reports)**: For a reviewer that delivers a complete report and
      then ends its turn with a short acknowledgement, the preserved artefact is the
      **report**, not the acknowledgement — demonstrated on a real multi-reviewer round, not
      only in unit fixtures.
- [ ] **Criterion 2 (report body not resident in the parent)**: Across that same round, the
      parent's context does not gain the report bodies; what the parent gains per reviewer is
      bounded and small, and the number of sampled reviewer turns per report does not
      increase over today's.
- [ ] **Criterion 3 (not shape-dependent)**: Preservation no longer depends on the reviewer
      choosing to put its whole report in one particular message. Stated as a falsifiable
      claim about which observable input the artefact is derived from, with the evidence that
      that input is present.
- [ ] **Criterion 4 (attribution intact)**: Every preserved report is still attributable to
      the run that launched it, and a straggler from a previous run is still refused. The
      round's age check is not spent to obtain a report (no `ledger-absent` as the price of
      recovery).
- [ ] **Criterion 5 (fail-open and loop bound preserved)**: No change traps a reviewer
      subagent, and the terminating bound on re-emit chains is re-derived, not assumed, for
      whatever mechanism is chosen.

**Measured status as of the design phase — none met, and two are now measured rather than
merely unverified.** This replaces the earlier "zero of five, none abandoned", which was
accurate but said nothing about *which way* each was failing.

| Criterion | Status |
|---|---|
| 1 — no lost reports | **Failing, measured.** This task's own rounds lost **4 of 5** (requirements) and **5 of 5** (design). Instances #14–#22. |
| 2 — report body not resident in the parent | **Failing, measured at ~19×.** ~47 KB of report prose per five-reviewer round against a ~512-bytes-per-reviewer intent. Previously unverified; now a number. |
| 3 — not shape-dependent | **Not yet met, but the chosen mechanism satisfies it by construction.** Branch C derives the artefact from `SubagentHandback`'s `tool_input.message`, which is the report by construction rather than by message-shape luck. Pending implementation. |
| 4 — attribution intact | **Not yet reached.** Unaffected by the branch choice; `capture_report`'s ledger logic is reused, not rewritten. |
| 5 — fail-open and loop bound | **Not yet reached, and the bound now has a stronger argument available** — under Branch C the re-emit chain is structurally absent rather than bounded (`c-` D7). |

**Criterion 2 is the one that needs an owner decision**, not just implementation: no branch in
play changes what the hand-back delivers to the parent. Whether it is closable at all turns on
a single unmeasured question — can a `PreToolUse` hook rewrite `tool_input` before the tool
runs — which is scheduled as `d-`'s first step. If yes, criterion 2 closes with no new parts.
If no, it is out of reach for this task and the owner decides what to do about it.

## Original Estimate
**Effort**: 1–2 days
**Complexity**: Medium (the probe is small; the restructure it may force is not)
**Dependencies**:
- A **fresh session** for any registration change — hook registrations and agent definitions
  load at session start, so live behaviour cannot be observed in the authoring session.
  **CORRECTED, and this imprecision cost the task a whole pass.** The rule is true of
  *registrations* and false of *scripts*, which are re-read from disk at execution time. As
  written it reads as "any hook work needs a fresh session", and that is how `d-`, `f-`, `g-`
  and the first retrospective all read it — they recorded the probe as unfireable, blocked
  thirteen test cases behind it, and closed the task on that basis. **The probe in fact fired
  in the session that registered it**, roughly eleven hours later, because the registration had
  landed at the start of that session. `b-`'s Constraints section said so explicitly
  ("the hook under change here is already registered, so FR1's probe plausibly needs no fresh
  session") and no downstream phase read it back.
  The dependency that genuinely remains: **the new `PreToolUse` registration Branch C needs is
  not yet made**, so *that* one does straddle a session boundary. Same words, different and
  real instance.
- Milestone 1's measurement gates the choice of mechanism for everything after it.

## Major Milestones
1. **Milestone 1 — Evidence gate (blocking; the owner-approved gate)**: Dump the **full**
   `SubagentStop` stdin payload for a real reviewer stop and establish, as recorded evidence,
   whether the handed-back text is present under any key other than
   `last_assistant_message`. Also record whether any other reachable input holds the report.
   **Nothing downstream is chosen before this lands.** Two outcomes:
   - *Present* → the fix is small and local to the hook's input selection; both properties
     hold with no change to what the reviewers are or what tools they hold.
   - *Absent* → milestone 2 becomes structural, and the cost the owner is buying is the one
     named in milestone 3's risk, not a surprise.
2. **Milestone 2 — Choose the preservation source on the evidence, and record the rejected
   options with their reasons.** The candidate space is already narrowed (see Open
   Decisions): the hook's own payload, a reviewer-produced artefact the hook verifies, or a
   transcript scan. The third carries a dependency this project has already rejected once on
   the record, so choosing it needs an argument, not a default.
3. **Milestone 3 — Implement, with the fail-open invariant and the loop bound re-derived for
   the chosen mechanism.** The monotonic capture rule and the block-on-write gate are
   *coupled*; the hook's own header warns that relaxing either without re-deriving the bound
   yields an unbounded chain.
4. **Milestone 4 — Prove it on a real round, across the session boundary.** A unit-green
   suite says nothing about a hook whose registration loads at session start. The proof is a
   multi-reviewer round in a fresh session with zero `missing:` lines and no `error`
   classification for a reviewer that in fact reported.

**Milestone status after the design phase:**
- **M1 — DONE, and it answered negatively.** Fifteen payload keys enumerated; the report is
  absent from every one of them. Branch A is dead on evidence. Fired without a session
  boundary (see Risk 4).
- **M2 — DONE.** Branch C chosen: capture the report from `SubagentHandback`'s
  `tool_input.message` via a `PreToolUse` hook. Branch B (transcript read) rejected on six
  measured costs and retained as the argued fallback; reviewer-as-producer stays closed.
  Rejected options and reasons are recorded in `c-` D11, as this milestone requires.
- **M3 — ahead.** Fail-open holds and the loop bound is now *structurally absent* rather than
  re-derived, which is the stronger form.
- **M4 — ahead, and its session-boundary clause is now genuinely load-bearing** for the first
  time: Branch C needs a `PreToolUse` registration that does not yet exist. This is the real
  instance of what Risk 4 wrongly claimed had already happened.

## Risk Assessment
### High Priority Risks
- **Risk 1 — The evidence gate returns "absent", and the structural fix hands a write
  capability to agents that read untrusted content.** If the report must be produced by the
  reviewer rather than captured from it, the reviewers need to write a file. Agent `tools:`
  is coarse, so a grant cannot be narrowed at the agent level.
  - **Mitigation**: Treat the narrowing as hook-side, not agent-side: the verifier trusts
    only the path *it* derives from the run marker, roster and phase, never a path the
    reviewer names. Make that an explicit requirement in `b-`, and let the security lens
    review it rather than asserting it here.
- **Risk 2 — A fix that reads more of the reviewer's output widens the prompt-injection
  surface.** The async capture path already cannot redact (no `updatedToolOutput`), and
  Task 239 recorded reviewer reports being flagged for instruction-shaped patterns. Any
  source that scans more text for a verdict block also admits more quoted-back blocks — there
  is a standing backlog item on exactly that hijack.
  - **Mitigation**: Whatever source is chosen, the selection rule must be stated as a
    security property and reviewed under FR4(c), not adopted because it is convenient.
- **Risk 3 — Silent regression of attribution.** The straggler refusal rests on the launch
  ledger and on the hook being the writer. Moving the producer can quietly turn a control off
  while leaving it looking on — the failure mode `subagentstart-changeset-review-ledger`'s
  own header names.
  - **Mitigation**: Criterion 4 is testable independently of criteria 1–2; keep it that way.

### Medium Priority Risks
- **Risk 4 — The probe cannot be run without a fresh session, and the evidence gate therefore
  straddles a session boundary.** This is a scheduling cost, not a technical one, but it has
  repeatedly been discovered late in this repo.
  - **Mitigation**: Name it in `d-` as an ordering constraint on the milestones.
  - **OUTCOME: did NOT materialise — and was recorded as having ended the task.** The probe
    fired without any session boundary. The earlier Actual Results said Risk 4 "was the only
    risk that materialised, and it ended the task"; that was false in both halves. The real
    failure was not a session boundary but **nobody checking whether the blocker was real** —
    a mitigation of "name it in `d-`" is documentation, and documentation of a false premise
    propagates it rather than testing it. **The lesson is not "price a session boundary as a
    phase" (the earlier entry, drawn from the false premise); it is that a blocker asserted in
    one phase and never re-tested in the next is indistinguishable from a real one.**
- **Risk 5 — Fixing the changeset family and leaving the plan family half-fixed.** The plan
  family is captured but not blocked, and its REDUCE needs the report *body*, so property (2)
  is only partly achievable there. A fix scoped to the changeset path would leave the Very
  High sibling entry live and looking addressed.
  - **Mitigation**: State the plan-family position explicitly in `b-` — either in scope, or
    out of scope with the sibling entry named. Do not leave it implied.

## Dependencies
- `SubagentStop` payload shape — undocumented in the curated best-practice corpus (standing
  backlog item), and Task 241 records that caller-identity fields shift between builds. The
  evidence for this task is first-hand or it does not exist.
- `CWF::SecurityReview::classify_message` and the run-marker/ledger readers in `CWF::Common`
  are shared with the classifier and both run boundaries; a change to what is preserved must
  not fork their view of where a report lives.
- The hook is hash-registered: `.cwf/security/script-hashes.json` is refreshed in the same
  commit as any change to it.

## Constraints
- **Fail-open is security-critical**: the hook must never trap a reviewer subagent. Every
  failure path allows the stop.
- **Loop safety has two coupled guarantees** (`stop_hook_active` and the monotonic rule).
  Either one relaxed without re-deriving the bound is an unbounded re-emit chain.
- **The party under review must not author its own verdict.** A reviewer may author its
  report — it always has — but classification stays with the parent-side classifier reading
  the artefact.
- **Hand-copying a report into the run directory is refused** as a recovery: it carries no
  run attribution, which is the property preservation exists to supply.
- **POSIX/core-Perl only**, `use utf8;`, and owner-bit-only recorded permissions.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Is the handed-back report text present anywhere in the `SubagentStop` stdin payload other
  than `last_assistant_message`? (Milestone 1; gates every decision below.)
- Where should the preserved artefact come from: the hook's own stop payload, an artefact the
  reviewer writes and the hook verifies, or a scan of the session transcript?
- If the reviewer becomes the producer, what constrains *where* it may write, given that
  agent `tools:` grants are coarse?
- Does the changeset family's block-and-acknowledge round trip still earn its extra sampled
  turn under the chosen mechanism, or does it become redundant?
- Is the plan family in scope for this task, or explicitly deferred to its sibling backlog
  entry — and if deferred, what stops the two fixes from diverging?
- If the artefact is no longer written by the hook, what does "capture failed" mean at the
  closure gate, and how is it told apart from "the reviewer never ran"?
- Does anything about the chosen mechanism change the redaction position recorded in
  Task 239 (capture-but-cannot-redact on the async path)?

**Closed by the probe and the design round** — recorded here so the list is not read as still
open:
- *Is the report present elsewhere in the payload?* — **No.** Fifteen keys, one text-bearing,
  and it held the acknowledgement in five of five records.
- *Where should the preserved artefact come from?* — **The hand-back tool input.** Not the stop
  payload (the report is not there), not a reviewer-written artefact (FR9 keeps that closed),
  not a transcript scan (rejected in `c-` D11 on measured costs).
- *If the reviewer becomes the producer, what constrains where it may write?* — **Moot.** The
  reviewer does not become the producer.
- *Does the block-and-acknowledge round trip still earn its turn?* — **No.** Under Branch C the
  report is captured before the tool runs, so block/re-emit is not needed for correctness and
  is retired. The SubagentStop hook itself stays, as the matcher-miss detector.
- *Is the plan family in scope?* — **Yes for the shared mechanism**, per `b-` Scope; the
  sibling re-emit question stays with its own backlog entry.
- *What does "capture failed" mean at the closure gate?* — **Answered the hard way, live.** The
  design round produced zero terminal lenses and the gate refused closure at exit 4. It is now
  known to be distinguishable from "the reviewer never ran", and an off-record evidence marker
  is the documented route past it.

**Still open, and now the most consequential one:**
- *Can a `PreToolUse` hook rewrite `tool_input` before the tool runs?* Unmeasured. It decides
  whether criterion 2 is achievable at all within this task. Scheduled as `d-`'s first step.
- *Does the redaction position from Task 239 change?* Still open; bears on the same question.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No.** The probe is
      hours; the larger branch is a single hook plus its contract prose.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider
      decomposition — **No.** Single-developer project by design.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition —
      **Borderline.** Preservation source, parent-context cost, and attribution are three
      concerns, but they are three properties of one mechanism, not three deliverables.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider
      decomposition — **Yes, and it is isolated by milestone 1 rather than by a subtask.**
      The evidence gate is exactly the isolation of the risky branch.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition —
      **No.** Everything after milestone 1 depends on its outcome.

**Verdict**: 1 clear signal (Risk), 1 borderline (Complexity) — below the 2+ threshold for
subtasks, and the Risk signal is already discharged by the gating milestone. Proceed
undivided. Revisit if milestone 1 returns "absent" **and** the plan family is pulled in
scope: that combination is a plausible 2-signal state.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Final (retrospective, 2026-09-22).** All four milestones are done. M3 is Branch C, built
from `CWF::ReviewCapture` and `pretooluse-changeset-review-capture`. M4 is Pass 3's live
round, run in a fresh session with the hook registered. Criteria 1, 3, 4 and 5 are **met**.
Criterion 2 is **not met**, because no `tool_input` rewrite was attempted. The Milestone 1
probe (`subagentstop-payload-capture`) was removed at retrospective on the owner's
instruction, because it was a measurement instrument whose question had been answered. The
paragraphs below are the design-phase record and are superseded where they differ.

**The first version of this section was wrong on every load-bearing claim, and is replaced
rather than amended.** It said milestone 1 was "built and tested but unfired", that the payload
dump "needs a fresh session", and that Risk 4 "was the only risk that materialised, and it
ended the task". The probe had in fact already fired. Recorded here because a goal-level record
that is confidently wrong is worse than one that is blank — it is what the next session
inherits.

**Where the task actually stands.** Milestones 1 and 2 are **done**: the evidence gate fired
and answered negatively (the report is reachable from no payload key), and the preservation
source is chosen on that evidence with rejected options recorded — Branch C, capture from
`SubagentHandback`'s `tool_input.message`. Milestones 3 and 4 are ahead. **Zero of five success
criteria are met; two of them are now measured failing rather than merely unverified** —
criterion 1 lost 4/5 then 5/5 in this task's own review rounds, and criterion 2 is ~19× over.

**The task is not close to done, and the estimate was wrong about which part was hard.** "The
probe is small; the restructure it may force is not" had it backwards: the probe was the
expensive part (a hook, its tests, its registration, its documentation, and a false blocker
that cost an entire pass), while the restructure it forced turned out to be *smaller* than
either contingency branch anticipated — one thin hook, no selection rule, no transcript read.

**Two structural CwF defects surfaced and are not yet backlogged.** Both outrank the capture
bug in reach: phase completion is mistaken for goal completion (every phase closed `Finished`
while the Deferral Check recorded that no step had run), and `cwf-checkpoint-commit` stamps
`Finished` over whatever a phase recorded, so a phase cannot dissent from its own closure.

## Lessons Learned

**A blocker asserted in one phase and never re-tested in the next is indistinguishable from a
real one.** The fresh-session claim was written once, read as settled by four subsequent
phases, blocked thirteen test cases, and closed the task — while `b-`'s own Constraints section
said in plain words that it probably was not true. Nothing in the workflow made a later phase
re-read the earlier one. The earlier lesson drawn here — "price a session boundary as a phase,
not as a risk" — was itself derived from the false premise and is withdrawn.

**Precision in a dependency is not pedantry.** "Registrations load at session start" and
"hooks need a fresh session" differ by one word and a whole pass of work. The first is true and
narrow; the second is false and was what everyone downstream acted on.

**A measurement answers a question; it does not choose a mechanism.** When the probe fired, the
first draft of `b-` carried the answer one step further and wrote the successor mechanism into
the requirements — pre-empting a comparison `c-` had explicitly reserved. The reviewers caught
it. The symmetric error appeared in `c-`, in the opposite direction: half the owner's goal was
written off as unachievable on an assumption nobody had measured. **The check is the same both
ways — what measurement would change this sentence, and has it been taken?**

**The task's own review rounds are its best evidence, and they are the thing it keeps losing.**
Nine measured instances across five reviewers in two rounds, with the payload recorded beside
five of them. The design round lost all five reports and tripped the closure gate — which is
the system working: the gate refused, and a human decided the route rather than a model
certifying its own evidence.

Risks 1–3 are unretired. Risk 1 stays closed (reviewers do not become producers). Risk 2 is
substantially *reduced* by Branch C, which scans nothing. Risk 3 is unaffected and still ahead.
