# Subagent cache-write TTL and prefix sharing - Plan
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Baseline Commit**: ca6ec3573b5272b6a43e708ac49f4551c35dc0e8
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Investigate subagent cache-write TTL and prefix sharing.

**Why (intent):** Task 236 findings F11/F12 named this the largest CwF-controllable
inefficiency the discovery found — every subagent cache write uses the 5-minute TTL while
every main-loop write uses the 1-hour TTL (100.0% vs 0.0%), and CwF subagents re-read each
cache write 3.1 times against the main loop's 39.4, a 12.7-fold gap. Reviewers are 94.1% of
mapped subagent tokens. The word in the backlog item is *investigate*: the point is to
learn whether a longer TTL or a shared prompt prefix across a parallel reviewer MAP is
settable at all, and to record the answer durably so the question is not re-derived. A
documented negative closes the finding just as well as a positive one.

**Explicit request:** "create a discovery task for `Investigate subagent cache-write TTL
and prefix sharing`; but i'm pretty sure that claude code hard codes these TTLs and there's
nothing we can do about it". The stated prior is a hypothesis to test, not a conclusion to
confirm — and it is only about the TTL half, leaving prefix sharing open.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Each of the two questions — is the subagent cache-write TTL settable, and can a
      parallel reviewer MAP share a cached prompt prefix — carries a recorded verdict of
      *settable* / *not settable* / *unresolved*, with the evidence behind it.
- [ ] Every *not settable* verdict rests on a primary source read during the task or an
      observation reproduced during the task, never on inference or recollection.
- [ ] Where a verdict is *settable*, the expected saving is sized against the Task 236
      figures, so any follow-up can be prioritised on magnitude rather than on novelty.
- [ ] A reader coming to the repo later can tell why an option was closed without
      re-running the investigation.
- [ ] The Task 236 backlog item is reconciled — closed, or replaced by follow-up items
      naming what remains.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium
**Dependencies**: Task 236's recorded findings (F6, F11, F12) as the measurement baseline.

## Major Milestones
1. **Evidence sources fixed**: the sources admissible for a verdict are agreed, and the
   read-only constraint on the investigation is stated.
2. **TTL question answered**: verdict recorded with evidence.
3. **Prefix-sharing question answered**: verdict recorded with evidence.
4. **Findings recorded and backlog reconciled**: durable write-up plus backlog reconciliation.

## Risk Assessment
### High Priority Risks
- **Confirmation bias toward the stated prior**: the owner's expectation that the TTLs are
  hard-coded makes a fast "confirmed, nothing to do" the path of least resistance, and a
  wrong negative here silently forfeits the largest measured saving on the board.
  - **Mitigation**: treat "no knob found" as *unresolved*, not as *not settable*. Only a
    primary source or a reproduced observation may close the question negatively.
- **Fabricated or retro-fitted evidence**: an absent primary source invites citing docs
  that were never read, which would make a negative verdict worthless.
  - **Mitigation**: cite only sources read during the task; where no source exists, prefer
    a small reproducible observation over a citation.

### Medium Priority Risks
- **Measurement source under-reports subagents**: Task 236 finding F6 recorded that sibling project E
  under-ingests subagent traffic by at least 10.4%, so any figure re-derived from it
  understates exactly the population under study.
  - **Mitigation**: size anything from the on-disk transcript records, not from sibling project E.
- **Scope creep into building a measurement harness**: "size the saving" can turn into
  instrumenting CwF, which is a different and much larger task.
  - **Mitigation**: the deliverable is a written finding; any tooling that looks necessary
    is recorded as a follow-up rather than built here.
- **Findings go stale**: harness behaviour is not CwF's to hold still, so a verdict can be
  overtaken without notice.
  - **Mitigation**: the write-up states the observation date and the harness version it
    was taken against, so a later reader can judge its currency.

## Dependencies
- Task 236's findings F6, F11 and F12 as the baseline being tested.
- Whatever Anthropic publishes on prompt caching and on subagent execution — availability
  unknown at plan time and itself part of what the investigation establishes.

## Constraints
- **Read-only investigation**: no change to CwF behaviour, agent definitions, or harness
  configuration lands under this task. Anything worth changing becomes a follow-up task.
- The prompt-cache TTL is set by the harness, not by CwF; if no surface exposes it, that is
  a finding and not a failure.
- Any helper written for the investigation is throwaway, and lives in the task scratch dir
  rather than in `.cwf/scripts/`.

## Open Decisions
- What evidence is sufficient to close a question negatively — primary documentation only,
  or does a reproduced observation of harness behaviour also suffice?
- Which sources are in scope: published Anthropic documentation, the Claude Code
  configuration surface, on-disk session transcripts, sibling project E, or a controlled experiment?
- Is a controlled experiment (deliberately varying reviewer prompts to observe cache
  behaviour) in scope, or is the task confined to observing existing records?
- Does "prefix sharing" cover only observing whether sharing occurs today, or also
  identifying what CwF would have to change for reviewers to share a prefix?
- Is the population all subagents, or only the reviewer MAP that accounts for 94.1% of
  mapped subagent tokens?
- Where does the finding live durably — a backlog closure note, a document under
  `.cwf/docs/`, or the retrospective?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — one day of investigation.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — two questions sharing
      one evidence base.
- [ ] **Risk**: Are there high-risk components that need isolation? No — read-only.
- [ ] **Independence**: Can parts be worked on separately? The two questions are separable,
      but both draw on the same evidence gathering, so splitting would duplicate it.

**Result**: 0 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. Both commissioned questions carry recorded verdicts with
evidence (V1, V4 in `f-implementation-exec.md:303-470`), plus two uncommissioned verdicts
(V2, V3) the same evidence base made available. Every negative rests on a primary source read
during the task or an observation reproduced during it — the tiering rule is what kept "no
knob found" from becoming *not settable*. The one saving found is sized against Task 236's
figures with both denominators stated. `BACKLOG.md:2109` retired to `CHANGELOG.md`; four
follow-up entries filed or amended.

Estimate 1 day; actual ~1 hour wall-clock, ~1.5–2M tokens. The wall-clock variance is
meaningless (human-days against agent pace); the token figure is the one that binds, and this
task does not repay its own cost in cache savings. The owner was told this mid-task and
elected to continue for the verdicts.

Under-spend against plan: the induced probe was budgeted at up to 3 invocations and cost 0 —
two same-second MAPs already in the corpus constituted the experiment.

## Lessons Learned
The confirmation-bias risk was correctly identified and its mitigation held — but only
because it was mechanised as a tiering rule rather than left as an intention. The related
design prior P1 (do not close a verdict over an unvaried lever) was *not* mechanised, and was
duly violated: V1 first shipped `n/a (resolved)` over `ENABLE_PROMPT_CACHING_1H`, a variable
unset on 100% of the corpus. A reviewer caught it. Writing a prior down does not enforce it.

Estimate discovery tasks in tokens, not days.
