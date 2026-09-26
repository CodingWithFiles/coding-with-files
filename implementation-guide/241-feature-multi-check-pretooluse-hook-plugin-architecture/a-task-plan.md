# Multi-check PreToolUse hook plugin architecture - Plan
**Task**: 241 (feature)

## Task Reference
- **Task ID**: internal-241
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/241-multi-check-pretooluse-hook-plugin-architecture
- **Baseline Commit**: 59158e5dfa54999c557096369733a57658aefff4
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Generalise `pretooluse-bash-tool-check` from a single-purpose Bash-command denylist into
a hook that runs several independent checks, each declaring its own **match disposition**
(deny-on-match vs allow-on-match) and its own **failure disposition** (fail-open vs
fail-closed).

**Why (intent):** CwF needs a second, different kind of PreToolUse restriction — an
agent-scoped allowlist so a subagent can be granted one narrow helper and nothing else.
Adding it as a separate registered hook would make the outcome depend on how the harness
merges decisions from multiple matching hooks, which the vendor documentation does not
specify. Composing the checks inside one hook makes the merge rule ours, written down and
testable, instead of inferred. The existing layer paths already contain a `bash/` path
component, so the per-check split was anticipated by the original design.

**Explicit request:** "rather than relying on undocumented behaviour, let's create a
'broader' `pretooluse-bash-tool-check` hook, with a simple form of 'plugin architecture'
as it were"; each plugin "needs to specify whether it's default open or default closed";
and, as a separate concern the user explicitly wants kept separate, "a new observe-only
PreToolUse hook that dumps stdin — this would be my preferred way (because it serves a
different purpose)".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope note for the owner (not resolved here):** the goal above is the *mechanism*. It
does not include shipping the agent-scoped allowlist rules themselves, nor the
`review-report-write` helper that motivated them — those are the recorded follow-up task.
This task delivers the composition mechanism plus enough of a check to prove it works.
If the owner wants the reviewer restriction landed in the same task, that is a widening
and should be stated now.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Two independent checks with opposing match dispositions can be configured at once,
      and a tool call is decided correctly under every combination of their verdicts.
- [ ] A check declared fail-closed denies the call when that check cannot complete —
      including when it is starved by a shared time budget rather than erroring outright.
- [ ] A check declared fail-open contributes nothing when it cannot complete, preserving
      today's behaviour for the existing Bash command check.
- [ ] The existing Bash command check's observable decisions are unchanged for every case
      its current tests cover, with its configuration read from the same locations.
- [ ] The hook's input payload for a subagent tool call is observable in full, so it can
      be stated from evidence whether a caller-identity field is present in this build.
- [ ] The residual limits of fail-closed are recorded in a durable, user-facing place —
      not only in this task's files.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: Medium
**Dependencies**: None blocking. Downstream: the recorded `review-report-write` backlog
item depends on this task's evidence about caller identity in the hook payload.

## Major Milestones
1. **Evidence**: observe-only capture of the real PreToolUse payload for a subagent call;
   state from that capture what identity fields this build actually supplies.
2. **Composition**: the multi-check dispatch, the two disposition axes, and the merge
   rule — with the existing Bash command check running as one check under it.
3. **Proof**: a second check with the opposing match disposition running alongside it,
   demonstrating the matrix and the fail-closed path.
4. **Durability**: the residual-limits record and the configuration documentation.

## Risk Assessment
### High Priority Risks
- **Fail-closed cannot actually be closed.** The harness fails open when a hook times out,
  is killed, or is not registered. A check declared fail-closed governs only failures
  *inside* the hook; it cannot defend against the hook not running. Shipping a knob named
  for a guarantee it does not provide invites someone to rely on it.
  - **Mitigation**: treat the residual as a deliverable, not a caveat — name the exact
    conditions under which a fail-closed check is bypassed, in the shipped documentation.
    Reject any wording in the config or docs that reads as an unconditional guarantee.
- **The shared time budget silently converts "did not run" into "matched nothing".**
  Today a single alarm wraps the whole match loop, which is sound when every outcome is
  fail-open. Once a check can be fail-closed, a check that never got its turn must be
  distinguishable from one that ran and found nothing.
  - **Mitigation**: make "did not complete" a distinct outcome from "completed, no match",
    and require the composition to be exercised under budget exhaustion, not only under
    normal completion.

### Medium Priority Risks
- **The kill-switch trust model was designed for deny-oriented checks.** Deactivating a
  denylist check disables a nuisance; deactivating an allowlist check removes a protection.
  The same control now has two very different consequences.
  - **Mitigation**: carry this into design as an explicit decision rather than inheriting
    the current semantics by default.
- **Regressing the existing check while generalising it.** It is live, it is one of three
  registered PreToolUse hooks (and one of two sharing the `Bash` matcher), and a false
  deny blocks the user's own work.
  <!-- Corrected at b-phase review: an earlier draft claimed it was the ONLY registered
       PreToolUse hook. `pretooluse-planning-write-guard` (Edit|Write) and
       `pretooluse-sandbox-logging` (Bash) also ship. See b-requirements-plan.md,
       "What already exists", which also narrows this plan's merge-rule premise. -->

  - **Mitigation**: keep its existing tests as the contract and require them to pass
    unchanged; treat any needed edit to those tests as a signal to stop and re-examine.
- **Evidence may not arrive.** If the capture shows no caller-identity field in this
  build, the follow-up task's premise weakens.
  - **Mitigation**: the capture is milestone 1 precisely so this is known before the
    composition work is designed around it. A negative result is a reportable outcome,
    not a failure of this task.

## Dependencies
- Claude Code hook payload contents for this build — established by milestone 1, not
  assumed from documentation.
- Existing hook configuration layering and its fail-open contract, which this task
  extends rather than replaces.

## Constraints
- Perl, core modules only; `use utf8;` in every `.cwf/` Perl file.
- The hook runs on the critical path of every matching tool call; the whole-hook time
  budget is a hard limit and must not grow to accommodate more checks.
- Recorded permissions are an upper bound; any new or edited hashed script must be
  chmod'd to its recorded value and its hash re-recorded through the sanctioned path.
- The user has asked that the observe-only payload dump stay a *separate* hook because it
  serves a different purpose — it must not be folded in as a check.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- How are checks enumerated and ordered — by configuration, by discovery, or fixed in the
  hook? Does order matter at all once the merge rule is decided?
- What is the merge rule when checks disagree, and does any verdict short-circuit the rest?
- How is the time budget divided between checks, and what outcome does a check get when
  the budget is exhausted before it runs?
- Do the two dispositions stay independent, or are some combinations disallowed?
- Where does per-check configuration live relative to today's three layers, and is the
  disposition itself configurable or fixed by the check?
- Should the hook still be registered only for `Bash`, or must the registration widen for
  checks that concern other tools?
- What does deactivating a check mean when deactivating it removes a protection?
- Which second check is built to prove the mechanism — the real agent-scoped allowlist, or
  a minimal one — given the reviewer restriction itself is the follow-up task?
- Where do the fail-closed residual limits live so an end user sees them?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — estimated 2-3 days.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — payload evidence,
      composition mechanism, and the durable residual-limits record are separable.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — the live hook is
      on the critical path of every Bash call and a regression blocks the user.
- [ ] **Independence**: Can parts be worked on separately? Partly, but the milestones are
      sequential: the evidence gates the design, the design gates the proof.

**Verdict**: 2 signals triggered, but the milestones are strictly sequential and share one
file, so subtasks would add ceremony without enabling parallel work. Proceed as one task;
milestone 1 is the natural stop-and-reassess point if the payload evidence is negative.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met. The scope note held: the mechanism shipped, the allowlist
rules and `review-report-write` remain the follow-up, and the owner did not widen.

Milestone 1 (evidence) returned **positive** — a subagent Bash call carries `agent_id` and
`agent_type`, a main-agent call carries neither — which converted DD7 from a constraint
recorded for the follow-up into something implemented here. The "evidence may not arrive"
risk did not materialise; the ordering that guarded against it paid off anyway, because
the positive result changed the design.

Both High risks were mitigated as written: the fail-closed residual shipped in user-facing
`tool-check-rules.md` rather than as a task-file caveat, and "did not complete" is a
distinct outcome from "completed, no match", exercised under budget exhaustion.

The decomposition verdict (proceed as one task despite 2 signals) was correct — the
milestones were strictly sequential and shared one file.

## Lessons Learned
- **The risk register had no entry for "the premise may be false", and no template asks
  for one.** This plan's own "Why" rests on the harness merge rule being unknowable
  because it is undocumented. It is not unknowable — two throwaway hook scripts settle it.
  That question was named as the motivation and never asked, by any phase or any reviewer.
- Naming a milestone "evidence" and gating the rest on it works, and is now the third
  consecutive task where a session boundary was a *designed* step rather than an
  interruption.
- The scope note offering the owner an explicit widening decision ("if the owner wants the
  reviewer restriction landed in the same task, that is a widening and should be stated
  now") did its job: the boundary survived ten phases without re-litigation.
