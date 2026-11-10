# Assess re-review limit and finding relevance - Plan
**Task**: 304 (discovery)

## Task Reference
- **Tracker ID**: internal-304
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/304-assess-re-review-limit-and-finding-relevance
- **Baseline Commit**: 71898e1bbf4f237de64d59cc0cba658d86f85e73
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Produce evidence-based data and analysis on the review-round subsystem, so the owner can
decide how re-reviews should be limited and which reviewer findings deserve action.

**Why (intent):** review rounds have no stated design by intent (a PoC modelled on human
PR review; the owner's plan is empirical convergence). Rounds past the useful point chase
their own tail (302.6 f-: 10 rounds, 8–10 reviewing fixes to fixes), and reviewer
findings can drive gold-plating over trivial matters. We want the code correct, secure
and simple, and the review process to serve that goal rather than cost more than it saves.

**Explicit request:** (owner, 2026-11-06, verbatim in intent)
1. Assess whether we can set up a better limit for the number of re-reviews: should it
   still be a number? Should it be a trigger (e.g. whenever we have below a certain
   number of items)?
2. Check our history of decisions: the model's vs the owner's.
3. Assess the relevance of items suggested by the reviewers, taking a risk-management
   approach: how important is this? How frequently will it happen? Can we remove it? Can
   we remove the item, feature or method we're using so that the problem is moot, without
   compromising the goal of the task or project?
4. Assess the history of our tasks since we introduced review rounds, and how well we
   have done.

A discovery task's deliverable is the evidence: the exec phases produce the data,
analysis and understanding; the plan phases exist to make sure they do. This task
**does not change** the review subsystem or any shipped CwF code: recommendations are
outputs for the owner to decide on, not changes made here.

## Success Criteria
- [ ] Each of the four requested questions has a written answer that cites the evidence
      behind it (task numbers, counts) and states its confidence and coverage gaps.
- [ ] Candidate stopping rules for re-review (a fixed count, a trigger on remaining
      findings, any other the evidence suggests) are each scored against the recorded
      history, i.e. what each would have stopped, kept and cost, with one recommendation the
      owner can accept or reject.
- [ ] Every recorded decision at a round limit is listed with the model's recommendation,
      the owner's choice, and what the following round(s) actually found.
- [ ] The reviewer findings in scope are each classified by importance, likelihood and
      outcome (fixed / made moot by removal / waived / gold-plating), and the distribution
      is reported per lens and per era of the review subsystem.
- [ ] Another reader can regenerate every count in the report from the method and data
      committed with the task.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 4 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 9 h
**Complexity**: Medium
**Dependencies**: review records under `implementation-guide/` (changeset/plan review
reports, round and disposition records), checkpoints branches, BACKLOG `Identified in`
lines, session transcripts, `~/cwf-correctness-and-efficiency-assessment.md`

## Major Milestones
1. **Evidence inventory**: every source located, its coverage (tasks, eras, gaps) known.
2. **Dataset**: rounds, findings and decisions extracted into a form that can be counted.
3. **Classification**: findings and decisions classified against an explicit rubric.
4. **Analysis**: the four questions answered; stopping rules scored against history.
5. **Report**: findings and recommendations written up for the owner.

## Risk Assessment
### High Priority Risks
- **Confounded eras**: the subsystem changed during the period it is measured over
  (round limit, plan reviews, preservation, 302.6 prior-round fix), so pooled counts mislead.
  - **Mitigation**: stratify every measure by era of the subsystem; report per era.
- **Classification is judgement**: importance, likelihood and "gold-plating" are stochastic
  calls, and the model classifying its own past advice is biased.
  - **Mitigation**: written rubric fixed before classification; the owner spot-checks a
    sample; report disagreements, not only totals.
- **The model's recommendations may not be on disk**: owner choices are recorded, but the
  recommendation offered may live only in transcripts.
  - **Mitigation**: inventory transcript and sibling project E coverage first; report the share of
    decisions with a known recommendation as a coverage figure.

### Medium Priority Risks
- **Corpus size** (~3.8k review files): reading it in context is costly.
  - **Mitigation**: deterministic extraction in scripts; the model reads only what needs
    judgement, by sample where a census isn't needed.
- **Hindsight bias** in "how well we've done".
  - **Mitigation**: prefer objective outcome measures (rework, escapes found later) over
    retrospective opinion.

## Dependencies
- Read access to the review corpus, checkpoints branches and transcripts.
- Owner time for the classification spot-check and the plan review.

## Constraints
- No change to the review subsystem or shipped CwF code in this task.
- Deterministic extraction belongs in scripts (Perl, core modules only), not in context.
- `implementation-guide/` task history is evidence and is not rewritten.

## Open Decisions
- What is the unit of analysis: finding, round, phase, or task (or several)?
- Census or sample of findings, and if sample, how is it drawn?
- Which task marks the start of review rounds, and how are eras of the subsystem bounded?
- What counts as a "decision" and where is each side read from (recorded owner choices,
  question-tool results, transcript text)?
- What scales are used for importance and likelihood, and what defines "gold-plating"
  and "moot by removal"?
- Which objective measures answer "how well have we done" (rework rate, escape rate,
  effort/tokens per task, others)?
- Where do the dataset, scripts and report live (task directory, scratch, elsewhere)?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No (~9 h)
- [ ] **People**: Does this need >2 people? No
- [ ] **Complexity**: 3+ distinct concerns? No: four questions over one subsystem and one shared dataset
- [ ] **Risk**: High-risk components needing isolation? No: read-only analysis
- [x] **Independence**: Can parts be worked on separately? Partly, but all four questions share the dataset

One signal, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Phase finished; see the phase content above and `j-retrospective.md` (Variance Analysis).

## Lessons Learned
See `j-retrospective.md` (Key Learnings).
