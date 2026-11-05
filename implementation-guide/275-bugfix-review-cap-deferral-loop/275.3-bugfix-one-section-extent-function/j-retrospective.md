# One section-extent function - Retrospective
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-17
- **Review Anchor**: 7316e27f8ab32b2aacf3b3d8fa227be13d1c2aad

## Executive Summary
- **Duration**: 1 day (estimated: 3 days, variance: −67%)
- **Scope**: widened once by owner decision (OD-6) after the first planning pass, from
  the section-extent convergence alone to that plus the BACKLOG/CHANGELOG structural
  convergence and the data correction. The a–e phases were re-run against the wider
  scope rather than patched, which is why the branch carries two planning runs.
- **Outcome**: all seven success criteria met. Every reader that locates a section's
  extent now answers from `CWF::MarkdownParser`'s one level-aware, fence-aware rule;
  a non-heading start line is refused rather than defaulted; the task-reference writer
  can tell absence from truncation; `BACKLOG.md` and `CHANGELOG.md` parse by the same
  rule, subtask entries included.

## Variance Analysis
### Time and Effort
- **Estimated**: 3 days total (High complexity), no per-phase split recorded.
- **Actual**: 1 day, all 28 commits dated 2026-09-17.
- **Variance**: −67%. Two causes, both worth naming rather than claiming speed. The
  parent task had already done the design work (275's `d-` S4 and `c-` D14), so this
  task inherited a settled shape and spent its planning phases on the widened half.
  And the three days assumed the BACKLOG/CHANGELOG data correction would need a
  committed migration; OD-9 resolved to a one-off scratch script (S7b), which is
  cheaper and leaves no tool to maintain.

### Scope Changes
- **Additions**: the BACKLOG/CHANGELOG convergence and one-off data correction
  (OD-6, settled wide by the owner). Rationale: the entry parsers were a fourth copy
  of the extent question, and correcting the data without converging the parser would
  have left the drift free to return.
- **Removals**: none. OD-4 (the `RealBin`/`Bin` idiom) was measured rather than swept —
  54 files use `FindBin::Bin` and none uses `RealBin`, so there was no divergence to
  sweep and the question closed rather than deferring.
- **Impact**: the widening added S7b and its stop-on-CHANGELOG-003 repair, and it is
  the main reason the changeset reached 118 files and 2080 production lines.

### Quality Metrics
- **Test Coverage**: `prove -r t/` 113 files, 2236 tests, PASS at the final commit.
  TC-1–TC-50 all PASS; every AC in `b-` has at least one case. No test disabled or
  marked TODO.
- **Defect Rate**: three review rounds found and fixed defects before merge; no
  failures at any exec commit; `cwf-manage validate` OK throughout.
- **Performance**: NFR1 held — reader 1.26×, structural map 1.22×, against a ≤ 2.0
  ceiling.

## Code Review Dispositions
Reported in full, not summarised (retrospective Step 6a):

- **`f-implementation-exec.md` — WAIVED**, window
  `01aa9e21133d8d391920f27db7f5ab0f3e220a13 phase f production 2080 cap 2000 files 118`.
  The recorded reason: the Pass 3 fixes (`7316e27f..a13ef27b`, 107 lines) were
  reviewed manually by all five reviewers with no findings, and the rest of the
  window was reviewed in rounds 1 and 2.
- **Does the judgement still look right?** Yes, on substance: no line in that window
  reached the retrospective unread by a reviewer. But the waiver is honest about a
  gap the record cannot close — the manual round's reports were not captured, which
  the Pass 3 security reviewer noted as process. So the waiver rests on evidence that
  exists only in this session's transcript, not on disk.
- **Is this becoming routine?** It is the second cap breach in this task family, and
  the cause is mechanical rather than a judgement call: see the recommendation below.
  The cap is doing its job; the changesets are too large, and the anchor rule makes
  them grow rather than shrink on a re-run.

No DEFERRED, DISCHARGED, UNPARSABLE or `unverified` line appears for any phase.

## What Went Well
- **The oracle held.** Capturing the heading fixtures from the *unconverged* reader
  (S1, `95e72cc2`) before touching `CWF::MarkdownParser` (S2, `816e0692`) meant the
  convergence was checked against something that did not share the implementation
  under test. The ordering is visible in git, which is what made TC-2 checkable.
- **The design stopped the work when the data disagreed.** S7b halted on CHANGELOG-003
  — a lost Task 138 heading — instead of correcting past it. That is a gate behaving
  as designed, and it surfaced a real data defect the correction then repaired.
- **The review rounds earned their cost.** Rounds 1 and 2 produced findings in all
  five lenses; the owner selected, and the selected fixes (`daa533f0`, `8ca68b61`)
  included a misattributed refusal class that would have sent an operator to the
  wrong line. Round 3, run manually, caught that the *new* class's message was still
  wrong for one of its two causes.
- **Refusal over default.** Every convergence point chose to refuse an undecidable
  input rather than return a plausible extent. The `undecidable-heading` class exists
  precisely so the operator is sent to the line that is wrong.

## What Could Be Improved
- **A re-run inside a phase re-reviews the whole phase.** The review anchor does not
  move within a phase, so the Pass 3 changeset — 107 lines of fixes — was measured as
  2080 production lines and breached the cap. The breach was mechanical, not a sign
  that 107 lines were unreviewable. This is the single largest process defect the task
  surfaced; recorded below.
- **Manual review leaves no evidence.** When the cap halts the phase and the owner
  chooses the review route, the five reviewers run by hand and the capture hook never
  fires. The verdicts are real and the waiver is truthful, but nothing on disk shows
  it. A future reader of `f-` sees a waiver and five uncaptured claims.
- **The classify/capture race cost a re-run.** `security-review-classify` in
  `testing-exec` reported `missing: best-practice` because it ran before that
  reviewer's `SubagentStop` capture landed. Re-running after the completion
  notification cleared it. Known, filed, and still costing a turn per occurrence.
- **A coverage test was mistaken for a red/green proof.** The level1-in-block
  assertions added in `a13ef27b` pass on the old code too, because the old message
  already echoed the detail. That is recorded in `f-`'s Pass 3 Results rather than
  quietly presented as proof of the wording fix — but it was nearly not noticed.

## Key Learnings
### Technical Insights
- **A shared grammar beats a shared function.** OD-A held: no new `section_extent`
  entry point was built. `heading_of` plus the existing `section_bounds` was enough,
  and every consumer that converged did so by adopting the *rule*, not by calling a
  new façade. A third entry point would have converged nothing.
- **Narrowing an extent is a security change, not a refactor.** The disposition guards
  (S7) exist because a narrower extent could have moved a `window` or `digest` line
  outside its section and turned a tampering refusal into a pass. The success criterion
  was written to forbid exactly that, and the tests assert it.
- **"Field absent" and "extent undecidable" must not share a return value.** Collapsing
  both into `undef` let a writer read "no anchor yet" and write a second anchor. S5's
  cut-short state is the smallest fix that distinguishes them.
- **String task numbers.** `275.2` truncates to `275` the moment a parser does
  `$num + 0`. The CHANGELOG parser now keeps the number as a string and validates it
  through `CWF::TaskPath`, reusing the dotted grammar rather than adding a third copy.

### Process Learnings
- **Re-planning beats patching a widened scope.** When OD-6 settled wide, a–e were
  re-run rather than amended. The duplicate phase commits on the branch are the cost;
  a coherent requirement set that actually covers the delivered work is the return.
- **The estimate was wrong in the safe direction for the wrong reason.** Three days
  assumed a migration tool. The lesson is not "estimate lower" but "cost the artefact,
  not the task": a one-off correction of two tracked files never needed a shipped tool.
- **Out-of-band fixes are legitimate and should be labelled.** The optional robustness
  suggestion (assert the refusal class at `t/review-round-headings.t:138`) was fixed
  after the `g-` checkpoint, by owner instruction, as a test-only commit outside the
  phases. Recording that it sits outside the phase record is what keeps the phase
  record honest.

### Risk Mitigation Strategies
- **Effective**: the oracle-first ordering (High risk "a self-consistent change passes
  unnoticed"); the byte-identical structural-map comparison (High risk "a model-facing
  output changes silently"); the stop-on-disagreement rule in S7b.
- **Unexpected**: the cap breach on a re-run. Not in the risk register, because the
  register assumed the cap measures new work. It measures the phase.
- **Early warning that proved valuable**: round 2 declining a third automated round on
  the explicit ground that it would breach the cap. That prediction was correct, and
  the breach arrived one pass later anyway.

## Recommendations
### Process Improvements
- **Narrow the changeset on a re-run within a phase.** A phase re-entered after its
  own checkpoint should diff from the last review, not from the phase anchor. Recorded
  as a BACKLOG entry (see Future Work); it is the cause of this task's only waiver.
- **Capture manual review output.** When the over-cap "review" route is taken, the
  reviewers' findings should land on disk the way the automated ones do, so a waiver's
  basis outlives the session.

### Tool and Technique Recommendations
- **Keep the oracle pattern for any parser convergence.** Capture from the old
  implementation, commit that capture first, then converge. It is cheap and it is the
  only thing that makes a self-consistent regression visible.
- **`cwf-record-code-review-disposition` exits 4 (`NON-NARROWING`) once a phase is
  checkpointed and still writes the record.** That is correct behaviour and worth
  knowing: the non-zero exit is not a failure to retry.

### Future Work
- A re-run inside a phase still diffs from the phase anchor rather than the last
  review (new BACKLOG entry, High).
- Manual over-cap review leaves no captured evidence (new BACKLOG entry, Medium).
- Two entries recorded during round 2 remain open: the CHANGELOG intro accepting a
  malformed entry heading, and BACKLOG-000 plus the `# Changelog` count bypassing the
  shared heading rule.
- **OD-5 remains open for the owner**: does `max-lines: 2000` stand as standing
  policy? This task's single waiver is the first datum that bears on it.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-17
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (two runs; the second follows the
  OD-6 widening).
- Execution: `f-implementation-exec.md` (S1–S8, three review rounds, the waiver),
  `g-testing-exec.md` (TC-1–TC-50, Pass 3 re-verification).
- Review reports: `changeset-reviews/implementation-exec/01aa9e21133d-1789639962/`
  (round 1) and the round-2 set linked from `f-`. The Pass 3 manual round was not
  captured.
- Key commits: `95e72cc2` (oracle), `816e0692` (the rule), `3c099129`, `56f67be6`,
  `235dd21c`, `0c31a714`, `9483e330`, `2670d9f7` (S7b), `a2f14f13` (sweep),
  `daa533f0` / `8ca68b61` / `a13ef27b` (review rounds), `b950f1bf` (out-of-band test).
