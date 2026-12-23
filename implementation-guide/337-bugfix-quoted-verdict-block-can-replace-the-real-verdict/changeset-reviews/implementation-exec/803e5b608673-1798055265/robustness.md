<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 337
     Window start: 803e5b6086738de664e460b57f3e771ad9f46f87   Run key: 803e5b608673-1798055265
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; the sentence says which `error` capture can still be corrected, and so does the test's comment (Correct)

I reviewed the task 337 implementation-exec changeset against the robustness focus. No prior-round report was supplied (first round). I read the changed modules and their callers in the working tree: `SecurityReview.pm`, `ReviewCapture.pm`, the SubagentStop hook, `security-review-classify`, `review-report-preserve`, and the header code in `ReportPreserve.pm`. I judged this from the source and the test text; this is not a test run.

What I checked and found sound:

- **The one reading (`_read_verdict`).** Openers are counted over every line before any block is parsed. An unclosed, malformed or cut-off own block therefore cannot hide a second one. The remaining cases (no block, not closed, no single valid state, trailing text) each return a fault, and every caller treats a fault as `error`. Undefined and empty input are handled. All callers take the result in list context, and the scalar-context trap is documented.
- **The capture gate.** A stored report with an opener is never replaced, whatever it reads as. A zero-byte or undecodable stored report holds no opener, so it cannot jam the slot. The stale-report, provenance and move-aside branches still run first and are unchanged. The bound of two writes per reviewer per round still holds.
- **The stop hook.** It asks for a correction only when the gate could accept one, acknowledges a real verdict (the reviewer's own `error` included), and otherwise lets the stop through. The body is still inside `eval`, so it still fails open. Removing the classifier subprocess removes a failure path (an unreachable or failing child) and loses no used behaviour.
- **`classify_dir` and the preserved copy.** Undecodable reports, faulted reports and a reviewer's own `error` are told apart. The warnings use fixed words, so report text cannot reach stderr through them. A preserved copy can still only be raised to `error`, never lowered. The author-response hint appears only when there is more than one block.
- **Header compatibility.** `preserved_state` matches only the leading `State: error` token, so copies written with the old wording still read correctly.
- **Known limit.** A reviewer that writes no recognisable opener and ends on a quoted block is still misread. The requirements state this and it fails no worse than before, so I do not raise it.

## Findings

1. **A shipped document still says every `error` capture can be replaced**

   `.cwf/docs/skills/security-review.md`, line 1148, in the section "A `findings` report is preserved at hand-back", says that an `error` capture is not placed at hand-back because it "stays upgradeable". The changeset edits the paragraph directly below it (diff hunk `@@ -1154,9 +1148,10 @@`) but leaves this sentence.

   After this change it is true only of an `error` report that holds no opener. One that reads `error` because of two blocks, trailing text, an unclosed block or the reviewer's own `state: error` is kept, and `CWF::ReviewCapture` refuses any later message. The same document says so correctly in its "Capture is monotonic" paragraph, so it now contradicts itself about a failure path. Someone recovering a round could wait for a corrected report that will always be refused, when only a new round or the owner's waiver clears it.

   This also misses AC5, which says no shipped document may contradict the rule on when a stored report is replaced. The search terms in d- Step 5 include "not an upgrade" but not "upgradeable", which is probably why it was missed.

   Suggested fix: say that an `error` capture is not placed at hand-back because one with no verdict block can still be corrected, and that this step preserves it. The recorded hash needs refreshing in the same commit. The comment above the matching test in `t/pretooluse-changeset-review-capture.t` (line 669) has the same wording.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the security-review document still says every error capture can be replaced by a later report, but capture now refuses that once the stored report holds a verdict block; the code's own error handling is sound
```
