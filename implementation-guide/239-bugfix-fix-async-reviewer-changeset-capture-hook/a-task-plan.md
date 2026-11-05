# Fix async reviewer changeset capture hook - Plan
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Baseline Commit**: c419333910bf0ce1b083fbbf3ab78dbad4082eeb
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Restore changeset-review capture when the exec-phase reviewers are launched
asynchronously, so every launched reviewer leaves an on-disk audit artefact, the
parent context receives the redacted result rather than five full reports, and the
deterministic classifier remains usable.

**Why (intent):** The Task 234 PostToolUse interceptor is the mechanism that makes
exec-phase review auditable, affordable, and deterministic. When it does not fire,
all three properties are lost **silently**: no `.out` file to audit, no redaction, and
the exec SKILL must fall back to reading each reviewer's `cwf-review` block by eye —
the prose rule the SKILL explicitly forbids
(`.cwf/docs/skills/security-review.md` § Classification). A quality gate that has
quietly stopped producing evidence still reports green, which is the failure mode CWF
treats most seriously.

**Explicit request:** verbatim — "Changeset-review capture hook does not fire for
async reviewers — the Task 234 PostToolUse interceptor didn't fire for any of the five
async changeset reviewers". The named scope is the BACKLOG entry
"Changeset-review capture hook does not fire for async reviewers" (Priority: High,
identified in Task 238), whose three named losses are: (1) no verbatim `.out` capture,
(2) no redaction, (3) the deterministic classifier is unusable. Its stated scope has
three parts: establish whether PostToolUse fires at all for async/background Agent
completions; provide a capture path if it cannot be made to fire; and add a check that
fails loudly when N reviewers are launched and fewer than N `.out` files are found.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] After an exec-phase review MAP, every launched reviewer has a verbatim on-disk
      report discoverable by the phase's classifier — or its absence is reported as a
      distinct, loud state.
- [ ] A launched-vs-captured shortfall is impossible to mistake for success: the
      shortfall is named, counted, and distinguishable from both `no findings` and
      `error` at the point the exec SKILL records State.
- [ ] Recorded dispositions come from the deterministic classifier on every path that
      completes; no path requires the model to judge a reviewer's verdict from prose.
- [ ] The parent context cost of a full 5-reviewer MAP is bounded to the redacted
      result shape whenever capture succeeds, and any path that cannot achieve that is
      documented as a stated cost rather than an unnoticed one.
- [ ] The behaviour of the harness on async completion is recorded as observed
      evidence (what fires, what payload it carries), not as an assumption — including
      an explicit NOT OBSERVED where a fresh session was unavailable.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**:
- Claude Code hook-event semantics for background/async Agent completion (external,
  vendor-owned — investigable, not controllable).
- A **fresh session** for any behavioural verification: hook registrations and agent
  definitions load at session start, so a change to `.claude/settings.json` or a hook
  script is not live in the session that made it (memory: agent definitions are
  session-cached; Task 238 TC-9/TC-11 precedent).
- Existing Task 234 surface: `.cwf/scripts/hooks/posttooluse-changeset-review-capture`,
  `.cwf/lib/CWF/SecurityReview.pm`,
  `.cwf/scripts/command-helpers/security-review-classify`, and the classification
  contract in `.cwf/docs/skills/security-review.md`.

## Major Milestones
1. **Evidence**: establish what the harness actually delivers when an Agent call is
   launched asynchronously — whether PostToolUse fires with `async_launched` and never
   again, whether a later event carries the completed result, and whether SubagentStop
   fires for a background subagent (it is already registered for
   `cwf-security-reviewer-changeset`, so its behaviour is observable from history).
2. **Capture path chosen**: a mechanism that yields a verbatim `.out` per launched
   reviewer under async completion, with its costs stated.
3. **Loud shortfall detection**: launched-count vs captured-count reconciliation that
   fails visibly, plus the SKILL-level State for "reviewer fine, capture path absent"
   that the BACKLOG entry says is missing.
4. **Contract updated**: `security-review.md` classification section and both exec
   SKILLs reflect the real behaviour, including the absent-capture case.
5. **Verified in a fresh session**: the MAP runs, capture is observed, and any test
   that could not be exercised is recorded as NOT EXERCISED and carried to rollout.

## Risk Assessment
### High Priority Risks
- **Risk 1 — the fix may not be reachable from inside CWF**: if the harness delivers
  async subagent results by a path no hook can intercept, no hook change fixes this and
  the remedy becomes a workflow change (synchronous launch) or a model-performed
  fallback.
  - **Mitigation**: milestone 1 is evidence-first and gates the rest. Both fallbacks are
    named in the BACKLOG entry, so a negative finding is a decision, not a dead end.
- **Risk 2 — synchronous launch would contradict a standing convention**: reviewers run
  in parallel in one MAP (`cwf-implementation-exec/SKILL.md:53`, and an explicit owner
  preference). Serialising five reviewers to make a hook fire trades wall-clock and a
  documented convention for capture.
  - **Mitigation**: treat this as an owner decision if the evidence forces it; do not
    silently rewrite the MAP instruction. Establish whether parallel-but-synchronous is
    distinct from parallel-and-backgrounded before assuming the convention is the cause.
- **Risk 3 — a model-performed fallback weakens the guarantee it restores**: if the
  SKILL writes the `.out` files from returned results, capture moves from a hook into
  the model, and a transcription is not a verbatim capture.
  - **Mitigation**: if adopted, the transcription step must be stated in the contract
    (the BACKLOG entry already requires this), and the artefact must be distinguishable
    from a hook-written one.

### Medium Priority Risks
- **Risk 4 — verification requires a session boundary**: nothing behavioural can be
  confirmed in the session that writes the change, so a green result inside this task
  proves nothing.
  - **Mitigation**: plan for a fresh-session test explicitly; carry unexercised cases
    to rollout as Task 238 did rather than claiming a pass.
- **Risk 5 — a "loud" check that fires on legitimate paths**: reviewers are selected
  conditionally (0 to 5 launched, best-practice only when docs match, over-cap
  deferral), so a naive N-vs-N check has several benign shortfalls.
  - **Mitigation**: the check must compare against reviewers **actually launched**, not
    the nominal five.
- **Risk 6 — a capture fix that can swallow a diagnostic**: the interceptor rewrites a
  tool result, so any widening of what it emits risks masking a real reviewer failure.
  - **Mitigation**: the FAIL-OPEN invariant and the absent-disposition ⇒ `error` rule
    are inherited constraints, not open questions; `error` stays the conservative
    default on every ambiguous path.

## Dependencies
- Vendor-owned hook semantics for background subagent completion (see above); may need
  confirmation against Claude Code's own documentation before anything is written into
  an installed doc — the Task 238 precedent (verifying `paths:` against vendor docs
  before editing) applies.
- Task 234 artefacts and the shared classifier are the reuse surface; this task should
  extend them, not fork a second capture path.
- Related BACKLOG item "Fresh-session exec-review-redaction spike and gated `--dir`
  retirement" covers the redaction path from the other side; scope overlap to be
  checked in design, not resolved here.

## Constraints
- **A diagnostic is never quieted.** Any change to the interceptor or the SKILL rules
  must leave integrity, hash, permission and reviewer-failure signals reachable.
- **`error` is the conservative default**; no new path may downgrade an ambiguous
  outcome to `no findings`.
- Single classifier: all paths continue to route through `CWF::SecurityReview` /
  `security-review-classify`; no second parser.
- Perl core modules only; `use utf8;`; hashed scripts keep their recorded permissions.
- The five reviewers are quality gates: this task may not reduce review coverage to
  make capture easier.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Does PostToolUse fire a second time when a backgrounded Agent call completes, or is
  `async_launched` the only firing? (Evidence question — gates everything else.)
- Does SubagentStop fire for a backgrounded subagent, and does its payload carry the
  reviewer's response text? If so, is the capture better relocated to a SubagentStop
  hook covering all five reviewers rather than PostToolUse?
- If no hook can capture the text: synchronous launch, SKILL-written fallback, or
  accept-and-detect (capture lost but loudly reported)? Which is the owner's choice?
- Where does the launched-vs-captured reconciliation live — in
  `security-review-classify --dir` (which knows what it found but not what was
  launched), in a new helper, in a Stop/SubagentStop hook, or in the SKILL?
- What State token represents "reviewer completed fine, capture path absent"? A new
  first-class State (like `deferred`), a reuse of `error`, or a qualifier on the
  existing disposition line?
- Does the fix belong to both exec SKILLs (implementation-exec's five and
  testing-exec's two) or only the five-reviewer MAP?
- Is the plan-review MAP (plan-phase reviewers) affected by the same async behaviour,
  and is it in scope? (Scope question for the owner — the request names changeset
  reviewers only.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 1-2 days.
- [ ] **People**: Does this need >2 people working on different parts? — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — borderline: evidence,
      capture mechanism, and shortfall detection. They are sequential and share one
      surface, so they do not decompose cleanly.
- [x] **Risk**: Are there high-risk components that need isolation? — yes: the outcome
      depends on an external behaviour not yet observed, and one plausible remedy
      touches a standing convention (parallel MAP).
- [ ] **Independence**: Can parts be worked on separately? — no; milestones 2-5 are
      gated on milestone 1's finding.

**Verdict**: 1 signal triggered (Risk). Below the 2-signal threshold — no subtasks. The
risk is managed by making evidence the first milestone and by treating a
convention-touching remedy as an owner decision rather than an exec choice.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 239
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Four of five success criteria met. Every launched reviewer now leaves a verbatim
on-disk report (SubagentStop capture), a shortfall is named and counted by
`--expect`'s `missing:` lines, dispositions come from the deterministic classifier
on every completing path, and the harness's async behaviour is recorded as observed
evidence — the probe found PostToolUse fires once with `async_launched` and never
again, while SubagentStop fires per subagent and carries the text.

The parent-context criterion is **partially met and stated as a cost**: Path A
(sync) redacts, Path B (async) captures but cannot redact, because SubagentStop has
no `updatedToolOutput`. That is recorded in the contract, so it is a stated cost
rather than an unnoticed one — which is what the criterion asked for.

Elapsed: ~3.5 h across three sessions, against a 1–2 day estimate. The estimate's
shape was wrong more than its size: this was an evidence task with a small patch
attached, and implementation exec consumed ~65% of the time while every planning
phase together took under 35 minutes.

The decomposition verdict (1 signal, no subtasks) held. Risk 4 — verification needs
a session boundary — was the one risk that fully materialised, and the only one
planned for concretely; being named here is why it was handled as a sequencing step
rather than a surprise.

## Lessons Learned

- **Making evidence milestone 1 and gating the rest on it was the decision that
  mattered.** The answer redirected the fix from the PostToolUse hook everyone
  assumed was broken to a second hook on a different event. A plan that opened with
  a patch would have patched the wrong hook.
- **Naming the session-boundary dependency at planning time paid off directly.** It
  turned an unverifiable green into a predicted-then-confirmed loop across two
  sessions.
- **Estimate by evidence-uncertainty, not patch size.** "1–2 days, Medium" was right
  in spirit and wrong in shape.
- The Open Decisions list did its job: every one of the seven questions was resolved
  in design or by the probe, and none was silently answered by an exec choice.
