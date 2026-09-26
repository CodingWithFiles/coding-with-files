# Why changeset verdicts are always findings - Plan
**Task**: 246 (discovery)

## Task Reference
- **Task ID**: internal-246
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/246-why-changeset-verdicts-are-always-findings
- **Baseline Commit**: 63b3bc1bdbce59d8eb8d5ea77bde47412c51e18a
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Determine why post-Task-239 changeset reviewer verdicts are 100% `findings`, and whether
that rate reflects a thorough reviewer set or an under-calibrated one.

**Why (intent):** Task 245 separated two mechanisms and found the remaining context cost
sits in the **read rule**, whose claw-back scales with the `findings` rate: capture saves
98.2% gross, the read rule returns 61.3%, net 36.9%
(`implementation-guide/245-discovery-measure-report-capture-context-saving/f-implementation-exec.md:195-211`).
Because post-239 changeset verdicts are 100% `findings`, the read rule fires on every
reviewer and the `no findings` fast path is never taken. But context economy is the lesser
stake. A reviewer set that never returns clean carries no information in its verdict — the
verdict stops being a signal and becomes a constant. If the rate is genuine, the reviewers
are earning their cost and the read rule needs a different remedy; if it is
over-reporting, every downstream consumer of a verdict has been reading noise.

**Explicit request:** verbatim — "`Highest-value follow-up named in the retrospective: why
are post-239 changeset verdicts 100% findings — a reviewer set that never returns clean is
either very thorough or under-calibrated.`; ok, create a task for this please".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [x] The inherited 100%-`findings` figure is independently re-verified before anything is
      built on it, and the record states whether it held.
- [x] The record answers "thorough or under-calibrated" with evidence, **or** names
      precisely which of the two the available evidence cannot distinguish and why —
      an honest non-answer is an acceptable outcome, a silent one is not.
- [x] The apparent change of regime at Task 239 is either shown to be real or shown to be
      an artefact of the confounds it is entangled with (era, task directory, retention).
- [x] Reviewer output is assessed at a granularity finer than the verdict, so that
      "returned `findings`" is separated from "said something the author acted on".
- [x] Every conclusion is marked as measured or inferred, and any gate or scope decision
      relied upon is read before being characterised.
- [x] The task ends with a stated disposition — including "no change warranted" as a
      live option — rather than an implied mandate to adjust the reviewers.

## Original Estimate
**Effort**: 1 session
**Complexity**: Medium
**Dependencies**: Task 245's corpus and verdict tally; the reviewer agent definitions;
the wf-step files that record which findings the author applied.

## Major Milestones
1. **Re-verify the premise**: confirm or refute the 100% figure and the 28-row denominator
   from the artefacts themselves, not from Task 245's summary of them.
2. **Establish what the corpus can and cannot support**: fix the denominator, the
   survivorship loss, and the confounds before any rate is interpreted.
3. **Measure acceptance, not just incidence**: for a bounded sample, distinguish findings
   the author applied from findings the author rejected or judged out of scope.
4. **Test the regime-change hypothesis**: weigh Task 239 against the competing explanation
   that later reviewer-behaviour changes (Tasks 242, 243, 244) or directory clustering
   account for the shift.
5. **Reach a disposition**: calibration verdict, and what — if anything — should change.

## Risk Assessment

### High Priority Risks
- **No ground truth for "should this have been a finding"**: calibration needs a
  correctness reference the corpus does not contain. Substituting my own judgement for
  that reference would produce a confident but circular answer.
  - **Mitigation**: prefer an independently recorded proxy — the author's own
    applied/rejected decisions, already written into the wf files at review time — over
    fresh adjudication by me. State it as a proxy, with its bias named.
- **The premise may be as wrong as the last two were**: Task 245's central learning was
  that an inherited explanation deserves the same verification as an inherited number
  (`.../j-retrospective.md:91-96`), and two of its own inherited premises were false.
  - **Mitigation**: Milestone 1 exists solely to re-derive the figure before use; treat
    the retrospective as a pointer to evidence, never as the evidence.
- **Asserting a negative without reading the gate**: the repeated failure in Task 245
  (`.../j-retrospective.md:73-77`) was concluding a mechanism was broken without reading
  the scope decision governing it.
  - **Mitigation**: before characterising any reviewer as under-calibrated, read that
    reviewer's own definition of what its `no findings` verdict means — the ten agent
    files each state one.

### Medium Priority Risks
- **Confounds are structural, not incidental**: all 12 `no findings` observations come
  from exactly two task directories (233, 234), so era, directory and retention age are
  entangled and cannot be separated by stratifying alone.
  - **Mitigation**: state the confound as a limit on the claim rather than modelling
    around it with a sample this small.
- **Self-contamination**: this task's own review MAPs will add changeset-family rows to
  the very corpus under study.
  - **Mitigation**: decide inclusion in advance and record it before any number is
    computed, as Task 245 did with its pre-registration.
- **Bulk enumeration in the parent context**: Task 245 accepted this cost and its
  reviewer was right that a subagent was the correct shape (`.../j-retrospective.md:85-87`).
  - **Mitigation**: push corpus enumeration and classification out of the parent context.

## Dependencies
- Task 245's artefact corpus and its verdict tally
  (`implementation-guide/245-.../f-implementation-exec.md:104-117`) — as a starting
  pointer, subject to Milestone 1 re-verification.
- The ten reviewer definitions in `.claude/agents/`, each of which states its own
  `no findings` condition.
- The wf-step files of tasks in range, which record per-reviewer verdicts and which
  findings were applied.
- Read-only throughout: no dependency on changing any reviewer.

## Constraints
- **Discovery task**: the deliverable is a record and a disposition, not a code change.
  Any remediation is a separate task unless the owner decides otherwise.
- **Retention-bounded**: the corpus is what survives on disk; reviews that ran but left
  no artefact are unobservable, and historical capture-failure is structurally invisible
  (`.../f-implementation-exec.md:121-124`).
- **Small n**: 28 post-239 changeset rows, 21 pre-239, from a handful of directories.
  Conclusions must be sized to that.
- Agent definitions are session-cached, so any live behavioural check reflects the
  definitions loaded at session start.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- What is the unit of analysis — the verdict, the individual finding, or the finding the
  author applied? The answer decides what "100%" is even a rate of.
- What evidence would count as demonstrating under-calibration, and what would count as
  demonstrating thoroughness? Both need stating before either is looked for.
- Is the scope changeset-family only, or does it include the plan family (0 `no findings`
  in 30 observations, but from just two directories)?
- Do this task's own review MAPs count as corpus rows, or are they excluded as
  self-observation?
- Is the acceptance proxy (author applied vs rejected) sound enough to carry the
  conclusion, or does it merely relocate the ground-truth problem?
- If under-calibration is found, does remediation belong in this task or a follow-up?
- Where does corpus enumeration run, given the parent-context cost noted in Task 245?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — one session, read-only.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one question
      (calibration), examined at two granularities.
- [ ] **Risk**: Are there high-risk components that need isolation? No — read-only;
      the risks are inferential, not operational.
- [ ] **Independence**: Can parts be worked on separately? No — the milestones are
      strictly sequential; each depends on the prior one's denominator.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 246
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six success criteria met; all five milestones reached. Answer: the reviewers are
**thorough, not under-calibrated** — D1.1 contract comparison 5 of 5, D1.2 acceptance
92.9–100%. D1.4's pre-registered refutation condition was met in full, so its consequence
binds: **no reviewer change**.

The premise did not survive re-verification as inherited. The live corpus is **42 of 42
`findings`, zero `no findings` in either stratum**; the pre/post-239 contrast rested
entirely on evicted tasks 233/234, so pre-239 is 13/13 too and there is no regime change
left to explain. Five `error` rows are Task 243 test fixtures (sha256-verified this phase),
not verdicts. Denominator delta against Task 245's 28/21/12 recorded as retention loss per
the owner-directed re-baseline at `c882113`.

Estimate of 1 session held exactly.

## Lessons Learned
- **Milestone 1 justified itself.** The risk register's "the premise may be as wrong as the
  last two were" was the correct call: the inherited framing dissolved under re-derivation.
- **The "no ground truth" risk was handled by proxy, not by adjudication.** Using the
  author's own recorded applied/rejected decisions kept the answer from being circular; the
  proxy's bias is named in `f-implementation-exec.md` Step 4.
- **The "assert a negative without reading the gate" risk did not recur.** Every D1.1
  verdict quotes the reviewer's own stated clean condition from its agent file.
- **The self-contamination decision paid off.** Deciding inclusion in advance meant this
  task's own fifteen plan-review rows could be *reported* as data without being *counted* —
  no post-hoc judgement call about a number already visible.
- **Success criteria written outcome-shaped were directly checkable.** "Names precisely
  which of the two the evidence cannot distinguish" left an honest non-answer available; it
  was not needed, but its availability is why the affirmative answer is worth something.
