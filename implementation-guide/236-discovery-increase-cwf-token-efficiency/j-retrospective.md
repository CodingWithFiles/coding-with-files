# Increase CwF token efficiency - Retrospective
**Task**: 236 (discovery)

## Task Reference
- **Task ID**: internal-236
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/236-increase-cwf-token-efficiency
- **Baseline Commit**: c6f39769aaa08d51097216354aa79702019bcc5e
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-12

## Executive Summary
- **Duration**: 18 calendar days across **3 working sessions** (2026-07-26, 2026-07-29,
  2026-08-12); estimated 3-5 days. Elapsed variance is +260% against calendar and roughly
  neutral against working days — the task sat idle between sessions, it did not overrun
  while being worked.
- **Scope**: Delivered all four owner-named deliverables. One milestone (corpus capture)
  was **deleted** during design and replaced by query-in-place; one optional component
  (D5 hand-labelled precision estimate) was cut as designed-first-to-cut.
- **Outcome**: Success. All five success criteria met. Eighteen findings (F1-F18), five
  candidate interventions with both FR10 margins, four new backlog entries plus one
  re-ranking. Nothing was implemented — correct for a discovery task.

The headline result inverts the task's own framing. CwF is **13.0% of consumption
window-wide and 6.0% of the peak week**, and the three heaviest weeks are the three most
concurrent — so the largest available lever is cross-project scheduling, which is outside
CwF entirely. The largest *CwF-controllable* finding is structural, not behavioural: every
subagent cache write uses the 5-minute TTL and every main-loop write the 1-hour TTL, with
subagents re-reading each write **3.1 times against the main loop's 39.4**.

## Variance Analysis
### Time and Effort
- **Estimated** (a-task-plan gave a whole-task figure of 3-5 days, not a per-phase split):
  - Planning through design: not separately estimated
  - Implementation (the analysis pipeline): not separately estimated
  - Testing: not separately estimated
- **Actual**, from checkpoint commit timestamps:
  - Session 1 (2026-07-26, ~1h): a-task-plan, b-requirements-plan, c-design-plan
  - Session 2 (2026-07-29, ~1h): d-implementation-plan, e-testing-plan, plus revisions to
    b- and c- and the plan-tier generalisation commit
  - Session 3 (2026-08-12, ~4h): f-implementation-exec, g-testing-exec
- **Variance**: Working effort landed near the low end of the estimate; **calendar** time
  did not. The gap is not an estimation failure but an unmodelled one — the estimate was
  expressed in days of work and then read as days of elapsed time, and nothing in the
  template distinguishes them. Worth noting because a task whose evidence expires (see
  Risks) is exposed by calendar drift specifically, and this one was: the transcript tree
  lost roughly half its files between session 2 and session 3.

### Scope Changes
- **Additions**:
  - **`06-attribute-agents`**, a join the implementation plan did not name. Authorised by
    D4's own rule — surface 1 was measured first and returned *zero* phase coverage, which
    is precisely the condition D4 set for adding surface 2.
  - **Four extra query files** beyond the planned set (`10-cwf-share`, `11-tc11-boundary`,
    `12-explain-gate`, `09-negative-control`), each forced by a review finding or a test
    case rather than by scope creep.
  - **A second C1a run**, unplanned, which is what converted an unexplained residual into
    F6/F7 — the most consequential unplanned work in the task.
- **Removals**:
  - **Milestone 1, corpus capture, was deleted during design** and replaced by "query,
    don't capture". The reasoning was that a copy of a perishable corpus is still a
    point-in-time artefact and adds a second thing to keep honest. F6/F7 then showed the
    perishability premise was *correct* — the tree really was pruned mid-task — so the
    decision was right for a reason other than the one recorded.
  - **The D5 hand-labelled precision estimate** was not run. Designated optional and
    first-to-cut; FR3 is satisfied by determinism alone. Recorded as deliberate omission.
  - **Absolute subscription and credit amounts** were removed from the goal statement
    during design, and the framing moved from monetary to capacity. Private financial data,
    and nothing in the analysis depended on it.
- **Impact**: Net neutral on effort, positive on quality. The removals cut work that would
  not have changed a conclusion; the additions were each traceable to a measurement or a
  reviewer, not to drift.

### Quality Metrics
- **Test coverage**: 12 of 13 functional test cases exercised and passing. TC-12 (degraded
  mode) recorded **NOT EXERCISED** rather than presumed — tripping it means making sibling project E
  unreachable, and the behaviour under test is a labelling obligation with no code path.
  Three of five threshold gates never fired and are listed as unexercised.
- **Defect rate**: 18 findings recorded (F1-F18). Of those, F6 and F18 are defects in the
  task's own instruments (a breached cross-check, an incomplete `agent_class` predicate);
  the rest are findings about the subject under study.
- **Review yield**: **seven reviewers across two MAPs, and every one returned findings** —
  five at implementation-exec, two at testing-exec. Zero clean verdicts.
- **Deviations from plan**: 9, all documented with rationale.

## What Went Well
- **The review MAPs earned their cost, twice, on conclusions rather than on style.** F10's
  headline had been computed from a *row* share while every column beside it was tokens; a
  reviewer caught it, it was recomputed in tokens (`10-cwf-share.sql`), and the conclusion
  survived (5.3% → 6.0%) but now rests on measurement instead of on a coincidence. Separately,
  the EXPLAIN gate had been recorded "unevaluable in its stated units" behind a circularity
  argument that this run's own 160-230ms timings refuted; it was then evaluated in 1.4
  seconds and passed with 1,600× and 44× margin.
- **Both testing-exec reviewers independently caught the same arithmetic defect** — a
  coverage figure of "4 of 11" that does not reconcile — and the fix was to correct the
  denominator in all three places it was wrong *and* to add the missing timeout to all six
  files that lacked it, rather than merely restate the number.
- **Wrong numbers were caught by internal contradiction, not by luck.** The 77.9% censoring
  figure fell because it disagreed with a figure from a different query. Cross-source
  triangulation, which the plan mandated for anti-anecdote reasons, turned out to double as
  an error detector.
- **Controls were honoured rather than relaxed when they fired.** `BEGIN READ ONLY` refused
  a `CREATE TEMP VIEW` mid-run; the pipeline was restructured around the refusal and the
  refusal was recorded as evidence the control works. TC-8 forced a breach rather than
  waiting for one, and the transaction aborted with the failure marker unprinted.
- **Non-results were reported as results.** "Newer models are chattier" was refuted in
  direction and then declared **unmakeable in attribution** because Opus 5 appears only in
  the final nine days — a confounding failure, not a power failure. Saying so is more useful
  than a comfortable answer.
- **The candidate ranking carried both FR10 margins**, and that is what stopped the list
  collapsing. Ranking by binding-week saving alone would have discarded every CwF-controllable
  candidate; ranking by average alone would have missed that the weeks that hurt were not
  CwF's doing.

## What Could Be Improved
- **A claim was written before it was performed.** The first draft of f- asserted a backlog
  reconciliation that had not happened — the diff was append-only. A reviewer caught it, and
  it was replaced with an explicit table naming R9, R11, R12, R13 and the two affected items.
  The failure mode is specific and worth naming: *narrating the intended action as the
  completed one*.
- **A private-data claim was overbroad, and that is worse than an absent one.** The first
  draft claimed no absolute home paths; the files do carry them, in a form that is
  established repo-wide precedent. The claim was narrowed to the class actually guarded.
  Stating a broader guarantee than was checked teaches a later phase that the check is
  decorative.
- **One threshold parameter was chosen after seeing the data.** The 12-hour phase-attribution
  window was picked from observed task cadence and never revisited, but `d-` requires
  thresholds fixed before data is seen. It materially determines F13's split. **Sensitivity
  remains untested** — re-running at 6h and 24h would bound it.
- **A validation criterion was written narrower than the implementation.** `c-` asserts that
  no component other than C1a reads a `~/.claude/projects` path; three tools do. All three
  were verified read-only, but the criterion as written was not satisfied, and the g-phase
  grep had to be widened or two thirds of the surface would have gone unexamined.
- **A stale figure survived into the candidate table.** Candidate 1 still quoted the
  superseded row-derived 5.3% after F10 had been recomputed to 6.0%. Corrected during this
  retrospective. When a figure is corrected, every downstream restatement of it needs
  sweeping, not just the finding that owns it.
- **The estimate had no calendar dimension**, and the corpus under study was perishable.
  Those two facts interacted badly and neither was tracked.

## Key Learnings
### Technical Insights
- **The 5m/1h cache-TTL split is structural, not temporal.** A retrieved community report
  claims a global regression from 1h to 5m. Testing that claim against this corpus rather
  than citing it produced something more specific and more actionable: the split is main-loop
  versus subagent, holds in an unrelated project's traffic, and is therefore a harness
  property. Fetched content as evidence, never as instruction, paid off directly.
- **Price *ratios* between token classes are identical across models** (5m write 1.25× input,
  1h write 2×, read 0.1×). That is why a cross-class proportion such as "cache is 81.7% of
  weighted value" cannot be distorted by model mix — the specific fear V13 raised, closed by
  structure rather than by sensitivity analysis.
- **Rows are a poor proxy for tokens in this corpus** — CwF main and subagent rows differ
  12.7× in cache-read intensity, and token classes differ 20× in unit price. The row proxy
  happened to be close here; it had no right to be.
- **Rediscovery is not straightforwardly waste.** A skill re-reading its own procedure doc on
  each invocation is the record being *used*, not re-derived. The finding is that CwF's
  per-invocation instruction surface is large and paid repeatedly — a caching and packaging
  question, not a discipline failure. Operationalising the definition *before* counting is
  what kept this from becoming a false indictment.
- **sibling project E under-ingests subagent traffic by ≥10.4%**, discovered only because two instruments
  were run against the same population and disagreed. A single instrument would have reported
  a clean, wrong answer.

### Process Learnings
- **Deleting the capture milestone was right, and the recorded reason was wrong.** The
  design argued a captured copy is still point-in-time and adds a second artefact to keep
  honest. The measurement then showed the tree really does evaporate — which is the argument
  *for* capture. Query-in-place still wins, but on "the query is reproducible and the copy is
  not", not on "the corpus is stable". A correct decision resting on a premise that later
  fails is worth re-deriving, not just ratifying.
- **Three of five threshold gates never fired.** Listing them as unexercised rather than as
  passing is the difference between a gate and a decoration. Forcing a breach (TC-8) is the
  only way to know a gate binds.
- **Reviewers correct conclusions, not just code.** Two of the seven findings that mattered
  most changed a stated result. That is an argument against treating the MAP as a
  style-and-safety pass that can be trimmed when capacity is tight — which is, uncomfortably,
  exactly what candidate 4 in this task's own list contemplates.

### Risk Mitigation Strategies
- **"Evidence expires mid-task" was the correctly-identified top risk and it fired anyway.**
  The mitigation (capture first) was removed during design; the risk then materialised
  between sessions 2 and 3. It was survivable only because the instrument chosen instead
  (sibling project E) is not subject to the same sweep. Effective by accident of instrument choice, not by
  the recorded mitigation.
- **"Anecdote masquerading as finding" was fully mitigated.** The five binding rules —
  denominator, enumerated-vs-sampled, distribution, frequency-vs-cost, disconfirming case —
  are visible throughout f-, and the disconfirming-case rule is what produced F16.
- **"Remedy costs more than the disease" held**: every candidate carries its recurring cost,
  and candidate 5 explicitly carries *no* headroom saving because it is a correctness fix.
- **An unanticipated risk emerged: the analysis mis-measuring itself.** F5 (self-quarantine),
  F6 (residual breach), F18 (incomplete predicate) are all defects in the instruments. Future
  measurement tasks should plan for instrument defects explicitly, as a category.

## Recommendations
### Process Improvements
- **Distinguish working-days from calendar-days in the estimate** when a task depends on
  perishable evidence. This task's estimate was accurate in the unit it was written in and
  misleading in the unit it was read in.
- **When a figure is corrected, sweep its restatements.** The 5.3% → 6.0% correction landed
  in F10 and not in the candidate table that quotes it.
- **Treat "the plan says X was done" as a claim requiring the same evidence as any other.**
  The append-only backlog diff passed unexamined until a reviewer checked it.
- **Add post-hoc parameter choices to the deviations checklist explicitly.** The 12-hour
  window was recorded honestly but only after the fact; a prompt at exec time would catch it
  at the moment of choosing.

### Tool and Technique Recommendations
- **Run two instruments against one population whenever a conclusion is load-bearing.** The
  entire value of F6/F7 — and the discovery of the sibling project E ingest gap — came from a cross-check
  that was expected to be a formality.
- **Force at least one gate breach per task that installs gates.** Cheap, and it is the only
  evidence a gate binds.
- **Test third-party claims against local data rather than citing them** where the local data
  can answer the same question. It cost one query here and produced a better finding than the
  citation would have.

### Future Work
Recorded in BACKLOG.md during f-, not re-litigated here:
1. Investigate subagent cache-write TTL and prefix sharing (F12) — **the largest
   CwF-controllable finding**.
2. Investigate sibling project E's subagent under-ingest (≥10.4%, F6).
3. Provision a read-only sibling project E role for analysis work (F1).
4. Make sibling project E's main-versus-subagent distinction explicit rather than an implicit `agent_id`
   NULL test plus prefix exclusions (F18 shows the implicit form is already incomplete).
5. Re-ranked: the Task 210 reviewer de-dup item, Low → Medium, on F14/F11/F12.

Open for the owner, carried forward rather than closed:
- **The overrun margin.** F10 states that removing CwF entirely would have cut the peak week
  by ~6.0%. Whether that averts a binding week depends on the margin, which is private data
  the owner holds. Nothing else in this task can settle it.
- **Disposal of `~/.cwf-analysis/236/`.** It holds the evidence for two of the backlog items
  above, and the transcript tree those numbers came from is already pruned past re-derivation.
  Disposal must not precede those items landing.
- **Sensitivity of the 12-hour phase-attribution window** (6h / 24h), which bounds F13.
- Optional cleanup: `backup-before-scrub-236` still contains the scrubbed figure.

## Status
**Status**: Finished
**Next Action**: Task complete — merge to main (see suggestion below)
**Blockers**: None identified
**Completion Date**: 2026-08-12
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md`
- Execution: `f-implementation-exec.md` (findings F1-F17, nine deviations, candidate table),
  `g-testing-exec.md` (TC-1..TC-13, F18)
- Derived analysis store: `~/.cwf-analysis/236/` — ten `.sql` files, two Perl tools
  (`xcheck`, `06-attribute-agents`), the `xcheck` fixture set, and
  `fr3-rediscovery-definition.md`. **Out of tree and disposal-bound**; the workflow files
  are its only durable index.
- Checkpoints: `discovery/236-increase-cwf-token-efficiency-checkpoints`
