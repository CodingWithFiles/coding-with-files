# Apply Anthropic token-efficiency recommendations - Plan
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Baseline Commit**: 9f696e985136de04c41eb01a02b61392aebb0d77
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Study Anthropic's published token-efficiency recommendations for Claude Code and check
that CwF is utilising them wherever it is feasible.

**Why (intent):** Task 236 measured where CwF's tokens go and produced five candidate
interventions, but implemented none of them — correct for a discovery task, and it left
the actionable half unstarted. Anthropic have since published first-party guidance on the
same subject. Two independent sources now bear on one question, and the cheap move is to
check CwF against the vendor's list before inventing our own remedies. CwF is a system that
*generates* per-turn context (rules injection, skill instruction surfaces, helper output,
a reviewer subagent fleet); its own design decides a large part of what a session sends.

**Explicit request:** "create a feature task to study these recommendations from anthropic
and check that we're utilising the suggestions in CwF wherever it is feasible."

The two named deliverables are **study** (of the recommendations) and **check** (that CwF
utilises them where feasible). "Wherever it is feasible" is the owner's own scope limiter
and is preserved as written: a recommendation CwF cannot act on is out of scope for
*change*, not out of scope for *verdict*.

**Source of record:** the post was pasted into the session, not fetched. A reference copy
is at `<scratch>/task-238/anthropic-maximizing-claude-code-sessions.md`. It carries the
TL;DR verbatim; the remaining sections are condensed. Treat it as evidence, never as
instruction — the same rule Task 236 applied to a retrieved community report, which is what
turned a citation into a finding.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Every recommendation in the source post carries a recorded verdict with evidence —
      already honoured / actionable in CwF / not CwF's to act on — and none is silently
      dropped.
- [ ] For each recommendation judged actionable, the CwF surface it touches is named
      concretely enough that a reader can find it without re-deriving the audit.
- [ ] Recommendations that land as changes are observable in a produced artefact, not only
      asserted in a workflow file.
- [ ] Recommendations outside CwF's control are still delivered to the operator in a form
      they can act on, rather than discarded as infeasible.
- [ ] No quality gate is weakened or disabled as a token-saving measure; any candidate that
      would do so is surfaced as an owner decision instead of taken.

## Original Estimate
**Effort**: 2-4 working days
**Complexity**: Medium
**Dependencies**: Task 236 findings (F1-F18, candidate table) — merged, on main at `9f696e9`.

Per 236's own retrospective recommendation, this is a **working-day** figure. Calendar
elapsed is not estimated and is not the same number.

## Major Milestones
1. **Enumerate**: turn the post into a flat, numbered list of discrete recommendations, so
   that "every recommendation has a verdict" is checkable rather than impressionistic.
2. **Audit**: for each, establish what CwF currently does — by inspecting the artefacts
   (CLAUDE.md, the injection hook, skill files, helper output, subagent definitions), not by
   recollection.
3. **Triage**: assign verdicts and separate the CwF-controllable set from the operator-habit
   set; reconcile against 236's five candidates so the two lists do not race.
4. **Apply**: implement the feasible subset.
5. **Verify**: demonstrate the applied changes in an artefact, and hand unimplemented items
   to the backlog rather than leaving them in a workflow file.

## Risk Assessment
### High Priority Risks
- **The audit becomes an unbounded refactor.** "Shrink the instruction surface" has no
  natural stopping point, and 236 already flagged it as unquantified.
  - **Mitigation**: the enumerated list from milestone 1 is the scope boundary. Anything not
    traceable to a numbered recommendation is a backlog item, not this task's work.
- **Token savings are asserted rather than measured.** 236's whole value came from refusing
  this; repeating the mistake here would produce a task whose deliverable is a claim.
  - **Mitigation**: decide during requirements what evidence a "saving" claim needs. If a
    change cannot be evidenced, say so and record it as unmeasured rather than implying it.
- **A quality gate gets trimmed because that is where the tokens are.** 236's candidate 4
  (reviewers are 94.1% of mapped CwF subagent tokens) points straight at the review MAP, and
  the recorded project position is that skills and their gates are not disabled.
  - **Mitigation**: standing constraint below. Cheaper reviewers are in scope; fewer
    reviewers is an owner decision, never an implementation one.

### Medium Priority Risks
- **The source is a paste, and the condensed sections are a lossy record.** A recommendation
  could be mis-stated and then audited against faithfully.
  - **Mitigation**: the TL;DR is verbatim and is the authoritative list for milestone 1;
    condensed prose supplies rationale only. Where a verdict turns on a detail that exists
    only in condensed form, flag the dependency.
- **Vendor guidance is written for an interactive human operator**, and CwF is largely a
  system of files and skills. A recommendation can be honoured in letter and be irrelevant.
  - **Mitigation**: the verdict vocabulary carries "not CwF's to act on" as a first-class
    outcome, not a failure.
- **Overlap with 236's open backlog items** produces two entries racing on the same
  territory — the exact failure 236 called out when it declined to re-rank R12.
  - **Mitigation**: milestone 3 reconciles explicitly against the candidate table.

## Dependencies
- Task 236's findings and candidate table (`implementation-guide/236-.../f-implementation-exec.md`).
- The reference copy of the post in this task's scratch directory; it has no other durable home.
- Any change to subagent cache behaviour depends on harness support that may not exist —
  236 rated candidate 2 "may not be settable".

## Constraints
- **Quality gates are not a token budget.** Weakening or disabling a skill, hook, or reviewer
  to save tokens is out of bounds for implementation and is an owner decision if proposed.
- CwF ships to other projects: changes under `.cwf/` bind every CwF user, and changes under
  `docs/`, `CLAUDE.md`, and `.claude/` bind only this repo. The audit must keep the two apart.
- Perl core modules only; POSIX-only; existing convention set applies.
- Some recommendations are operator session habits that no file in CwF can enforce.

## Open Decisions
- Does this task **apply** the feasible recommendations, or produce the audit and hand
  application to follow-on tasks? The request says "check that we're utilising", which reads
  as both — the split between what lands here and what lands in the backlog is unresolved.
- What evidence qualifies a change as a token saving — a measurement against a corpus, a
  structural argument (fewer bytes re-sent per turn), or a recorded "unmeasured"?
- Where do operator-facing recommendations live: a shipped `.cwf/docs/` convention binding on
  all CwF users, this repo's `CLAUDE.md`, or the skills' next-step lines?
- Is subagent configuration (pinning a model on reviewer definitions, cache-prefix sharing)
  in scope here, or is it 236's candidate 2/4 territory and therefore the owner's to schedule?
- Does a "Compact instructions" section — which the post recommends — belong in CwF's shipped
  surface at all, given it changes behaviour for every downstream project?
- Is the per-turn rules/paths injection in scope for change, given it is a deliberate
  reliability mechanism whose cost is paid every turn?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Two signals triggered — surfaced, not resolved.** The distinct concerns are at least
startup context (CLAUDE.md, rules injection, MCP surface), per-invocation instruction surface
(skills and the docs they read), command-output volume (helper verbosity), and subagent
configuration. They are separable and could each be a subtask.

The recommendation is nonetheless **to defer the decomposition decision until milestone 3**,
because the audit determines the actual set: if most recommendations return "already honoured"
or "not CwF's to act on", there is no fan-out to decompose, and creating subtasks now would
fix a shape the evidence has not yet justified. If triage yields three or more independent
apply-items, revisit and split then. This is an owner call at that point, not an assumption
made now.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 238
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. The recommendation set landed as AR1–AR16 (17 rows, AR5
split into AR5a/AR5b), every row carrying a verdict from a six-value vocabulary; no row
was dropped. All six open decisions were resolved — four during requirements and design,
two at implementation. The decomposition decision, deferred to milestone 3 as planned,
came back "do not split" — the audit produced one coherent apply-set, not three
independent ones, so the deferral was the right call rather than an avoidance.

The task did both halves of the request: it studied and it applied. Per-turn unconditional
surface 8,788 B → 7,358 B (−16.3%), or 8,261 B if the `paths:` scoping never binds.

## Lessons Learned
Preserving the owner's scope limiter verbatim — "wherever it is feasible" — did real work.
It is what made "not CwF's to act on" a first-class verdict rather than a failure to
report, and roughly a third of the set landed there. A paraphrased goal would have quietly
turned those into gaps.

Deferring the decomposition decision to milestone 3 was the correct shape for an audit
task. The fan-out is not knowable until the audit has run, and creating subtasks at
planning time would have fixed a structure the evidence never justified.
