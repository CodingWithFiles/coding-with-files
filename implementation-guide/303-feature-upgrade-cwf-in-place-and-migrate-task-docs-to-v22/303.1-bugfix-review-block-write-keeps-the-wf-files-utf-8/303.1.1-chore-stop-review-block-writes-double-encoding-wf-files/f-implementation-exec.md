# Stop review-block writes double-encoding wf files - Implementation Execution
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Review Anchor**: f74a8b049c118d0ee77bfdde40854cd3f3621130
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Failing tests first
- **Actual**: `one_round` (`t/v22-rounds.t`) takes `reports => {lens => octets}` and
  `before_preserve => sub`; the roster and `--expect` follow the report lenses; all
  capture lines go in one write. Six subtests added (AC1, FR1 line ends, AC2 round,
  AC2 direct, AC3 helper, AC3 direct). On the unfixed code AC1 failed: the `## Goal`
  line came back double-encoded (`—` as `C3 A2 C2 80 C2 94`) and the block had no
  `Summary:`.
- **Deviations**: the report fixtures encode with Encode's lax `utf8`: the strict
  `UTF-8` encoder writes U+FDD0 as U+FFFD, which would have tested the wrong character.
  Through the helper, U+FDD0's bytes then fail the strict report decode, so that lens
  gets no summary from FR3 rather than FR4; the direct table covers FR4 for it.

### Step 2: The fix
- **Actual**: `Common.pm` exports `$INVISIBLE_OR_UNASSIGNED`; `review_block_set` reads
  with `_read_normalised_for_write`, refuses an empty file, and adds the new class to
  the summary gate; its POD names the refusals. `review-report-preserve` decodes each
  report strictly before `verdict_summary`; its `block-unwritable` POD names the FR5
  causes. `t/v22-rounds.t` passes (22 subtests); `prove -rQ t/` passes (164 files,
  3447 tests).
- **Hashes**: `cwf-manage validate` flagged exactly the three edited files; their
  `script-hashes.json` entries were refreshed and validate is OK.

### Step 3: Inventory rows
- **Actual**: 303.1's `site-inventory.md` gains a `review-report-preserve:398` row (the
  strict report decode) and a `security-review-changeset:2290` `scrub_summary` row
  (decode first, then both classes; name them in the shared-rules byte-layer table).

### Step 4: Repair 303's trees
- **Actual**: `LC_ALL=C grep -lP '\xC3[\x80-\xBF]\xC2[\x80-\xBF]'` over the phase
  files of 303, 303.1 and 303.1.1 lists none; no repair was needed. This phase's own
  round is the first written by the fixed code; g- runs the grep over it (TC-8).

### Round 1 fixes
- **security-1** (owner chose to fold it in): the review-record mask hid a `Summary:`
  or qualifier line the writer now refuses. `_mask_free_text_ok` (TaskState.pm)
  decodes the line strictly and refuses `$LINE_BREAKING` and
  `$INVISIBLE_OR_UNASSIGNED` before `masked_free_text_ok`, so such a line stays in
  the hash and a hand edit of it is a post-round change. Pre-scan of all 2475 tracked
  phase files: no line changes masking, so no recorded hash moves. Five mask cases
  added to `t/v22-rounds.t`.
- **misalignment-1**: the `_read_bounded_text` comment no longer says every report
  decode substitutes.
- **misalignment-2**: `t/v22-rounds.t` imports `read_file` by name.
- Hashes refreshed for `Common.pm` and `TaskState.pm`; validate OK; `prove -rQ t/`
  passes (164 files, 3447 tests). This round's block (the first written by the fixed
  code) has no double-encoded text.

### Round 2 fixes
- **improvements-1 / misalignment-1**: the summary rule lives once, in
  `CWF::Common::summary_text_ok` (decoded characters: no line break, nothing in
  `$INVISIBLE_OR_UNASSIGNED`, `masked_free_text_ok`'s form). `review_block_set` calls
  it; the mask decodes then calls it (`_octets_summary_ok`).
- **robustness-1**: the U+0085 mask case is upgraded so it meets the line-break rule;
  a tab case added.
- **robustness-2**: three qualifier mask cases added; `security-review.md` and the
  `review_record_masked` POD name the new conditions.
- Hashes refreshed (`Common.pm`, `TaskState.pm`, `security-review.md`); validate OK;
  `prove -rQ t/` passes.

### Round 3 fixes
- **misalignment-1**: `summary_text_ok` renamed `record_free_text_ok` (it also governs
  qualifier lines); the mask's wrapper is `_octets_free_text_ok`.
- **best-practice-1**: TaskState imports `record_free_text_ok` by name.
- Hashes refreshed (`Common.pm`, `TaskState.pm`); validate OK; `prove -rQ t/` passes.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

## Review: implementation-exec

Run key: `a46b4392dd62-1792045015`

### Security Review

**State**: no findings

Summary: the writer and the review-record mask now share one check on decoded text, which keeps the 500-byte cap and refuses tabs, control, hidden, reordering and unassigned characters on summary and qualifier lines; every refusal keeps the line in the hash

### Best-Practice Review

**State**: findings

Summary: the shared summary check follows Perl best practice (one predicate for a security rule, explicit returns, Unicode properties, tests that expect rejection); one minor nit: the new summary_text_ok is added to the export list but its only caller calls it by full module name instead of importing it, so the export is unused

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.1-chore-stop-review-block-writes-double-encoding-wf-files/changeset-reviews/implementation-exec/a46b4392dd62-1792045015/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the summary rule now lives in one shared check that both the review-block writer and the review-record mask call, so the earlier duplicate copy is gone; the rest reuses the existing patterns, decode idiom and test helpers, and adds no file

### Robustness Review

**State**: no findings

Summary: both earlier gaps are closed: the U+0085 and tab mask cases now reach the line-break check, and qualifier cases cover the strict, tab and variation-selector paths; the shared summary check keeps the octet cap and refuses a failed decode

### Misalignment Review

**State**: findings

Summary: the duplicated summary rule is now one shared check that both the review-block writer and the mask call; one minor nit remains: the shared check is named for summaries though it also governs qualifier lines, where the module elsewhere calls this text "free text"

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.1-chore-stop-review-block-writes-double-encoding-wf-files/changeset-reviews/implementation-exec/a46b4392dd62-1792045015/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

Both round-3 findings are cosmetic (a rename and an import), applied with no logic change; suite and validate pass.

```text
round a46b4392dd62-1792045015 digest-of-round 08c13c90fc73
superseded re-review
digest f5bd75354821
```
