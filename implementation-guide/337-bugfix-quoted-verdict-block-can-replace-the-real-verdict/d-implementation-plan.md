# Quoted verdict block can replace the real verdict - Implementation Plan
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2

## Goal
Implement Quoted verdict block can replace the real verdict following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: buys Correct (no quoted block can become the verdict) and Simple (one reading, two functions fewer),
  and spends a little Efficient: a report whose verdict is in doubt costs a new round
- **Expected size**: 330
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/SecurityReview.pm`: the one reading, `holds_verdict_fence`, `verdict_fault`, and the two warnings
- `.cwf/lib/CWF/ReviewCapture.pm`: the replacement test and the header that derives it
- `.cwf/scripts/hooks/subagentstop-changeset-review-capture`: what the reviewer is asked after a write
- `.cwf/lib/CWF/ReportPreserve.pm`: the `State:` line of a kept `error`

### Supporting Changes
- `.cwf/scripts/command-helpers/security-review-classify`: header and usage
- `.cwf/scripts/command-helpers/plan-round-resolve`, `.cwf/lib/CWF/Common.pm`: a comment each
- `.cwf/docs/skills/cwf-agent-shared-rules.md`: rule 2, "Layout", "Capture is monotonic", "If you are asked to re-emit"
- `.cwf/docs/skills/security-review.md`: "Verdict container", the monotonic and re-emit paragraphs, the two-mode
  paragraph after "Reconcile", and the `State:` line in "Preserving the reports"
- `.cwf/docs/skills/plan-review.md`: the `State:` line, twice, and the Author Response instructions
- `.cwf/docs/workflow/stop-hooks-framework.md`: the re-emit item and the monotonic paragraph
- `.cwf/docs/glossary.md`: "preserved report" and "acknowledgement"
- `.cwf/docs/reference/cwf-markdown-reader.md`: the fence roster's row for this parser
- `.cwf/security/script-hashes.json`: every changed file it records, in the same commit
- Tests: `t/security-review-classify.t`, `t/security-review-module.t`, `t/subagentstop-changeset-review-capture.t`,
  `t/pretooluse-changeset-review-capture.t`, `t/review-report-preserve.t`, `t/report-preserve.t`,
  `t/reviewer-report-contract.t`, `t/plan-round-resolve.t`
- **Deletes**: classify_message, verdict_summary, _valid_verdicts, $CLASSIFIER

## Implementation Steps
### Step 1: Show the defect
- [ ] Write the AC1 test and the AC4 three-message test, and run them on the present code: both must fail
- [ ] Keep the output for f-

### Step 2: The one reading (D1)
- [ ] Replace `_valid_verdicts` with `_read_verdict($text)`, which returns the verdict or `(undef, $fault)`:
      count the lines that match the present opener pattern; unless there is one, return the fault; then read that block
      with the present closing and state rules; then refuse any line after it that is not blank. Every caller takes it in
      list context, and its comment says so: in scalar context the fault would pass for a verdict
- [ ] Rest `classify_text`, `verdict_detail`, `holds_verdict_fence` and `verdict_fault` on it, or on its opener pattern
- [ ] Remove the second argument at both calls, `verdict_summary`, the `summary` field, `classify_message`,
      `$CLASSIFIER`, and imports nothing uses any more. Replace the header and POD text about them with the four
      functions in c-'s interface table
- [ ] Keep the comment that says why this parser shares no code with `CWF::MarkdownParser`

### Step 3: Capture (D2, D3)
- [ ] `ReviewCapture`: replace only when the stored report holds no fence and the new one does. The refusal line in the
      log says which of the two failed, in fixed words
- [ ] Stop hook: no fence → the correction; no fault → the acknowledgement; otherwise no decision
- [ ] State the rule in the module's header, and have the hook's header point to it instead of repeating the table

### Step 4: The explanations (D4)
- [ ] `classify_dir`: one warning for each scratch report with a fault: the file, the fault, "it takes a new round or, at
      the round limit, the owner's waiver". A report that is not valid UTF-8 gets the same warning, with that as its fault
- [ ] `_copy_verdict`: add the fault to the tampering warning, and name the author's response as a possible cause only when
      the fault is more than one block. With no fault, say that the copy's one block does not say `findings`; TC-17 in
      `t/security-review-classify.t` is that case and pins the words
- [ ] `ReportPreserve`: the `State:` line for `error` says "not a completed review; take no verdict from it"

### Step 5: Documents (D5)
- [ ] Say in one place, "Layout" in the shared rules, which block counts and how to show one: in words, or with `> ` before
      each line; indenting is not enough; never the reviewer's own block inside another fence. The other documents link
      there or drop their copy
- [ ] Search `.cwf`, `.claude`, `docs` and `t`, ignoring case, for `last[- ](valid[- ])?block`, "position-independent",
      "verdict-less", "not an upgrade", "valid verdict" and the old `State:` line; nothing that contradicts FR1 is left

### Step 6: Check
- [ ] The changed tests, then the full suite, `cwf-manage validate`, and `cwf-manage fix-security` for permissions only
- [ ] Read every preserved report under the old and the new rule: only the 15 named in b- and the three merged by hand
      in Task 306 may differ, and no closed phase may reopen

## Code Changes
The reading is the only part whose order matters, so it is shown. The rest is described above.

```perl
sub _read_verdict {
    my ($text) = @_;
    my @lines = split /\n/, $text // '', -1;
    my @open  = grep { $lines[$_] =~ $FENCE_RE } 0 .. $#lines;
    return (undef, 'it holds no verdict block') unless @open;
    return (undef, 'it holds ' . @open . ' verdict blocks, and only one may appear') if @open > 1;
    # ... then the block that starts at $open[0]
}
```


## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Applied as written, with a wider document search. 616 production lines against 330 expected.

## Lessons Learned
Count the documents that repeat a rule when estimating a change to it.
