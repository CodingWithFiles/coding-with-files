<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 337
     Window start: 638d2647bbf01ca27972b67f91d954408dfcc88f   Run key: 638d2647bbf0-1798054080
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; as robustness-1 (Correct)
- best-practice-2: applied — minor; as robustness-2 (Efficient)

I read the plan, the changeset and the prior round's report. I also read the parser, the capture gate, the stop hook, and the tests that assert on verdict blocks. All nine best-practice directories are in the source list. I read only the files that bear on this plan: four from the requirements set and the interfaces file from the software-design set. I listed the Perl set but did not open its files, and I did not open the claude-code, golang, postgres, product-development or agentic-saas sets. A requirements plan for a parser rule does not turn on them.

The three findings from last round are applied:
- The verdict fence is now defined by the line alone.
- The count of old reports is 15 and names Task 283.2.
- `verdict_summary` is to be removed. A fresh search outside `implementation-guide/` finds it only in its own module.

The claim that no single reviewer's report holds two blocks also holds for fences. A search of the preserved reports for two opener lines finds only three files, all hand-merged, in Task 306.

The strict rule and AC3's agreement test fit `~/analysis/software-design-best-practice/best-practice-analysis/interfaces.md` ("Be Strict at an Interface From the First Release", "Test Agreement Across the Boundary"). I did not recount the 4,285 or the 70 preserved reports.

## Findings

1. **The list of existing tests that change omits the one that asserts the rule being reversed**
   - What the plan does: AC7 says TC-C4 and TC-C12b "are the only existing expectations that change". Trade-offs names the same two.
   - What I found: TC-D4b in `./t/security-review-classify.t` (lines 329-348) saves a report with an `error` block and then a `findings` block. It asserts `security: findings`, described as "file mode takes the last valid block". Under FR1 that report has two verdict fences and must read `error`, so this expectation has to change. It is the direct test of the Task 243 decision that Trade-offs reopens.
   - Why it matters: the statement is false as written. AC7 still passes through its "or f- gives the reason for any other" clause, but the central test would then be handled as an unplanned exception.
   - Conflicts with: `~/analysis/requirements-best-practice/best-practice-analysis/domain-properties.md`, "Check Each Domain Property Against the World Before Relying on It".
   - Do: add TC-D4b to AC7, and to Trade-offs beside the Task 243 paragraph. Its file-mode half changes to `error`; its stdin half stays.

   Grade: Correct, minor

2. **Nothing says what happens to the automatic correction request when its answer can no longer be accepted**
   - What the plan does: FR1 lets a later message replace a stored report only when the stored one has no verdict fence. Constraints keeps "asking a reviewer again" for that case and is silent on the other.
   - What I found: for changeset reviews, `./.cwf/scripts/hooks/subagentstop-changeset-review-capture` (lines 229-244) sends the correction request for any newly captured report that reads `error`. That includes one with two fences, or one malformed fence. The request says to "Re-run the review". Under FR1 the reviewer would redo the whole review and the capture gate would then refuse the result.
   - Why it matters: an implementation could meet FR1 and AC4 and still spend a full review whose output is always discarded. FR3 may cover the wording of the request, but no criterion covers whether it is sent.
   - Conflicts with: `~/analysis/requirements-best-practice/best-practice-analysis/precision.md`, "Constrain to the Cusp": nothing you would reject should satisfy the requirement.
   - Do: state in FR1 or Constraints that a reviewer is asked again only when its answer could replace the stored report. Extend AC4 to check that no correction request is sent after a report that holds a verdict fence.

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 2
summary: the plan's list of existing tests that change leaves out the test asserting that the last block wins in a saved report, and nothing stops the stop hook asking a reviewer to redo a review whose corrected answer the new replacement rule would always refuse
```