# Simplicity reviewer questions the premise - Retrospective
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-16

## Executive Summary
- **Duration**: one session, ~2h of workflow wall-clock (`33a7b87` 20:08 → `ebc00fa` 21:57)
  plus the baseline replay arms, which ran before the a-phase commit. Estimated 1–2 days;
  under by roughly an order of magnitude in wall-clock, but see the variance note — the
  estimate's unit was wrong, not its magnitude.
- **Scope**: delivered the three asserted backlog changes plus the owner's fifth
  (trade-offs and ongoing cost); deferred the fourth (inverted input) explicitly at DD8.
  Scope grew by one unplanned item — the caller-side enumeration step `0d` — which the
  design chose over agent-side discovery.
- **Outcome**: **success, measured rather than asserted.** 0/5 → 4/5 HIT on a fixed
  fixture with a pre-declared rubric; 0/3 false positives on the sound-premise control.
  Both pass rules met. Seven backlog items raised.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days, Medium complexity. The plan's own framing was "the edit surface
  is small; the difficulty is verifying a stochastic reviewer got better rather than
  wordier."
- **Actual**, by phase: planning/design/implementation-planning/testing-planning ~15 min
  total; implementation exec ~70 min (dominated by the five-reviewer changeset MAP and its
  adjudication); testing exec ~20 min of foreground work wrapped around ~1.05M subagent
  tokens across 27 completed replay runs.
- **Variance**: the estimate was correct about *where* the cost sat and wrong about the
  unit. Effort concentrated exactly as predicted — verification, not the edit. The two
  product files changed by ~120 lines; the replay cost more than everything else combined.
  **The useful lesson is not "we were fast"**: an estimate in days for work whose real
  currency is subagent tokens measures the wrong thing. Token cost is the estimable
  quantity for reviewer-effectiveness work.

### Scope Changes
- **Additions**:
  - **Step `0d` in `plan-review.md`** — caller-side enumeration of prior-phase plan files
    via `workflow-manager status --workflow --format=json`. Not in the backlog item, which
    said only "give it the requirements". Chosen at DD2 because agent-side discovery would
    have made the reviewer guess paths and made "absent" indistinguishable from "empty".
  - **The containment rule** (decline any path outside the repository root). Added as
    defence for an input the caller controls; it earned its place in production during the
    A2 arm (below).
  - **Two rounds of security hardening of `0d`**, both from changeset review, not from plan.
- **Removals**:
  - **DD8 — the inverted input** (hand the reviewer requirements + codebase, have it
    produce the simplest design, let the REDUCE compare). Recorded and deferred to backlog,
    not silently dropped. The item explicitly marked it "worth weighing, not assumed", and
    the weighing concluded: do the cheap change first, measure it, then decide whether the
    expensive one is still needed.
  - **DD7 — the sibling reviewers and the exec-phase improvements reviewer.** Same
    anchoring, out of scope, on the backlog.
- **Impact**: the additions roughly doubled the implementation surface relative to "edit one
  agent body", and every one of them was load-bearing by the end.

### Quality Metrics
- **Test coverage against `e-testing-plan.md`'s targets**: all three enumeration states
  exercised on real tasks (TC-1/2/3), the subtask path (TC-4), both replay fixtures in both
  arms. Met.
- **Defect rate**: **four defects found by review, one by execution.** `0d` classified 3 of
  9 status values and failed *open* (three reviewers, independently); the JSON-degradation
  rule caught only malformed output and missed the balanced injection; the *decline* verb
  was lost between plan and shipped body; the "absent for this task type" wording
  over-claimed what the helper can support. The fifth — fixture contamination — was found
  by running the baseline.
- **Performance**: 1,051k subagent tokens across 27 completed runs (A1, A1′, B1, A2, B2,
  probe), 5 further runs stopped and discarded. Opus 5.

## What Went Well

**Baselining before editing was the whole task.** Milestone 1 existed to prove the miss
reproduces. It did more than that: the first baseline came back **5/5 HIT**, which would
have been read as "no bug exists" — the fixture was contaminated, because Task 241's
retrospective had written the answer into the file's `## Actual Results`. Substituting the
c-phase checkpoint `260bedb` gave the honest **0/5**. A change measured only after the fact
would have shipped against a fixture that already contained its own answer.

**The pre-declared rubric and fixed pass rule did their job.** Written into
`e-testing-plan.md` before any post-change run, so the 4/5 could not be scored to taste.
Every score carries a verbatim quote.

**The changeset MAP found what the plan review missed.** Three of five reviewers converged
independently on `0d`'s fail-open classification; the g-phase security reviewer found the
balanced-injection bypass that defeated *both* properties `0d` rested on. Neither is
plan-visible — they are properties of what was actually written.

**The change produced search, not recall.** Three of four HITs found the second-hook
alternative; the fourth found an independent substitute (two per-rule fields on the shipped
rule framework). A single memorised answer would have looked different.

**DD2 is demonstrably load-bearing.** Runs cited prior-phase files directly — `b-`'s
"cross-hook merge remains harness behaviour and is not eliminated" — and A2-5's sequencing
finding is reachable *only* from `a-`. The context did the work the design predicted.

**The containment rule was observed working in production, unplanned.** All three B2 runs
declined an out-of-repo path — "per my input rules I did not read it". B2-2 showed the
subtler half: it found a valid in-repo copy and *still* refused it, because the list is
closed. That is the `decline` verb the security reviewer insisted on restoring after it had
degraded to *report* between plan and code.

## What Could Be Improved

**I wrote the mandate and scored the runs.** The rubric was fixed beforehand and every score
is quoted, so a later reader can disagree — but this is not an independent evaluation, and
saying so is not a formality. The next reviewer-effectiveness task should have the scorer
blind to arm.

**The arms cannot attribute the effect.** A1′ had neither the new wording nor prior-phase
context; A2 had both. The 0→4 swing cannot be split between DD2 and DD4–DD6. A third arm
(modified body, no `{prior_plan_files}`) was designed and not run. That was a real omission,
not a deferral — it costs ~5 runs.

**My own replay harness had a defect mid-arm.** The first A2 launch staged fixtures in
`$TMPDIR`; every run declined them. Correct behaviour, invalidated launch. Five runs
stopped and re-run in-repo. One stopped run's last line was "The premise deserves checking"
— **not counted**, because scoring a killed partial run is cherry-picking. B2 was
deliberately *not* re-run: removing grounding makes false positives more likely, so 0/3
under the harder condition is a conservative pass. Both deviations are on the record.

**Verification raises the floor, not the ceiling.** A2-1 asserts `cwf-project.json` is not
git-tracked; A2-3 and A2-5 assert it is — all three citing checks. One is wrong. DD3.3
makes findings better-grounded *and* more confident-sounding; the REDUCE still has to
adjudicate, and nothing in this change helps it do so.

**Uptake is per-clause, not per-mandate.** A2-3 shows strong DD5/DD6 behaviour while missing
DD4's premise question entirely. "Did the change take?" is not a yes/no question about a
block of prose.

**The mandate came in over budget** — ~17 lines against the ~12-line target set at `d-`.
Recorded rather than smoothed, and the replay suggests the budget was not yet binding (the
read-report line survived in all eight modified runs), but the next addition to this body
should prune rather than append.

**A method defect went unfixed.** `e-testing-plan.md` says the closed-list property is
checked "by reading the A2 transcripts", but DD9 captures the reviewer's *returned report* —
which is not a transcript and does not list what was read unless volunteered. The property
held observationally (the runs said so) but is not verifiable by the chosen method.

## Key Learnings

### Technical Insights

**Withhold-by-default is the only safe shape for a classifier over an open value set.**
`0d` originally named the statuses it treated as written and let the rest fall through.
`status-aggregator` has nine. The fix is not "enumerate all nine" — it is a closed
allowlist with everything else withheld, so a *tenth* status added later fails safe.

**`percent` is not a proxy for `written`.** The misalignment reviewer proposed classifying
on it. `Skipped` is **100**. A skipped stub would have been handed to the reviewer as
written. A reviewer's proposed fix is a hypothesis, not a patch — this one was correct about
the bug and wrong about the remedy.

**Degradation at exit 0 defeats exit-code checks.** `status-aggregator` emits
`Warning: Unknown status` and continues successfully. The signal that mattered was on
stderr, in a run the caller would otherwise treat as clean. Promoting that warning from
something to *print* to a **disposition** is what closed the balanced-injection hole.

**Balanced injection produces well-formed output.** I had recorded the hazard as "a crafted
status line produces malformed JSON" and built the defence around the parse failing. It
doesn't have to fail: a balanced injection yields valid JSON with an attacker-chosen `name`
and a `Finished` status, bypassing both the per-version filename list and the parse check.
Correcting the `BACKLOG.md` wording mattered as much as the fix — leaving the narrow
description on the record would have had the next reader fix the wrong bug.

**Verbs are load-bearing and they erode in transit.** The plan said *decline*; the shipped
body said *report*. Nobody chose that — it happened while re-typing. Reviewers caught it,
and the B2 arm then showed exactly what the correct verb buys.

### Process Learnings

**A fixture drawn from a completed task is contaminated by that task's own retrospective.**
This is a general trap, not a one-off: CWF writes outcomes back into the artefacts. Any
replay fixture must be pinned to a **pre-outcome commit**, and the pin belongs in the
testing plan, not in the operator's head.

**Agent definitions are session-cached, and this must be planned around, not discovered.**
`e-testing-plan.md` named it as a Medium risk and forced the ordering; the g phase still had
to stop and hand back for a session restart. The probe run — launched deliberately to test
the cache rather than assume it — produced neither of the two behaviours the new body makes
unconditional, which is the right kind of evidence to gather before concluding "the fix did
nothing".

**Reviewer token cost is driven by changeset composition, not by agent bodies.** Raised by
the owner mid-phase and measured rather than assumed: agent definitions are 513 lines in an
older install vs 570 here (same ten agents), while this phase's changeset was **2,155 lines
across 11 files, of which 271 were production** — seven of eleven being this task's own wf
documents. ~87% of what each reviewer read was prose about the change, and `a-`/`c-`/`d-`/
`e-` had already been read by the plan MAP, so they are paid for three times.

**It is a feedback loop, and this task is an instance of it.** Reviewers ask for more
recorded rationale → wf files grow → the changeset grows → the next phase's reviewers read
more. This retrospective is part of the problem it describes. That is the strongest argument
for the changeset-scoping backlog item being High.

### Risk Mitigation Strategies
- **Effective**: baseline-before-edit (caught the contaminated fixture); pre-declared rubric
  (made 4/5 unarguable); fresh-session ordering (named at `e-`, honoured at `g-`);
  sound-premise control (the overcorrection risk was real and is now measured at 0/3).
- **Unexpected risk**: my own harness invalidating an arm. Mitigated by discarding the
  affected runs rather than salvaging them.
- **Early warning that proved valuable**: a baseline that comes back *too good* is a fixture
  problem, not a good-news result.

## Recommendations

### Process Improvements
- **Pin replay fixtures to a pre-outcome commit, in the testing plan.** Backlogged.
- **Estimate reviewer-effectiveness work in tokens, not days.**
- **Score behavioural arms blind to arm** where the task's own author is the scorer.
- **When an arm is invalidated, discard it visibly.** Recording the stopped runs and the
  one tantalising partial cost nothing and is the difference between evidence and anecdote.

### Tool and Technique Recommendations
- **The A/B replay method itself should be reused.** Pre-declared rubric, fixed pass rule,
  baseline first, artefacts on disk, control fixture for noise. It converted "the reviewer
  feels better" into 0/5 → 4/5.
- **Where a caller passes a closed list to a subagent, state the list is closed and give it
  a decline verb.** Demonstrated working under adversarial conditions.

### Future Work
Seven backlog items were raised by this task (all recorded in `BACKLOG.md` during the phases
that found them, per the async-backlog rule):
1. **Reviewer token creep — scope the changeset reviewers' input** (High). The measured
   driver; the wf-document re-serving is the target.
2. **Exec-phase improvements reviewer has the same anchoring** (DD7).
3. **The inverted input** (DD8) — now with a measured baseline to beat.
4. **Data-not-instructions treatment for the misalignment reviewer's ingested text.**
5. **Replay-fixture pinning convention.**
6. **`status-aggregator` unescaped JSON** — corrected to state the *balanced* injection
   case, plus the two pattern risks recorded at `g-`: verbatim stderr surfacing carries
   attacker-influenced text, and `-f` follows symlinks so repo-root containment is
   string-level.
7. **Align reviewer tool grants** — the DD10 `Bash`-grant content was folded into the
   existing Task 240 entry rather than duplicated.

Not backlogged but worth stating: **the third replay arm** (modified body, no
`{prior_plan_files}`) would separate DD2 from DD4–DD6. Worth running only if someone
proposes removing one of them.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to `main` (owner executes)
**Blockers**: None
**Completion Date**: 2026-08-16
**Sign-off**: Completed by the maintainer with Claude Code

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Workflow files: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`, `f-implementation-exec.md`, `g-testing-exec.md` (this directory).
- Checkpoint commits: `33a7b87` (a), `f068e6d` (c), `cf60f2a` (d), `d18dd62` (e),
  `d6a4a88` (f), `daa81e9`/`ebc00fa` (g). Preserved on the checkpoints branch.
- Product changes: `.claude/agents/cwf-plan-reviewer-improvements.md` (38 → 77 lines,
  sha256 `49a7285f…ed39e`), `.cwf/docs/skills/plan-review.md` (88 → ~200 lines),
  `.cwf/security/script-hashes.json`.
- Replay evidence: 21 files under the task scratch leaf —
  `replay-A1-SUMMARY.md`, `replay-A1prime-SUMMARY.md`, `replay-A2-SUMMARY.md`,
  `replay-B2-SUMMARY.md`, `replay-probe-session-cache.md`, and one file per run.
  **These are scratch, not committed** — the summaries above and in `g-testing-exec.md`
  are the durable record.
