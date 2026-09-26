# Increase CwF token efficiency - Plan
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Baseline Commit**: c6f39769aaa08d51097216354aa79702019bcc5e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Increase CwF token efficiency.

**Why (intent):** CwF usage consumes a material and growing share of the capacity
available under a **Claude Max 20× plan**, whose binding constraint is the weekly cap.
The snapshot captured at task creation showed a substantial share of the overage credit
allowance spent with six days of the period remaining, and 13% of the weekly all-models
limit. The cost is concentrated in cache reads (Opus 5: 5.0m cache read against 36.2k
output), which points at context volume multiplied by request count rather than at
generation length.

*(Revised during design — the original wording framed this as a monetary problem against a
named credit balance. It is a **capacity** problem with a cost tail: on a Max 20× plan
marginal token cost is zero in money until the cap is reached. See V13/FR9/FR10. Absolute
subscription and credit amounts are deliberately not recorded — they are private financial
data and nothing here depends on them.)*

Left undiagnosed, this constrains how much CwF work is affordable per period, and — per
the work-allocation framework discussed alongside this task — capacity is what determines
whether verification steps such as review subagents can be afforded at all. Cheaper is
therefore not merely economy; it is what keeps quality gates fundable.

**Explicit request:** Every deliverable named by the owner, preserved:

1. "create a discovery task to see how we can increase our token efficiency", supplied
   with `/usage` context data spanning "CwF usage over a number of repos not just this
   repo".
2. "search online to see how token efficiency can be achieved with newer claude models
   (opus 4.8, opus 5, sonnet 5) as these models tend to be chattier than older models".
3. "examine where the models have to 're-discover' information about a project rather
   than accessing information it had previously discovered but don't carry over from one
   session to the next; so code relationships, conventions, abstractions, etc. so please
   search online for tooling or methodologies that can help us reduce re-work."
4. "use the sibling project E tools to do deep analysis of how the agent harness is performing, don't
   get just one or two examples and assume that's the case for all our use."

Deliverables 2–4 are recorded in full, with lines of enquiry and known caveats, in the
task scratch directory: `usage-snapshot-2026-07-26.md` and `scope-additions.md`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope tension surfaced for owner decision (not resolved here):** request 2 carries the
premise that newer models are chattier. The captured usage data points away from that
premise for *output* specifically — output is roughly 0.7% of Opus 5 token volume. The
premise is retained as stated and will be **tested**, not assumed and not discarded. If
it is not borne out, that is itself a finding to report rather than grounds to drop the
research, because the model-specific caching and context-control questions remain live
regardless of whether chattiness is the mechanism.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The dominant contributors to CwF token cost are identified and quantified against a
      stated denominator, with frequency and cost reported separately and the
      distribution — not only the mean — given for each.
- [ ] The extent of cross-session rediscovery of project knowledge (code relationships,
      conventions, abstractions) is measured against a baseline drawn from the existing
      record, such that any later change can be shown to have moved it.
- [ ] Every claim about harness behaviour is population-level: it states the population
      and its size, says whether the corpus was enumerated or sampled, and — where
      sampled — why the selection is not self-confirming.
- [ ] External findings on model-specific efficiency and on rediscovery-reduction
      approaches are recorded with sources actually retrieved during the task; no claim
      rests on recalled or reconstructed citation, and vendor-originated figures are
      marked as unverified unless independently reproduced.
- [ ] A prioritised set of candidate interventions is produced, each carrying its expected
      saving, its own recurring cost, its risk, and the evidence supporting it — sufficient
      for the owner to decide what to pursue without repeating the analysis.

## Original Estimate
**Effort**: 3-5 days
**Complexity**: High
**Dependencies**: See Dependencies section

## Major Milestones
1. **Corpus capture**: Preserve the evidence before it expires — harness transcripts are
   subject to a 30-day default retention and the oldest local sessions are already at that
   edge. Nothing else in this task is reproducible once the window closes.
2. **Baseline measurement**: Establish where tokens are actually going across the corpus,
   and how much of it is rediscovery, using triangulation across transcripts, the sibling project E
   store, and git task cadence.
3. **External research**: Model-specific efficiency guidance (Opus 4.8, Opus 5, Sonnet 5)
   and the tooling/methodology survey for reducing cross-session re-work.
4. **Candidate interventions**: Convert findings into a prioritised, costed, evidenced
   list — including the option of changing nothing where evidence does not support action.
5. **Handoff**: Emit follow-on tasks or backlog items for whatever the owner elects to
   pursue. This task discovers and recommends; it does not implement.

## Risk Assessment
### High Priority Risks
- **Evidence expires mid-task**: Harness transcript retention defaults to 30 days and is
  not configured in any settings layer. The subagent transcripts — the only record of
  subagent tool calls, and the largest single share of usage — are the most perishable and
  least reconstructible part of the corpus.
  - **Mitigation**: Treat capture as milestone 1, ahead of all analysis. Do not begin
    measurement against a live directory that a retention sweep can empty underneath it.

- **Anecdote masquerading as finding**: It is cheap to find one session confirming any
  hypothesis. Acting on a false generalisation would misdirect a change to the whole
  workflow, and the cost of that error is far higher than the cost of the analysis.
  - **Mitigation**: The five rules recorded in `scope-additions.md` are binding, not
    advisory — denominator, enumerated-vs-sampled, distribution, frequency-vs-cost, and a
    deliberate search for the disconfirming case.

- **Remedy costs more than the disease**: Interventions that persist context are charged
  on every turn. An always-loaded artefact intended to prevent rediscovery can exceed the
  cost of the rediscovery it prevents, and would do so invisibly.
  - **Mitigation**: Require every candidate intervention to carry its own recurring cost
    alongside its expected saving. A saving quoted without its carrying cost is not a
    finding.

### Medium Priority Risks
- **Unverified external claims drive adoption**: The reduction figures already encountered
  in preliminary searching (≈10x, ≈99%, 91.9%) originate from vendor or vendor-adjacent
  sources and describe other codebases under unstated conditions.
  - **Mitigation**: Such figures may motivate investigation but may not, on their own,
    justify adoption. Reproduce locally or mark the recommendation as unevidenced.

- **Measurement blind spot**: Some CLI auxiliary calls — compaction and `--resume`
  summaries, web-search processing — are billed but never appear in transcripts.
  Transcript-derived totals are a floor, not a total.
  - **Mitigation**: Reconcile against `/usage` explicitly and account for the gap as a
    known omission rather than absorbing it as error.

- **Stale persisted knowledge**: Any mechanism that carries project knowledge across
  sessions can drift from the code and then produce confident wrong answers — a worse
  outcome than rediscovering correctly.
  - **Mitigation**: Require an invalidation story from every candidate mechanism; treat
    absence of one as disqualifying rather than as a later refinement.

- **Discovery fails to converge**: Four distinct concerns, two of them open-ended external
  surveys, with no natural stopping point.
  - **Mitigation**: Fix the stopping condition in the requirements phase, expressed as
    evidence sufficient to decide rather than as exhaustive coverage.

## Dependencies
- **Harness transcripts on this machine** — main-session JSONL plus the sibling
  `subagents/agent-*.jsonl` and `agent-*.meta.json`. Subagent activity is not inlined into
  the main transcript; the join is `meta.json`'s `toolUseId`. Local sessions only.
- **sibling project E MCP availability**, queried with user_email `github@mattkeenan.net`. The harness
  email returns nothing and reads as an empty corpus. sibling project E is not a complete index of the
  workflow record — the security-review corpus lives on disk in the `f-`/`g-` exec files —
  so it is one retrieval path to cross-check, never the sole source.
- **The `implementation-guide/` corpus in git** — 235 prior tasks, permanent retention,
  and the only part of the evidence not subject to expiry.
- **Network reachability for vendor documentation.** The sandbox restricts fetching to an
  allowlist; the caching documentation attempt during scoping hit a cross-host redirect
  that was not followed. Confirm reachability before depending on any external source.
- **The `/usage` figures themselves** are machine-local and exclude other devices and
  claude.ai, so they cannot be treated as a complete account of spend.

## Constraints
- **Read-only with respect to the corpus under study.** Analysis must not modify the
  workflow files, transcripts, or history it is measuring.
- **Point-in-time data.** The usage snapshot is dated 2026-07-26 and the prior token-burn
  diagnosis is explicitly point-in-time; both are to be re-derived, not cited as current.
- **Retrieval over recall.** The assistant knowledge cutoff precedes the models in
  question, so any claim about Opus 4.8, Opus 5, or Sonnet 5 behaviour must come from a
  source read during the task.
- **Discovery only.** This task produces findings and recommendations. Implementing any
  reallocation or adopting any tooling is separate, subsequent work.
- **Cross-repo evidence, single-repo delivery.** The usage data spans several repositories
  but the artefacts land here, so findings must distinguish what is CwF-general from what
  is specific to this repository.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.

- What form should the captured corpus take, and where should it live, given it must
  outlive a 30-day retention sweep without being committed to this repository?
- Should measurement be performed by a reusable helper or by one-off analysis for this
  task alone? A helper is only warranted if the measurement is to be repeated to verify
  later interventions — which is itself an open question.
- What is the unit of attribution for cost: workflow phase, skill, subagent type, session,
  or task? The `/usage` breakdown mixes several and its categories explicitly overlap.
- How is "rediscovery" operationally defined so that it can be counted rather than
  asserted — and what distinguishes legitimate re-reading from wasteful re-derivation?
- Which retrieval surfaces count as in-scope for the rediscovery survey: only what this
  harness already exposes, or externally sourced tooling as well?
- What is the stopping condition for each of the two external surveys?
- Does the output of this task belong in `docs/conventions/` (CwF maintainers) or
  `.cwf/docs/conventions/` (all CwF users), or neither?
- What relationship does this task hold to the backlog item "Discover a
  deterministic/stochastic work-allocation framework for CwF", whose aggregation dimension
  addresses the same lever? Are they merged, sequenced, or bounded against each other?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? If yes, consider decomposition — *borderline.
      Estimated 3-5 days, but both external surveys are open-ended and could exceed it.*
- [ ] **People**: Does this need >2 people working on different parts? — *No. Single
      maintainer.*
- [x] **Complexity**: Does this involve 3+ distinct concerns? — *Yes, four: cost
      attribution analysis; cross-session rediscovery measurement; external model-specific
      research; external tooling/methodology survey.*
- [ ] **Risk**: Are there high-risk components that need isolation? — *No. Discovery
      produces findings; blast radius is limited to the recommendations, which the owner
      reviews before anything is acted on.*
- [x] **Independence**: Can parts be worked on separately? — *Yes. The two external
      surveys are independent of the local analysis and of each other.*

**Three signals triggered — decomposition is indicated, and is nonetheless not
recommended here.** Surfaced as an owner decision rather than resolved unilaterally.

The reasoning: decomposing a discovery task before its shape is known fixes boundaries
using exactly the understanding the discovery exists to produce. The four concerns are
separable as *activities* but not as *conclusions* — the whole point of the cross-source
triangulation requirement is that no single strand is trustworthy alone, and splitting
them into subtasks with independent workflows would institutionalise the anecdote risk
this task is specifically constructed to avoid.

The recommendation is therefore to keep this as one discovery whose **output** is
decomposition: a prioritised set of follow-on tasks, each properly scoped by what was
learned. If the owner prefers subtasks up front, the natural cut is local-analysis versus
external-research, since those differ in method, in evidence source, and in confidence.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 236
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. Eighteen findings (F1-F18); five candidate interventions
each carrying expected saving, recurring cost, risk, evidence and a confirming measurement;
four new backlog entries plus one re-ranking. Nothing implemented — correct for discovery.

The scope tension surfaced here was **resolved by test, as planned**: "newer models are
chattier" is refuted in direction (Opus 5 mean output 824.1 against Opus 4.8's 1,019.9) and
declared **unmakeable in attribution** — Opus 5 appears only in the final nine days, so
model is perfectly confounded with period. Reported as a finding, not used as grounds to
drop the research, exactly as this plan required.

The decomposition recommendation — three signals triggered, decompose anyway not
recommended — **held**. The four concerns proved separable as activities but not as
conclusions; the cross-source triangulation that would have been split across subtasks is
what produced F6/F7 and caught two wrong figures.

Milestone 1 (corpus capture) was **deleted during design** in favour of query-in-place. The
perishability premise behind it was then confirmed by measurement (the transcript tree lost
roughly half its files mid-task), so the decision was right for a different reason than
recorded. See j-retrospective.md.

## Lessons Learned
- The 3-5 day estimate was accurate in **working** days and misleading read as calendar
  days (18 elapsed, 3 sessions). Nothing in the template distinguishes them, and for a task
  whose evidence expires the distinction is load-bearing.
- Recording the "Why" separately from the "Explicit request" is what allowed the goal to be
  re-framed from monetary to capacity during design without losing any named deliverable.
- The top risk was correctly identified and its mitigation was then removed. It fired, and
  was survivable only through the instrument chosen instead. Removing a mitigation deserves
  the same scrutiny as adding a risk.
