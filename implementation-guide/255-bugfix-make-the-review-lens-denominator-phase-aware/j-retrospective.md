# Make the review-lens denominator phase-aware - Retrospective
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-26
- **Review Anchor**: f5a06f0b2772d937c9fb9c3124caa26f09543b69

## Executive Summary
- **Duration**: 2 days (estimated: <1 day, variance: +100%)
- **Scope**: Planned as one function's denominator. Shipped as that plus **D8**, a recorded
  reviewer roster (`cwf-record-reviewers` and the `**Reviewers launched**` field), which the
  design added when it became clear a map alone cannot tell a narrower MAP from a stalled
  one. Also shipped: a generalised POD gate and the five pre-existing defects it found.
- **Outcome**: Success. `review_complete` is phase-aware, `g-` phases can now advance the
  anchor, and the fail-wide invariant is asserted in both directions rather than assumed.

## Variance Analysis
### Time and Effort
- **Estimated**: <1 day overall (the plan did not estimate per phase; it estimated the
  task as "one function plus its tests").
- **Actual**: 2 calendar days, 9 checkpoint commits.
  - Planning + design: ~0.3 day (design amended once, for D8)
  - Implementation plan: ~0.2 day (amended once, for D8)
  - Testing plan: ~0.1 day
  - Implementation exec: ~0.6 day, of which roughly half was applying 24 review findings
  - Testing exec: ~0.5 day, of which the red-before-green experiments and the POD sweep
    were both unplanned
  - Backlog write-up (post-g): ~0.3 day
- **Variance**: +100%, and **none of it was in the estimated work**. The denominator change
  is nine lines and matched the estimate. The overrun is entirely in three things the
  estimate did not contain: D8 (a design finding), 24 changeset-review findings, and two
  gates that turned out to have wider scope than the file they were written for. Estimating
  "one function plus its tests" was accurate about the function and silent about everything
  the review path would attach to it.

### Scope Changes
- **Additions**:
  - **D8 — the recorded reviewer roster**: `cwf-record-reviewers`, the
    `**Reviewers launched**` field, and its consumption in the three-way union denominator.
    Rationale: a static map answers "what should this phase have run", not "what did this
    run launch". Without the roster a future narrower or wider MAP silently disagrees with
    the code — the exact drift that caused this defect.
  - **`=encoding utf8` in five unrelated modules**: found by the generalised POD gate, not
    sought. Fixed in-task because a gate cannot ship red, the defect class is identical to
    one this task had just fixed, and each fix is one line.
  - **Fence-awareness in the new scans**: found by four reviewers independently. Not a scope
    addition so much as a defect in this task's own new code.
- **Removals**: none. No criterion was descoped.
- **Deferred, deliberately**: the markdown-scanner consolidation (existing BACKLOG entry,
  rewritten this task) and the duplicated review-record reader (new BACKLOG entry). Both
  were surfaced by this task's review; neither is this task's defect.
- **Impact**: roughly doubled the elapsed time, and materially improved the result. The
  shipped mechanism has an authority for *what ran*, not only for *what should run*.

### Quality Metrics
- **Test Coverage**: `t/checkpoint-anchor.t` 34 → 39 subtests, Groups A–E. Every branch of
  `review_complete` is reached, and **both directions** are asserted for every behavioural
  case. Full suite: 90 files, 1486 tests, all pass.
- **Defect Rate**: 24 review findings against this task's own changeset (22 applied, 2
  recorded as contradictory). One self-introduced regression caught during editing (an
  unconditional `croak` before a `splice`). Five pre-existing defects found and fixed.
  Zero known defects outstanding.
- **Performance**: not applicable — one extra pass over at most five hash keys.

## What Went Well
- **The red-before-green experiments.** Two controlled reverts, both recorded: experiment A
  restored the pre-fix denominator (6 subtests red); experiment B installed the *rejected*
  override design (4 red, including TC-A7 — recording `security` on an unreviewed `a-` phase
  reads complete). B is the valuable one: it proves the design decision, not just the code,
  and it is the only artefact that would stop someone re-proposing the rejected shape.
- **The parallel reviewer MAP earned its cost.** Four of five lenses independently found the
  fence-blindness; that convergence is what made it obviously real rather than arguable.
  The two contradictory findings were also useful — they identified a genuine open question
  (which command-line convention small helpers follow) rather than a defect.
- **A gate written for one file, generalised, found five more instances.** The best-practice
  reviewer's objection — a gate over one hand-picked path has the same weakness as the
  manual check it replaces — was correct and immediately paid.
- **Fail-wide held.** Every case in Groups A and C names the direction it pins, and no case
  changed direction under any of the review fixes.
- **The owner's mid-task challenge redirected the work correctly.** Framing the fence fix as
  a win was the wrong frame; the question "why are there sibling scanners at all" was the
  right one, and produced a twelve-implementation inventory and a consolidation design.

## What Could Be Improved
- **This task added the ninth naive copy of the fence rule before anyone asked why.** The
  reviewers caught it, but the correct move at implementation time was to notice that every
  sibling had the same three lines and stop. The BACKLOG entry now records this.
- **The estimate covered the change and not the process.** A one-function bugfix in this
  repo carries a five-reviewer MAP whose findings are usually applied. "<1 day" priced the
  diff, not the workflow the diff goes through.
- **D8 was a design-phase discovery that forced two plan amendments.** The signal was
  available at planning time: the open-decisions list already asked "where does the
  per-phase expected reviewer set live", and "the code's answer may disagree with what
  actually ran" is one step from there.
- **The POD defect in `TaskState.pm` was pre-existing and only surfaced because this task
  happened to touch the file.** Five identical instances sat unnoticed. Any check that only
  runs on files a task edits will keep finding defects late and by luck.

## Key Learnings
### Technical Insights
- **A denominator that can only widen is the safe shape.** The three-way union — map ∪
  recorded roster ∪ sections present — cannot make a window narrower than the content
  actually reviewed, whichever input is wrong. Contrast the rejected override
  (`@$recorded ? @$recorded : @$expected`), where a recorded roster *replaces* the map and a
  single recorded lens can make an unreviewed phase read complete.
- **`[]` is truthy in Perl**, so "no phase may map to an empty lens set" needs the explicit
  `return 0 unless @$expected` guard; the natural-looking check does not fire.
- **Static declaration and runtime fact are different questions.** The original defect is
  what happens when code holds only the first: the map said five, the phase ran two, and
  nothing could tell the difference between "narrower by design" and "three reviews never
  happened". Any completeness judgement over a variable process needs a record of what the
  process actually did.
- **Classify by content, not filename.** The POD sweep works because it tests for `=head1`,
  so a `.pm`, a `.pl` and an extensionless helper are one question.

### Process Learnings
- **Estimate the review path, not just the diff.** For a hash-registered library change in
  this repo, the reviewer MAP and its findings are a predictable multiplier. Nine lines of
  logic cost two days because 24 findings landed on them.
- **Reverting to prove red is cheap and is the only evidence that a bugfix's tests bite.**
  An all-PASS table on a bugfix demonstrates nothing on its own; the best-practice reviewer
  was right to object to one.
- **Reviewer disagreement is a finding about the codebase.** Two lenses pointing opposite
  ways on `cwf-record-reviewers`' argument parsing identified an unstated convention gap.
  Recording both and applying neither was the correct disposition.
- **A defect found while fixing a related defect is not automatically in scope.** Three
  dispositions were used deliberately: fix in-task (five POD lines — same class, one line
  each, blocking a gate), rewrite an existing BACKLOG entry (the scanner consolidation), and
  file a new one (the duplicated reader). The test is whether the fix is the same fix.

### Risk Mitigation Strategies
- **The high-priority "narrowing the fail direction" risk was mitigated as planned**, and
  the mitigation was tested rather than asserted: TC-A7 exists specifically to catch a
  narrowing, and experiment B shows it firing against a real candidate design.
- **The "denominator drift" risk was mitigated better than planned.** The plan proposed a
  single authority cited by both sides. D8 goes further: the runtime record makes drift
  *detectable* rather than merely discouraged.
- **The medium risk "phase identification from a file path" was retired by not doing it.**
  The phase letter is passed in by the caller that already knows it, with a `croak` on
  anything outside `a-j` — no inference, so no wrong inference.
- **Early warning that proved valuable**: Task 254's outcome line naming the anchor's source
  (`inherited from g-testing-exec.md` vs `this phase's checkpoint`). This defect was silent
  for the entire life of the anchor and became visible the moment the mechanism said out
  loud which branch it had taken. Diagnostics that name their own provenance find defects
  that no test was written for.

## Recommendations
### Process Improvements
- Price the reviewer MAP into estimates for changes to hash-registered library code. A
  "trivial" change there is not a trivial task.
- Make red-before-green evidence a standing expectation for `bugfix` tasks: a table of
  PASSes on a bugfix is unfalsifiable without it.
- When a task adds a scan/parser/loop that already exists in the same module, treat that as
  a stop-and-ask signal at implementation time, not a review finding.

### Tool and Technique Recommendations
- The content-classified POD sweep (TC-D5) should be the model for other repo-wide static
  gates: classify by content, sweep the tree, never hand-pick a path.
- `Pod::Checker` (core) over `Test::Pod` (non-core) — the core-only constraint had a clean
  answer here.

### Future Work
Both items were recorded in BACKLOG during this task (commit `703173a`), not deferred to
this retrospective:
- **Markdown-scanner consolidation** (existing entry, rewritten): twelve implementations
  across three fence rules, the `MarkdownParser` interface diagnosis, and a
  consolidation design that keeps fence strictness *out* of the flag matrix.
- **Two independent readers of the same wf review record** (new entry, bugfix/Medium):
  `TaskState::_collect_review_states` and `security-review-changeset::read_verdicts` can
  disagree about the same file; the superseded-block difference is the concrete hazard.
- **Sequencing**: if both are scheduled, the fence consolidation goes first, or the shared
  reader is written twice.
- **Command-helper argument style** (new entry, chore/Low, filed at this retrospective):
  the directory holds two argument-handling shapes with no rule for choosing between them,
  which is why two reviewers derived contradictory guidance for the same helper. The
  deliverable is the decision and a convention document, not a conversion sweep.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-08-26
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`
- Execution: `f-implementation-exec.md` (findings A–K and their dispositions),
  `g-testing-exec.md` (Groups A–E, "Red before green", "Static gates")
- Commits: `cf6bc5d` (a) → `86cb5c9` (c) → `2de932c`/`da478a3` (D8 amendments) →
  `b4df929` (d) → `ecc7a8b` (e) → `9bc8623` (f) → `f5a06f0` (g) → `703173a` (BACKLOG)
- Tests: `t/checkpoint-anchor.t` (39 subtests); full suite 90 files / 1486 tests
- Contracts: `.cwf/docs/skills/security-review.md` § "The anchor" and
  § "The **Reviewers launched** roster"; `.cwf/docs/glossary.md`
