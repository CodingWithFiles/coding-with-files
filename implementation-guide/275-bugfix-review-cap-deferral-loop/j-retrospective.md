# Review cap deferral loop - Retrospective
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-18
- **Review Anchor**: 1eb5ca289552036e4472619bd7910e9e23c4698f

## Executive Summary
- **Duration**: 10 days, 2026-09-09 to 2026-09-18 (estimated: 4-6 days, variance: +67% to +150%)
- **Scope**: Planned as one task; decomposed into three subtasks mid-flight (275.1, 275.2,
  275.3), all closed. Two planning phases (`b-`, `c-`) were re-run after an owner contract
  reversal. Scope was not widened; it was re-partitioned.
- **Outcome**: The four milestones landed. The deferral loop is closed for the case it was
  opened on — a phase whose review is discharged or waived advances the anchor, so the next
  phase's window no longer re-includes it. The task did not, however, escape the defect
  itself: its own `f-` phase breached the cap three times over, and the third shape of the
  failure (an anchor that never moves because `cwf-checkpoint-commit` is forward-only) was
  discovered *during* the task and filed for assessment rather than patched. That is the
  honest headline: the mechanism works, the model underneath it is still wrong.

## Variance Analysis
### Time and Effort
- **Estimated**: 4-6 days total, High complexity.
- **Actual**: 10 days elapsed across 13 phase commits.
  - Planning / Requirements / Design / Implementation plan / Testing plan: 2026-09-09 (one
    day for all five), then **re-run** 2026-09-11 for requirements, design and implementation
    plan after the over-cap contract reversal.
  - Subtasks: 275.1 (09-15/16), 275.2 (09-16), 275.3 (09-17).
  - Implementation exec: 09-09 (Pass 1), 09-18 (Pass 2, after subtasks merged).
  - Testing exec: 09-18.
- **Variance**: +67% to +150%. Two causes, one legitimate and one not.
  - **Legitimate**: the contract changed mid-implementation (no reviewer runs at all on a
    breach, reversing Task 223's docs-always-reviewed split). That forced a re-run of three
    planning phases and a change to the round taxonomy. Re-planning after a correctness
    change is the workflow behaving correctly, not slippage.
  - **Not legitimate as estimate error**: the estimate assumed the anchor problem had one
    shape. It had three. Each was found by executing, not by planning.

### Scope Changes
- **Additions**:
  - **Decomposition into three subtasks**, not planned at `a-` (the decomposition check
    recorded Complexity and Risk as triggered but concluded "single task"). That conclusion
    was wrong and was reversed under execution pressure.
  - **275.1** — the disposition binding and the halt's own closure fail-open: a halt record
    that did not refuse closure.
  - **275.2 / 275.3** — one section-extent function, and the Task 223 residue.
  - **The round taxonomy change** (`(Halted)` / `(Deferred)` / `(Waived)` mapping onto
    `ROUND_EVIDENCE_FREE` / `ROUND_PARTIAL` / `ROUND_COMPLETE`). Not in any plan. It was
    forced: with no lens running on a breach, every breached phase would have read
    `ROUND_EVIDENCE_FREE`, and a waiver would then not have advanced the anchor — which
    would have rebuilt the exact bug the task exists to remove.
- **Removals**: none descoped. The relocated-code discount (goal point: "moved code should
  not be charged as if it were new") ships only as the whole-file rename case that git
  already reports free; code moved *between* existing files is still charged twice. That is
  a partial, not a removal, and it is named in the denominator BACKLOG entry.
- **Impact**: the re-partition cost days and bought the only thing that made the `f-` window
  reviewable — each subtask carried its own phase disposition, so ~85% of the final 5326-line
  breach was already-reviewed code.

### Quality Metrics
- **Test Coverage**: suite green at **113 files / 2239 tests** (from 110 / 2141 at the close
  of `f-` Pass 1). `e-testing-plan.md` specified 47 test cases; `g-` measured **30 asserted,
  16 partial, 1 refuted**.
- **Defect Rate**: the `g-` phase's own record carried a false claim about what TC-71
  asserted, caught by the security reviewer and corrected in-phase. Three of the "partials"
  are plan errors rather than coverage gaps (TC-65 names two subs that exist nowhere; TC-85
  requires a `phase` argument this task deliberately deleted; TC-80 specifies a token the
  helper does not emit).
- **Performance**: not a performance task. The one measurement that matters is the cap
  denominator, and it behaved as designed once the anchor was correct: `g-` measured **36
  production lines against a cap of 2000** after the anchor rewrite, where the inherited
  anchor would have measured 5522 and halted.

## What Went Well
- **The reviewers caught the thing the author got wrong.** The security reviewer found that
  `g-`'s record claimed TC-71 asserted a property the test did not test. The phase had
  reproduced, in its own record, the defect class it was reporting on. That is the review
  subsystem doing precisely its job on its own maintainer.
- **Decomposition, once taken, was the thing that worked.** Three subtasks each reviewed
  under their own disposition turned an unreviewable 5326-line window into a 26-file,
  ~1500-line segment that fitted inside the cap in one round.
- **Executing the tests refuted two claims that reading would not have.** TC-73's assertion
  (`section_bounds` cannot be called without a fence map) is false — rvalue deref of undef
  yields undef, so the scan runs fence-blind and returns normally. And the 275.3 BACKLOG
  claim that the `SubagentStop` hook never fires on the review route is empirically wrong —
  the run marker is written before the cap check, so capture works.
- **Nothing was smoothed.** A failing test case was withdrawn and backlogged rather than
  weakened into asserting the fail-open. A digest mismatch was re-sealed as
  `superseded: halted unverified` rather than erased. An intermittent failure was recorded as
  intermittent with no root cause claimed.

## What Could Be Improved
- **The decomposition check at `a-` was answered and then ignored.** Two of five signals
  fired and the conclusion was still "single task". The signals were right. Had they been
  acted on at `a-`, the `f-` phase would not have needed two passes and a hand-scoped
  changeset.
- **Three plan files are stale and were left stale**: `b-requirements-plan.md`,
  `c-design-plan.md` and `e-testing-plan.md` all still carry the Task 223 contract. `e-` is
  the material one — its test cases specify behaviour the implementation has outrun, which is
  why `g-` reports 16 partials that are partly an artefact of the plan rather than of the
  code. Recorded at `f-` § "The over-cap contract changed mid-phase" and still open.
- **Line counts in prose are not facts.** `f-` carries 1472, 1636 and 5326 for the same
  quantity at different moments. The file says so itself. A count that does not carry the
  commit it was taken at is not a measurement.
- **The task needed a manual anchor rewrite to proceed.** `g-` inherited `f-`'s anchor and
  would have measured the identical window and halted identically. The owner rewrote it by
  hand. A workflow that requires hand-editing a security field to make progress has a defect
  in it, and that defect is now filed, not fixed.

## Key Learnings
### Technical Insights
- **The anchor has failed in three distinct shapes**, and the recurrence is the finding.
  Task 252/265 (deferral holds the anchor), Task 266 (nothing can record a discharge), and
  this task (`cwf-checkpoint-commit` is forward-only — it writes the *next* phase's anchor
  and refuses to overwrite one that exists, so a re-run phase inherits and cannot narrow).
  Three patches to one model is evidence the model is wrong.
- **Rvalue dereference of undef is silent in Perl** — no autovivification, no death, no
  warning. `section_bounds($lines, $re, undef)` therefore scans fence-blind and returns a
  plausible answer. A by-construction guarantee that rests on caller discipline with no
  enforcement is not a guarantee.
- **Parsed line shapes are a silent failure surface.** `**State**:` captures to end of line,
  so anything appended voids the token and the phase reads *unreviewed*. Safe direction,
  still wrong: the summaries never reach the next phase and the anchor does not advance.
- **A partial round is indistinguishable from a whole one** unless something says so in the
  same place. That is what made the docs-only review route a correctness problem rather than
  a saving, and it is the same indistinguishability the task exists to remove, one layer up.

### Process Learnings
- **A record is evidence; prose about a record is not.** Where the two disagree in this
  task's files, the record is right every time.
- **"Findings" is the honest token and should stay blunt.** It records what reviewers
  concluded, not what was done afterwards. The disposition of each finding belongs in its own
  section.
- **An intermittent test re-run until green is indistinguishable from a passing one.**
  `t/plan-round-resolve.t` test 48 failed once in a full run and passed three times after.
  Recorded as intermittent, no root cause claimed, hypothesis explicitly flagged unverified.
- **Estimating a bug by its known shape underestimates it** when the bug is emergent from two
  correct rules. There is no reason to expect it to have surfaced only once.

### Risk Mitigation Strategies
- **Risk 1 (silent anchor failure) — mitigation held.** The deferral predicate was changed
  only by *adding* a positively-evidenced discharge condition. `t/closure-gate.t` TC-46e
  asserts that a `(Waived)` record cannot suppress a lens `findings`, so a round that really
  reviewed something is judged exactly as before.
- **Risk 3 (this task breaches its own cap) — fired, as predicted, three times.** The
  mitigation ("that is data, not an embarrassment: record the measurement") was the right
  call and is what produced the denominator assessment.
- **Risk 6 (`permissions.deny` for `!` commands) — unresolved and correctly not relied on.**
  The design rests on detection, not prevention, exactly as the constraint required.
- **Unexpected**: the digest-verification break. 275.1 introduced an identity prefix into
  `_disposition_digest`, so a record sealed before that change could not verify after it.
  Not tampering. Worth noting that a hash-chain change invalidates prior records by design,
  and nothing warned about it.

## Recommendations
### Process Improvements
- **Treat the decomposition check as binding.** Two signals firing should require an explicit
  argued override, not a bare conclusion.
- **When a contract reverses mid-implementation, re-run the affected plan phases before the
  next exec phase, not after.** Three stale plan files reached the retrospective.
- **Make a waiver rate visible.** This task produced one waiver (275.3) and one discharge
  (275). Two data points are not a trend, but nothing currently counts them.

### Tool and Technique Recommendations
- **Counts should carry their commit.** A `(production lines, commit)` tuple rather than a
  bare number. The owner explicitly declined a BACKLOG entry for this; it is recorded here
  as a recommendation only.
- **Negative controls belong in any test that asserts an empty result set.** An empty result
  is also what a detector matching nothing produces. TC-71 needed this and initially lacked
  it.

### Future Work
- **BACKLOG — *What belongs in the review cap's denominator*** (discovery, filed this task).
  This is the successor work: all three anchor failure shapes in one place, arguing the model
  rather than the patches.
- **BACKLOG — *`section_bounds` accepts an undef fence map and scans fence-blind*** (bugfix,
  filed this task). Carries the TC-73 test that could not be written against current code.
- **Amend the 275.3 BACKLOG entry *The over-cap review route leaves no captured evidence*** —
  its central claim is empirically wrong (see `f-` § "The review route, taken").
- **Update `b-`, `c-` and `e-` through their own skills** to the post-reversal contract.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-18
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Code Review That Did Not Happen

Reported per `.cwf/docs/skills/retrospective-extras.md` § "Code review that did not happen".
Two phases in this tree carry a disposition, and neither is summarised away.

### 275 `f-implementation-exec` — DISCHARGED, with a superseded unverified entry

```
window 0dc151fca7a16f22e7753d782209b82c1ec131df phase f production 5522 cap 2000 files 261
superseded: halted unverified
```

**The discharge is confirmed.** All five lens sections carry `**State**: findings` with
`Report:` pointers resolving to preserved reports on disk under
`changeset-reviews/implementation-exec/0dc151fca7a1-1789718381/`. Two full manual rounds ran,
five lenses each; `security-review-classify` reported `changeset-context: present` and
`run-attribution: ok`. Findings are accounted for in `f-` §§ "Findings applied" and "Findings
recorded, not applied".

**Two qualifications, neither of which the record should be read without:**

1. **The discharge covers a hand-scoped window, not the one the breach names.** The breach
   names 5522 production lines across 261 files. What was reviewed is `0dc151fca7a1..008d575c`
   — this task's own `f-` work, 26 files, ~1500 production lines. The remainder is the three
   subtasks' code, withheld deliberately because each was already reviewed under its own phase
   disposition, and because re-reviewing reviewed code is the defect under repair. That
   reasoning is sound and is stated in the artefact's own context block. It is still true that
   the discharged window and the breached window are not the same window.
2. **`superseded: halted unverified` is flagged, as the guidance requires.** The Pass 1 halt
   record read as `HALTED (<digest mismatch>)` because 275.1 introduced an identity prefix
   into `_disposition_digest` after that record was sealed. The cause is understood and is not
   tampering — but an unverified record does not discharge anything, and the superseded
   entry's own reason and window survive only in `git log -p`, not in the phase file.

### 275.3 `f-implementation-exec` — WAIVED

```
window 01aa9e21133d8d391920f27db7f5ab0f3e220a13 phase f production 2080 cap 2000 files 118
```

**Reason recorded**: "Pass 3 fixes (`7316e27f..a13ef27b`) reviewed manually by all five
reviewers: no findings. The rest of the window was reviewed in rounds 1 and 2."

**Does the judgement still look right?** Yes, narrowly. The breach is 2080 against 2000 — 4%
over — and the waiver covers only the Pass 3 delta, everything else having been read in two
prior rounds. This is the shape a waiver should have: a small margin, an explicit account of
what was read and when. It is not a blanket acceptance.

**Are waivers becoming routine?** One waiver and one discharge across four task trees is not
a rate. But both exist in the task whose subject is the cap, which is worth stating plainly:
the only project currently generating cap breaches is the project working on the cap.

## Archived Materials
- Plan and phase files: `implementation-guide/275-bugfix-review-cap-deferral-loop/`
- Subtasks: `275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/`,
  `275.2-bugfix-one-section-extent-function-and-the-223-residue/`,
  `275.3-bugfix-one-section-extent-function/`
- Preserved reviewer reports: `changeset-reviews/implementation-exec/0dc151fca7a1-1789713290/`
  (round 1), `.../0dc151fca7a1-1789718381/` (round 2),
  `changeset-reviews/testing-exec/08344413d859-1789722764/` (`g-`)
- Phase checkpoint commits: `9942a133` (a) through `1eb5ca28` (g)
