<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 337
     Window start: 256ef5032e9d9404fe14f26c6772098cbb8825a5   Run key: 256ef5032e9d-1798054456
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the fixture gets a valid verdict, and the test asserts that it has one before comparing. Corner case: that assertion fails if the fixture ever stops having a verdict again (Correct)
- misalignment-2: applied — minor; as improvements-1 (Simple)
- misalignment-3: applied — minor; as improvements-2 (Correct)

I checked the design as it stands now, and this round's changes to b- and c-, against:
- the alignment set, applying each entry only where its condition is met
- `CWF::SecurityReview`, `CWF::ReviewCapture`, `security-review-classify`, the stop hook, `lens_detail` in `review-report-preserve`, and the `plan-round-resolve` comment
- the shared rules, `security-review.md`, `best-practice-review.md`, `plan-review.md` and both exec skills, by section or search
- the tests that call the classifier or carry a verdict block
- the plan-time dead-code heuristics

The alignment set has one defect: `central-template-pool` has a truncated `applies-when`. It does not bear on this plan. Nothing was dropped.

**Last round's findings.** All three are applied correctly:
- The only callers of `classify_message` are the capture gate and the stop hook. The design now gives both of them in-process questions, and D3 says what happens to a reviewer's own `error`.
- `plan-round-resolve` is on the list of files to change, and the reason given is right. The opener test allows leading whitespace, so a diff context line can open a fence.
- The header test in `t/review-report-preserve.t` is named.

**Alignment.**
- The design extends the one existing parser and adds no second one.
- It keeps the documented independence from `CWF::MarkdownParser`.
- The upgrade cases in both hook tests start from a report with no fence, so D2 does not change them.

I did not read the source-history files, and I did not re-measure the preserved-report counts. No finding depends on either. I read the code and tests but ran nothing.

## Findings

1. **One existing test will pass without checking anything, and the design does not list it**

   Where: "Existing code", "Test expectations that change"; D1; AC7 in `b-requirements-plan.md`.

   - `t/report-preserve.t:408-416` ("no rewrite changes the verdict") checks that rewriting private paths never changes how a report reads. It compares `verdict_detail` before and after the rewrite.
   - Its fixture puts text after the closed block, to show that a rewrite cannot turn that text into a fence. Under D1, text after the block is a fault, so `verdict_detail` returns undef on both sides.
   - Undef equals undef, so the test stays green whatever the rewrite does. AC7 looks only for expectations that change, so it will not catch this.

   Fix: add this test to the list. Change its fixture so that the original report has a valid verdict, with the path text before or inside the block, and assert that the verdict is defined before comparing. A case with text after the block can stay if it compares `verdict_fault` instead.

   Grade: Correct, minor

2. **The `classify_message` token tests should be removed, not moved to `classify_text`**

   Where: "Existing code", "Test expectations that change" ("the others move to `classify_text`").

   - TC-M1 and TC-M2 in `t/security-review-module.t` repeat the parser's token cases because the subprocess wrapper needed its own check. With the wrapper gone, they test the same function as standard-input mode, which only decodes its input and calls `classify_text`.
   - The same cases already exist in `t/security-review-classify.t`: valid states (TC-C1 to TC-C3), no block (TC-C5 and TC-C6), a wrong state (TC-C7), two blocks (TC-C10 and TC-C11) and the echoed placeholder (TC-C12).
   - `t/run-marker-contract.t:691` also passes each valid state to `classify_text` directly.
   - TC-M5 tests the UTF-8 pipe to the subprocess, which no longer exists.

   Fix: delete TC-M1, TC-M2 and TC-M5 with the subprocess tests, and keep the `classify_dir` and `overwrite_licensed` parts of the file. What is lost: one non-ASCII `findings` case through `classify_text`. The non-ASCII reports in `t/security-review-classify.t:768-769` cover that through `classify_dir`.

   Grade: Simple, minor

3. **Removing `$CLASSIFIER` leaves a comment in another module that points to it**

   Where: "Existing code", the `classify_message` and `$CLASSIFIER` bullet.

   - `.cwf/lib/CWF/Common.pm:1742` explains `$MARKDOWN_READER` by saying that it mirrors `CWF::SecurityReview::$CLASSIFIER`. After this change that name does not exist.
   - `Common.pm` is not on the list of files that change.

   Fix: add it to the list and drop that half of the comment; the `$SCRATCH_BASE` comparison is enough. If the file is hash-recorded, refresh its entry in the same commit (`.cwf/docs/conventions/hash-updates.md`).

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the design fits the existing parser and hooks, with three small gaps: an existing path-rewriting test will compare undef with undef and pass without checking anything, token tests kept for the removed subprocess wrapper repeat cases another test file already has, and a comment in the common library will name a variable that is gone
```