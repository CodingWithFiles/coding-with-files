# Measure report-capture context saving - Retrospective
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Baseline Commit**: 9ae7a3e01d235f146246095a7c34f39c82a97e8a
- **Template Version**: 2.1

## Summary
The task set out to measure whether the reviewer report-capture path saves parent context, and
to verify the plan reviewer family live. Both were answered. But the headline result is that
**both premises the task inherited from its backlog entries were false**, and the measurement
only became possible once they were corrected.

**The capture path works, and it saves far more than anyone had established.** Across this
task's own two changeset-family MAPs: 7 reviewers, **50,031 characters of report reduced to
~904 characters returned — 98.2%** — with *every single reviewer returning `findings`*, the
exact condition Task 243 recorded as making any saving impossible.

## Variance Analysis

| Dimension | Planned (a-task-plan) | Actual | Variance |
|---|---|---|---|
| Effort | 1–2 days, "mostly elapsed time waiting for MAPs" | One session, no waiting | Elapsed-time budget eliminated |
| Sample | ~5 MAPs, prospectively accumulated | 84 artefacts retrospectively + 2 MAPs prospectively | ~4× the intended corpus |
| Method | Observe future MAPs for a `no findings` case | Retrospective corpus + tier-1 self-observation | Restructured twice under review |
| Decisive case | "`no findings` cannot be arranged on demand" | Never needed — the premise was false | Premise falsified |
| Deliverable 2 | Fresh session required | Already satisfied by Task 244 evidence | No fresh session needed |

The effort variance is entirely explained by the requirements-phase restructure: the evidence
the prospective design would have waited days for was already on disk.

## What Went Well

**The review MAPs did the heavy lifting, repeatedly and decisively.** Three separate structural
errors were caught by reviewers, not by the author:
1. Requirements review: the study should be retrospective — 71 verdicts already existed.
2. Design review (three reviewers converging independently): the design would have concluded
   "the capture path doesn't save context" from `$BLOCK_FAMILY = 'changeset'`, a deliberate
   scope decision. That is the *same class of error the task existed to correct*, one level up.
3. Implementation review: the claim that no tier-1 evidence was obtainable was wrong — this
   task's own f and g phases run changeset-family MAPs, which is where the block actually
   fires. That single correction turned an inference-based study into a direct measurement.

**Pre-registration held.** D6 was committed in `76e48ab` before any number was computed, and
the verdict cites it. When the numbers arrived strongly positive, there was no room to
retrofit a rule to flatter them.

**The integrity discipline was not theatre.** TC-1's prefix-hash design (rather than a
whole-file hash of a log the hook legitimately appends to) made a falsifiable claim, and it
passed: 553-line prefix identical, all 84 artefact hashes unchanged.

**A security signal was surfaced rather than smoothed.** `prove -r t/` is red. The obvious fix
— chmod ten agent files to `0444` — would have been chmod-ing world-readable bits to silence a
gate. Declined, and raised as a High backlog entry instead. The testing-exec security reviewer
then showed the situation was worse than recorded: the umask where the test is *green* is the
umask where the files are a `validate` **violation**.

## What Could Be Improved

**Three of my own claims were wrong and needed reviewer correction.** Recorded plainly because
the pattern matters more than any one instance:
1. I told the user plan reviewers returning full reports was evidence of the substitution
   failing. It is by-design behaviour (`BLOCK_FAMILY`).
2. I wrote that no tier-1 evidence was obtainable. This task's own exec phases supply it.
3. I cited `session-hygiene.md:52-54` for cache-pricing rates it does not contain, and built a
   corroboration argument on a 30,000-character output-spill mechanism that applies to *command*
   output, not subagent returns.

Items 1 and 2 share a shape: **asserting a negative about the system's behaviour without
reading the gate that governs it.** One `grep` for `BLOCK_FAMILY` or `phase_re` would have
prevented both. Item 3 is the recurring fabricated-citation failure — the correct move is to
verify the source or write the claim as an untested conjecture, which is what the record now
does.

**The TC-10 guard detected but did not prevent.** The implementation plan was specifically
rewritten to stop manufactured `missing:` rows, and one was manufactured anyway. Detection
worked; the design could not enforce itself. The sharper finding — that
`security-review-classify --expect` has *no valid retrospective use at all* — is now a backlog
entry.

**Bulk enumeration ran in the parent context** — 23 classifier calls and the corpus listing —
in a task whose subject is context economy. It was declared in advance as an accepted cost, but
the best-practice reviewer is right that a subagent was the correct shape.

## Key Learnings

**1. A confound recorded is not a confound established.** Task 243 recorded "all five reviewers
returned `findings`, so the parent read all five anyway" as the reason its measurement came
back ≈ zero. That explanation was plausible, was written into the backlog, and shaped this
task's entire plan — and it was wrong. The acknowledgement is verdict-independent
(`subagentstop-changeset-review-capture:328-330`). **An inherited explanation deserves the same
verification as an inherited number.**

**2. Measuring a mechanism requires knowing where it is switched off.** The single most
dangerous moment in this task was the design phase, where a decision rule was about to convert
`$BLOCK_FAMILY = 'changeset'` — a documented, deliberate scope decision — into the finding
"the capture path does not save context". Three reviewers caught it independently. The general
rule: **before measuring whether X works, read the gate that decides where X applies.**

**3. Two mechanisms were being conflated, and separating them is the actual result.**
- The **capture path** saves unconditionally and verdict-independently: 98.2%.
- The **read rule** claws back in proportion to the `findings` rate: 61.3% on this MAP.
- Net: 36.9%.

Since post-Task-239 changeset verdicts are **100% `findings`**, the read rule currently fires on
essentially every reviewer. **The remaining work is in the read rule, not the capture path** —
which is what the original backlog entry hoped to learn, reached by a route it did not
anticipate.

**4. A failure-only log makes healthy operation look pathological.** 161 of 180 `capture
refused:` lines are the *normal* acknowledgement cycle (the ack turn carries no verdict block,
so the hook correctly declines to downgrade a good report). ~330 more lines are test residue,
because `$DIAG_LOG` is `$FindBin::Bin`-derived and survives the scratch isolation fix. I read
those as a live failure at first. **A diagnostic that records only failures, and cannot
distinguish test from production, will be misread — and was, twice, by two different tasks.**

**5. Absence-based attestation has a hidden dependency.** TC-6 attests capture succeeded by
showing *zero* failure lines naming tasks 244/245. That inference silently dies the moment
anyone implements the tail-keeping truncation an existing backlog entry proposes. Now recorded
as a do-not on that entry.

## Recommendations

1. **Fix the read rule, not the capture path.** The capture path delivers 98.2%; the read rule
   returns 61.3% of it. Any further investment in context economy for review MAPs belongs
   there. Worth asking why post-239 changeset verdicts are 100% `findings` — a reviewer set
   that never returns clean is either very thorough or under-calibrated, and that question is
   now the highest-value follow-up.
2. **Correct the stale 40–60k-per-report figure** at both sites, one of which is the stated
   rationale for the family gate and one of which ships to users. Raised.
3. **Resolve the permission-model contradiction with Option 1** (ceiling semantic in the test),
   not Option 3 (green but still blind). Raised as High.
4. **Give the capture log a test/live discriminator**, and log successful captures — the log
   currently offers a numerator with no denominator. Folded into the existing isolation entry.

## Metrics
- **Phases**: 8 (a–g, j), all Finished
- **Checkpoint commits**: 8
- **Review MAPs run**: 5 (3 plan-family, 2 changeset-family) — 24 reviewer invocations
- **Reviewer findings applied**: 30+ across all phases; 3 corrected errors of mine
- **Corpus analysed**: 84 artefacts, 79 real observations after fixture exclusion
- **Backlog**: 3 raised, 1 amended, 2 retired
- **Production code changed**: none (read-only discovery, as designed)
- **Known-red gate carried forward**: `prove -r t/` — pre-existing, diagnosed, raised

## Follow-Up Tasks
All raised in `BACKLOG.md`; none requires a task created now:
- Stale 40-60k-per-report figure (chore, Medium)
- `security-review-classify --expect` has no retrospective use (chore, Low)
- Permission model contradiction (bugfix, **High**)
- Test isolation guard entry — amended with the `$DIAG_LOG` case and the settled write-side
  answer
- Append-only log entry — amended with the truncation do-not

## Status
**Status**: Finished
**Next Action**: Merge to main (human decision)
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**
