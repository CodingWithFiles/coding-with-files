# One section-extent function and the 223 residue - Retrospective
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-16
- **Review Anchor**: ee5be41a5d2d0e0de3e2fc80a4278037d1a878eb

## Executive Summary
- **Duration**: one working day, about five hours of wall clock (estimate: 1 day; variance: nil).
- **Scope**: narrowed by owner decision (OD-C) after the first planning pass. The
  section-extent convergence moved to 275.3. This task kept the `Over cap` correction, the
  diagnostics fix and the Task 223 doc-review sweep.
- **Outcome**: all four success criteria met.
  - Preserved reports now state the over-cap fact read from a positive record.
  - Capture diagnostics reach a bounded two-tier destination. Losing both tiers is an
    accepted, recorded loss (OD-D).
  - The sweep closed against an enumerated set, with both inverted arguments corrected.
  - Hashes were refreshed in-commit. Suite green (110 files, 2195 tests); `validate` OK.

## Variance Analysis
### Time and Effort
- **Estimated**: 1 day in total, with no per-phase split.
- **Actual**, 2026-09-16:
  - First planning pass (a–e, before the split): 09:15–09:55.
  - Re-plan after OD-C (a–e): 12:44–13:09. OD-D was settled at 13:33.
  - Implementation exec: through 14:11.
  - Testing exec: 14:15. Owner-selected follow-up: 14:21.
- **Variance**: within estimate. The largest cost was re-planning all five plan phases after
  the split. Splitting before planning would have avoided it, but the split was only arguable
  once the first pass had exposed the false "stale manifest window" claim.

### Scope Changes
- **Removals**: S4, the section-extent convergence, moved to 275.3 with OD-A attached:
  `section_extent` is not built, and `CWF::MarkdownParser` already covers it.
- **Additions**: three owner-selected review findings after `g-`:
  - `doc_pathspec`'s dead include form deleted;
  - `render_context_block` takes named arguments;
  - TC-31d2 does TC-31d's full check.
- **Impact**: the production window stayed at 439 lines against a cap of 2000, so no phase
  halted.

### Quality Metrics
- **Test Coverage**: 24 planned cases pass. Each defect was first shown failing at
  `be711925`, in an extracted old tree.
- **Defect Rate**: review found no correctness defect in shipped behaviour. The findings were
  advisory (simplification, test strictness, two stale records), and the owner selected three.
- **Size**: 17 code, test and skill files changed (+548/−129). Across all files, including
  task docs: 58 files (+4243/−129).

## What Went Well
- **Regression-first against an extracted baseline tree** (`git archive be711925 .cwf`). It
  proved every new test fails on the old code without touching the working tree.
- **Recording the over-cap fact positively (OD-B)** removed the inference entirely. The
  consumer is one anchored whole-line match with an explicit value set, not a deduction from
  absence.
- **The split paid off.** It removed the last decomposition signal, and the review window
  stayed small enough for all five lenses to run on the whole changeset.
- **Reviews caught a real record defect**: a follow-up that `b-` and `c-` said was filed had
  never been filed.

## What Could Be Improved
- **A false claim survived three plan files.** The "splitting leaves a stale manifest window"
  argument was never checked against `script-hashes.json`, and it held the split shut for a
  whole planning pass.
- **Classify raced the capture.** Classifying on hand-back messages gave `missing`/`error`
  for reviewers whose reports were written moments later. Re-running after the completion
  notifications was correct, but nothing in the skill enforces that order. Filed in BACKLOG.
- **Hook tests still append to the real scratch-base log.** Filed in BACKLOG (Low).
- **Integrity tests fail mid-edit**, while a script is 0700 or its hash is stale. That is
  expected, but it cost a full suite run each time. Seal and hash before running the suite,
  not after.

## Key Learnings
### Technical Insights
- A consumer that infers a fact from the absence of a record fails open as soon as its
  producer changes. Emit the negative explicitly, and make the consumer refuse a record it
  cannot parse.
- A fallback chain that advances only on a pre-flight test does not survive a write failing
  after that test. Walk the chain at append time, and advance on the append's own return value.
- Named arguments are worth their cost once a sub takes two adjacent values of the same type.

### Process Learnings
- Check a claim that blocks a decision against its source before it is carried into the next
  plan file. A three-file chain of citations is not verification.
- Classify on completion notifications, never on hand-back text.

### Risk Mitigation Strategies
- R1 (fail-open, one source along) closed by construction (OD-B), not by care.
- R2 (writes across a repository boundary) closed by removing the script-relative fallback and
  pinning it with TC-31, which runs the real hook against a genuine temp repository.
- R4 closed by decision (OD-D). The "signal" option could only have been measured against a
  single Claude Code build.

## Recommendations
### Process Improvements
- At the first planning pass, test every "why not split" argument against the code.
- Make the classify step wait for all launched reviewers' completion notifications (BACKLOG).

### Tool and Technique Recommendations
- Use the extracted-baseline regression-first method for any bugfix whose tests live beside
  the code under test.

### Future Work
- **275.3**: section-extent convergence. It inherits OD-A, the truncation-signal point and
  the `RealBin`/`Bin` question.
- BACKLOG entries filed by this task:
  - hoist the changeset-context check into `CWF::SecurityReview`;
  - the ledger hook's script-relative log;
  - reader pointers that do not name the fallback log;
  - the hand-back/capture classify race;
  - hook tests littering the real base log.
- Not selected by the owner and left as is: the unused regex captures in `_over_cap_of`, and
  minor TC-31 wrapper nits (unchecked close/chmod).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-16
**Sign-off**: The maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-` through `e-` in this directory. Execution records: `f-` and `g-`.
- Preserved review reports:
  - `changeset-reviews/implementation-exec/be71192510a1-1789567716/`
  - `changeset-reviews/testing-exec/feb6983080d4-1789568036/`
- Commits: `89d9b5ba` (S1/S2), `51abd299` (S3), `24875f0d` (S4–S6), `feb69830` (f), `ee5be41a` (g),
  `765698e9` (follow-up). Checkpoints branch holds the full chain.
