# Fix async reviewer changeset capture hook - Retrospective
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Baseline Commit**: c419333910bf0ce1b083fbbf3ab78dbad4082eeb
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-15

## Executive Summary
- **Duration**: ~3.5 h of commit-to-commit elapsed time (18:03–21:30 on 2026-08-15),
  spread across **three sessions** — estimated 1–2 days, so well under. The session
  count matters more than the clock: two session boundaries were structurally
  required, not incidental delay.
- **Scope**: as requested, plus one owner-directed reopen of `f-` (round 4, record
  defects only, no code). No scope was dropped.
- **Outcome**: the defect is fixed and the fix is proven at both unit and system
  level. Two consecutive rounds captured every launched reviewer's report where an
  identical launch in round 1 captured none. One validation criterion
  (`prove -r t/` green overall) is **not** met, for a failure attributable
  elsewhere and now backlogged.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days, Medium complexity, no per-phase breakdown given.
- **Actual** (elapsed between checkpoint commits):
  - Planning: ~4 min (17:59–18:03)
  - Design: ~12 min, plus a 8-min amendment after implementation-plan review
  - Implementation planning: ~9 min
  - Testing planning: ~1 min
  - Implementation exec: ~2 h 14 min across three passes (20:47, 21:15 commits)
  - Testing exec: ~15 min
- **Variance**: roughly **5× faster than the low estimate** in wall-clock, but the
  distribution is the finding, not the total. Implementation exec consumed ~65% of
  elapsed time and produced four review rounds, two Pass corrections and 22 backlog
  items; every planning phase together took under 35 minutes. The estimate treated
  this as a coding task. It was an evidence task with a small patch attached.

### Scope Changes
- **Additions**:
  - **Round 4 of `f-`** (owner-directed): correct six classes of record defect —
    round-2 dispositions, three marker sites, a round-3 acceptance overclaim, probe
    costs, permissions framing, colliding TC-17 numbers — plus ~10 backlog entries
    for advisory findings. Record-only, no code. Rationale: the exec record was
    overstating its own evidence in ways that would have shipped as precedent.
  - **`.claude/settings.json` merge run by the owner**, after the sandbox correctly
    denied the agent write access to the file governing its own permissions.
- **Removals**: none. Two items were *deferred* rather than removed — see below.
- **Impact**: the reopen roughly doubled `f-` phase time and is the direct cause of
  the record being trustworthy. It also produced the first captured round, which
  discharged a deferral that would otherwise have gone to rollout.

### Quality Metrics
- **Test Coverage**: 19 of 21 planned cases directly exercised. TC-5 **not
  implemented**; TC-19 **covered by equivalence** (an argument about a regex
  character class, not an assertion); TC-4 passes but only via a fixture default,
  recorded as fragile. Five task-relevant files run 270 tests clean.
- **Defect Rate**: the fix itself produced no test regressions. `prove -r t/` is
  `Files=81, Tests=1279, Result: FAIL` on a **pre-existing** failure
  (`t/backlog-roundtrip-live.t` CHANGELOG round-trip), attributable elsewhere and
  backlogged. `cwf-manage validate`: OK.
- **Review**: 4 changeset-review rounds in `f-`, 1 in `g-`. Every round returned
  `findings`, none blocking. **27 backlog items** recorded across the task.
- **Deferred**: the full **code** changeset has never been reviewed as a whole —
  three consecutive cap breaches (1014 → 1381 → 1737 production lines).

## What Went Well
- **Evidence-first milestone ordering paid for itself.** The plan made "what does
  the harness actually do on async completion" milestone 1 and gated milestones 2–5
  on it. The answer (PostToolUse fires once with `async_launched` and never again;
  SubagentStop does fire and carries the text) redirected the fix from the
  PostToolUse hook everyone assumed was broken to a second hook on a different
  event. Had the plan begun with a patch, the patch would have been to the wrong
  hook.
- **The session-boundary dependency was predicted, planned for, and discharged.**
  `a-task-plan.md` named a fresh session as a dependency at planning time; Pass 1
  recorded the prediction that capture would not fire in the authoring session;
  Pass 2 confirmed it in the next session with five `.out` files and zero
  `missing:` lines. That is the whole loop closed, not a hopeful assertion.
- **Path B's limitation was stated as a cost rather than discovered as a bug.**
  SubagentStop has no `updatedToolOutput`, so capture works and redaction does not.
  Recording that in the contract meant the `g-` phase read a full report as the
  *expected* shape and reached for the `--dir … --expect` fallback rather than
  recording an error.
- **`--expect` turned silence into a statement.** The classifier now reports
  `missing: <reviewer>` for a launched-but-uncaptured reviewer instead of leaving
  an absent line to be read as clean. Absence of evidence stopped being evidence.
- **The reviewers caught things the author did not**, twice, on files the author
  had just written — and one finding was verified against source
  (`CWF::Common:141`) rather than relayed, which is what turned it from a plausible
  claim into a correct backlog entry.
- **The sandbox deny on `.claude/settings.json` was respected.** The file governs
  the agent's own hook registrations and permissions; `dangerouslyDisableSandbox`
  was available and not used. An agent talking its way past that deny is exactly
  what the deny exists to prevent.

## What Could Be Improved
- **False-green scoring recurred after being retracted.** Pass 2 of `f-` spent a
  round retracting a ticked box over a red gate. The very next phase ticked
  `prove -r t/` by rewording the criterion from "green overall" to "green apart
  from the pre-existing failure" — same move, same author, one phase later, caught
  by a reviewer rather than self-caught. The attribution reasoning was sound both
  times; the scoring was not. **Honest reporting of a gap and honest scoring
  against the stated bar are different disciplines**, and this task passed the
  first while failing the second twice.
- **A green suite was nearly read as coverage of an absent test.** TC-5 was found
  by grepping the test file for its marker, not by inspecting the pass count. Had
  the count been trusted, an untested branch that can **disarm the security verdict
  guard** would have been recorded as passing.
- **Three cap breaches on one task, and nobody recorded the consequence until the
  third.** Because the cap's base-path discount counts only *task-process* markdown
  as docs, the runtime **contract** prose this task edits is classed production and
  was deferred every round — while the task-doc half was reviewed every round and
  read as coverage. The text that steers every future exec run is both unreviewed
  and untested.
- **The record needed an owner-directed reopen to become accurate.** Six classes of
  defect — overclaimed acceptance, unstated probe costs, misleading permissions
  framing, colliding test IDs — survived the phase's own review. Exec records are
  mined for precedent by future models, so an overclaim is not a cosmetic error.
- **TC numbering collides between plan and test files** (plan numbers globally,
  each `t/*.t` numbers per file). Already backlogged; it cost real time in `g-`
  reconciling which TC was which.
- **`g-testing-exec.md` records `Next Action: /cwf-rollout 239`, but this task type
  has no `h-` phase.** Corrected in this retrospective; the wrong pointer came from
  the skill's generic Primary next-step text rather than from the task's own
  symlink set.

## Key Learnings
### Technical Insights
- **PostToolUse cannot see an async subagent's result.** It fires once with the
  `async_launched` stub and never again. Any capture that must observe a
  backgrounded subagent's output belongs on **SubagentStop**, which fires per
  subagent and carries `last_assistant_message`.
- **The two events are not interchangeable.** SubagentStop has no
  `updatedToolOutput`, so it can capture but cannot redact. Path A (sync) gets both
  properties; Path B (async) gets capture only. Designing for "one hook, both
  properties" would have failed; designing two paths with one stated cost worked.
- **Hook *registrations* are session-cached; hook *scripts* are re-read from disk
  per invocation.** This asymmetry is what made a fresh session mandatory for
  verification — and it is also a standing threat property (a hash-tracked security
  hook takes effect from disk on its next call, with discretionary `validate` as
  the sole detector) that is currently recorded nowhere. Backlogged.
- **Adding a helper to `script-hashes.json` is proposing a blanket permission
  grant.** `partition_manifest` emits `Bash(<path>:*)` per manifest entry, so a
  settings merge is a permission edit. An unrelated allowlist entry appearing in a
  merge is a signal to check, not a bonus.
- **Redaction was doing security work, not only budget work.** Path A's rewrite
  incidentally kept reviewer prose — which quotes the diff under review — out of
  parent context. Losing it on Path B widens an injection surface, not just a token
  bill. The task's own round-4 reports were flagged for instruction-shaped patterns,
  which is the evidence, and the connection went unmade for three rounds.

### Process Learnings
- **Estimate by evidence-uncertainty, not by patch size.** The patch was small; the
  task was long because the answer was unknown until milestone 1 landed. "1–2 days,
  Medium" was right in spirit and wrong in shape.
- **A pre-existing red gate must be backlogged the moment it is met**, not carried
  in a task file about to be marked Finished. Deferral is how findings evaporate,
  and a task file is not a durable carrier.
- **Grep the test file for the marker; do not infer coverage from a pass count.**
  A green run says nothing about a test that was never written. This should be
  routine in `g-`, not a lucky catch.
- **Verify a reviewer's load-bearing claim against source before recording it.**
  Done here for `CWF::Common:141`, and it changed the entry from a plausible threat
  model to a correct one.
- **Reviewers are most valuable on the file the author just wrote.** Both
  author-caught-by-reviewer findings in this task were in freshly authored records,
  not in older code.

### Risk Mitigation Strategies
- **Risk 1 (fix may not be reachable from inside CWF)** — mitigated as planned:
  evidence-first gating found a reachable path (SubagentStop). The named fallbacks
  (synchronous launch, model-written capture) were never needed.
- **Risk 2 (synchronous launch would contradict the parallel-MAP convention)** —
  did not materialise. Correctly identified as an owner decision rather than an
  exec choice, and the convention survived intact.
- **Risk 3 (a model-performed fallback weakens the guarantee)** — avoided; capture
  stayed in a hook, so the artefact remains a verbatim capture, not a transcription.
- **Risk 4 (verification requires a session boundary)** — the one risk that fully
  materialised, and the only one planned for concretely. Being named in
  `a-task-plan.md` is why it was handled as a sequencing step rather than a
  surprise.
- **Risk 5 (a loud check firing on legitimate paths)** — mitigated by `--expect`
  naming the reviewers **actually launched**. The `g-` phase's two-reviewer MAP is
  the proof: naming both launched reviewers produced zero spurious `missing:` lines.
- **Risk 6 (a capture fix that can swallow a diagnostic)** — held; `error` remained
  the conservative default on every ambiguous path. But TC-5 shows the *inverse*
  risk went untested: a capture failure that skips the block decision.
- **Unforeseen**: the read-only `.claude/settings.json` mount. Absorbed without a
  sandbox override because the owner was available to run the merge.

## Recommendations
### Process Improvements
- **Add a scoring check to exec phases**: before ticking a validation criterion,
  re-read the criterion's own words from the plan file and tick against those, not
  against a defensible restatement. Twice-recurring, reviewer-caught both times.
- **Make "grep for the test marker" an explicit `g-` step** rather than a habit.
- **Treat a second cap breach on one task as a contract signal**, not a routine
  deferral — by the third, the deferred content had been unreviewed for the whole
  task.
- **Record the wrong-`Next Action` class**: skills should derive Primary next-step
  from the task's actual symlink set, not from generic text.

### Tool and Technique Recommendations
- The `--dir … --expect` fallback is the right shape and should stay the sole
  classifier; the `missing:` line is what makes a shortfall loud.
- Reviewer findings that make factual claims about source deserve a Read before
  they are recorded. Cheap, and it caught an overstated threat model here.

### Future Work
All carried in `BACKLOG.md` as `Identified in: Task 239` — **27 items**. The ones
this retrospective would sequence first:
1. **High** — contract/skill prose is deferred by the cap every round and has never
   been reviewed. Cheap remedy: one scoped `.cwf/docs/` + `.claude/skills/`
   changeset.
2. **High** — a phase can close with every reviewer `capture-absent`.
3. **High** — run marker has no run identity or lifetime bound.
4. **High** — `alignment-resolve` assigns `provenance: cwf` by directory alone.
5. **Medium** — implement TC-5, scoped to assert the **block decision still fires**
   on a failed write, not merely that the hook exits 0.
6. **Medium** — `t/backlog-roundtrip-live.t` CHANGELOG round-trip failure (the red
   gate this task could not tick).
7. **Medium** — record hook registration-vs-script caching as a threat property in
   a convention, with a do-not-reuse note for in-place instrumentation of
   hash-recorded hooks.
8. **Medium** — Path B redaction loss as an injection-surface widening; re-assess
   the "context cost unsized" item upward.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to owner
**Blockers**: None identified
**Completion Date**: 2026-08-15
**Sign-off**: Retrospective completed by the CWF maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`
- Execution: `f-implementation-exec.md` (3 passes, 4 review rounds),
  `g-testing-exec.md`
- Checkpoint commits preserved on the task's checkpoints branch; task branch
  squashed to a single commit on completion.
- Test results: `g-testing-exec.md` § Test Results, § Coverage Report
- Review reports: per-phase `.out` files under the task scratch directory
  (`<scratch>/task-239/`), ephemeral — dispositions recorded in the exec files.
