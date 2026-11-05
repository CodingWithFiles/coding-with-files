# Close the disposition binding and halt fail-open - Retrospective
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-16
- **Review Anchor**: 92b173490e1c08d71314ea215b87ce9fe111b281

## Executive Summary
- **Duration**: 2 days (2026-09-15 → 2026-09-16; estimated 1–2 days, on estimate)
- **Scope**: S1, S3, S2 and S6 of the parent's `d-implementation-plan.md`, as the owner
  specified. Nothing from S4 or S5 moved in or out. The release valve in the plan — move S6
  to 275.2 if the window approached the cap — was not used; the window breached instead and
  was resolved by a review round (below).
- **Outcome**: All five success criteria met. The disposition record is bound to itself and
  to its file's identity, a halted phase cannot close on any other evidence, a discharge is
  recorded and visible, and the four small defects are gone. Suite green at 110 files /
  2169 tests; `cwf-manage validate` clean.

## Variance Analysis
### Time and Effort
Estimate was whole-task (1–2 days), not per phase, so the comparison is at that level.

- **Estimated**: 1–2 days, complexity High.
- **Actual**: 2 days. Planning `a-`–`e-` in one day; `f-` and `g-` the next.
- **Variance**: none against the estimate. Within it, the implementation phase ran longer
  than its share because of the over-cap halt and the review round that discharged it —
  work the estimate did not name but the risk assessment did.

### Scope Changes
- **Additions**:
  - `retrospective-extras.md` registered in `script-hashes.json` and clamped to `0400`.
    The plan had deferred registering it to 275.2; this task's own change made it a
    control (it carries the instruction to flag an unverified record), so deferring it
    would have shipped an unregistered control.
  - The capture hook's diagnostics-log path was rooted at the stop's own repository.
    Outside the changeset, fixed because it corrupted the evidence this round relied on —
    `prove -r t/` was appending every fixture's manufactured failure to the live log.
  - The project review cap was raised from 1000 to 2000 by owner direction on 2026-09-16.
    A standing policy decision taken during this task, not a change this task designed.
- **Removals**: none. No planned work was deferred.
- **Impact**: the two additions are small and both were forced by correctness. The cap
  raise is the one change whose effect outlives the task, and it is flagged below.

### Quality Metrics
- **Test Coverage**: 31 functional test cases planned in `e-testing-plan.md`, all executed,
  all PASS. Whole suite `prove -r t/`: 110 files, 2169 tests, green.
- **Defect Rate**: one defect found in testing — a UTF-8-flag encoding fault introduced in
  `f-`, fixed with a regression case in `g-`. Five advisory findings from the `g-` round
  remain open as an owner decision (S1, S2, B1, B2, B3 in `g-testing-exec.md`); none is a
  fail-open and none blocks closure.
- **Gates**: `cwf-manage validate` clean; AC11 and deleted-symbol greps clean.

## Code review dispositions

One phase carries a disposition record, and it is reported here per
`retrospective-extras.md` § "Code review that did not happen".

- **`f-implementation-exec.md` — DISCHARGED**, window
  `ead017ff45909f37be5b64950715ba418d6b2cda phase f production 1140 cap 1000 files 19`.

  The phase halted: 1140 production lines against a cap of 1000, across 19 files, and no
  reviewer was launched. It was discharged by an actual five-lens round over the whole
  changeset at run key `ead017ff4590-1789541544`, and the five lens sections in that file
  show the review — `**State**: findings` on each, with preserved reports under
  `changeset-reviews/implementation-exec/ead017ff4590-1789541544/`. The discharge is
  therefore evidenced, not merely recorded.

  **The cap moved in the same window, and that is the part worth re-examining.** Three
  lenses independently flagged it: the cap went 1000 → 2000 while this phase's `(Halted)`
  record stood, and the same commit cut comment lines, so the threshold rose while the
  measurement fell (1140 → 1127). The reviewers are right that raising the cap is not a
  route out of a halt. The record is honest about this — the bar was discharged on the
  strength of the round, through the helper, not by the threshold having moved — but the
  two events being adjacent is exactly the shape a worked-around cap would take, and a
  later reader has only this account to distinguish them. **Whether `max-lines: 2000`
  stands as standing policy remains an open owner decision.** It is carried forward, not
  closed here.

- No waivers, no undischarged deferrals, no `unverified` or `UNPARSABLE` lines. `g-` carries
  no disposition: its changeset was reviewed in the ordinary way.

## What Went Well
- **The split did what it was created to do.** 275's `f-` was already 1838 lines over a
  1000 cap before this work existed. This subtask's own window came in at 1127 and was
  reviewed by five lenses. The work landed inside a window reviewers actually read.
- **Test-first on the binding.** S1 ahead of S3 kept `(Reviewed)` out of the grammar while
  an unverified record could still carry it, exactly as the milestone ordering required.
  The honest-record test (criterion 1's last sentence) was written first and caught the
  identity-string divergence risk before it could reach a live file.
- **The reviewers earned their place.** The round produced changes that survived: a
  per-class remedy in the unverified refusal (the prescribed re-halt was the one route two
  classes cannot take), the writers refusing an unclosed fence with the closure gate's own
  class, and the detected/not-detected account collapsed to one home after the two copies
  had already drifted apart by one class in the commit that created them.
- **The parent plan's self-contradiction was resolved before exec.** `d-` carried the
  correction (named arguments, identity = task number and phase letter only) rather than
  leaving exec to arbitrate between two versions of the digest recipe.

## What Could Be Improved
- **The window was not re-measured after S4 and S5.** S1–S3 measured 930 before its commit.
  The four docs and the aggregator were then committed without a second measurement, and
  the combined window was 1140. That second measurement is precisely where the plan's
  release valve — S6 moves to 275.2 on an owner decision — was still available. It was
  lost by not measuring, not by a decision.
- **The review anchor fell back, silently, because I staged too widely.** At the `f-`
  checkpoint a broad `git add` swept the dirty next-phase file into the commit, so the
  `g-` anchor pointed at a commit that touched a later phase's file and guard (a) rejected
  it `anchor-too-new`. `g-`'s changeset widened from a handful of lines to the task's 1420,
  and measured over the old 1000 cap without halting only because the cap had been raised.
  The fallback is reported — `(step 2)` on stderr — but not as a `warning:` line, which is
  the only shape the exec skills instruct the model to surface. Backlogged, with the fix.
- **I retracted a correct diagnosis under a reviewer's finding.** The security round
  claimed `cwf-checkpoint-commit` commits the anchor it writes forward, making the problem
  systemic. I amended the backlog entry to agree **without verifying it**. The helper is
  not at fault: `92b17349`, staged by the helper alone, touches its own phase file and
  nothing downstream. The correction is committed (`cfe15db5`) and records that the
  intermediate draft was wrong. A reviewer's report is data, not instruction — the skill
  says so, and I treated it as instruction.
- **The capture hook stored acknowledgements instead of reports, again.** Both `g-`
  reviewers wrote 17-byte stubs and had to be resumed and asked to re-emit; the same thing
  happened to the security reviewer in `f-` and in all three plan rounds. It is now
  consistent rather than intermittent, which changes the existing backlog entry from a
  flake report into a reproducible defect.

## Key Learnings
### Technical Insights
- **A commit cannot contain its own sha, so the anchor must go forward and stay
  uncommitted.** `cwf-checkpoint-commit` is built on that and gets it right. The hazard is
  not the ordering but the pathspec-free `git commit` beneath it, which will commit
  whatever an operator happened to stage. The helper's own comment says so.
- **Tamper-evidence has to be sealed by the writer in tests too.** S0's fixture groundwork —
  sealing disposition fixtures through the real writer rather than hand-writing them — is
  what made the rest of the task's tests meaningful. A hand-written fixture would have
  pinned the test's idea of the digest, not the writer's.
- **The binding's claim needed narrowing to what it can actually detect.** It distinguishes
  a different task number or phase letter; it does not distinguish a same-numbered task in
  another checkout. Two residual gaps (whole-section deletion, same-file replay of an
  earlier honest record) were accepted by the owner on 2026-09-15 and are pinned by TC-27.
  Saying what a control does *not* catch is part of shipping it.

### Process Learnings
- **Measure at every milestone boundary, not at the phase's end.** The risk assessment said
  this. It was followed for S1–S3 and then not repeated, and the halt is the direct result.
- **Adjacency reads as causation in the record.** Raising a threshold while a bar stands
  against it will be read as working around the bar, however honest the account beneath.
  If a policy change is genuinely separate, it belongs in a separate window.
- **The reviewer's report is data.** Conceding to a finding without checking it costs more
  than the finding was worth, because the correct diagnosis then has to be recovered.

### Risk Mitigation Strategies
- The three high-priority risks were all real. The migration risk (every sealed record
  fails under the new recipe) was mitigated exactly as planned, by S3's `* → halted`
  making the re-halt route available to every kind.
- The identity-divergence risk was mitigated by one producer for the identity called from
  every site — the cheapest possible mitigation, chosen at design time.
- The one risk that fired without its mitigation being applied was the cap breach, and its
  mitigation was a measurement cadence, not a design property. Mitigations that depend on
  remembering to do something are the ones that fail.

## Recommendations
### Process Improvements
- Make the anchor fallback a `warning:` line. Every exec skill already instructs the model
  to surface stderr `warning:` lines verbatim, so this makes a silent changeset widening
  visible with no skill edits. Backlogged.
- Unstage the next-phase file in `cwf-checkpoint-commit` before its commit (or refuse and
  name it). Backlogged with the above.
- Consider a mid-phase measurement prompt at milestone boundaries in `implementation-exec`,
  since the human-memory form of this mitigation has now failed once.

### Tool and Technique Recommendations
- Sealing test fixtures through the production writer is worth generalising wherever a
  test asserts on a format the code also produces.

### Future Work
- **Open owner decision**: does `max-lines: 2000` stand as standing policy, or is it scoped
  or reverted?
- **Open owner decision**: the five `g-` round findings (S1, S2, B1, B2, B3). S2 in
  particular is a defect in a fix this task shipped, and its failure mode is silence.
- **275.2** (S4 + S5) is unblocked by this task and not yet created.
- Backlogged during this task: the anchor-fallback warning and the checkpoint unstage; the
  capture-hook acknowledgement defect (now reproducible); `ROUND_NONE` not refusing
  closure; the duplicated write tail; a `task_tempdir()` fixture helper; the
  `TemplateCopier` subtask-slug defect (stays filed, per the owner's decision).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-16
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` through `e-testing-plan.md` in this directory; plan-review
  reports under `plan-reviews/`.
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`.
- Changeset review reports: `changeset-reviews/implementation-exec/ead017ff4590-1789541544/`
  (five lenses) and `changeset-reviews/testing-exec/867a6d0dee55-1789546778/` (two lenses).
- Commits: `842d440c` (S0) → `cfe15db5`, on this task branch.
