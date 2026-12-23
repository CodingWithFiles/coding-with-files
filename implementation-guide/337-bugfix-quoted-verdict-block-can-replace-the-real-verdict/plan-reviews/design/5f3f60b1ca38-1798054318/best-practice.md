<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 337
     Window start: 5f3f60b1ca3877550c520794c5cf5aeb77d8b76a   Run key: 5f3f60b1ca38-1798054318
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; as improvements-1 (Simple)
- best-practice-2: applied — minor; as robustness-2 (Correct)

I read the design plan, the changeset (including the b- edits), the previous phase's report, and the current code the plan changes: `SecurityReview.pm`, `ReviewCapture.pm`, `ReportPreserve.pm`, the stop hook, `review-report-preserve`, and parts of `security-review.md` and `plan-review.md`. I read those files directly and did not open the supplied source histories.

From the best-practice sources I read:
- **software-design:** interfaces, simplicity, existing-systems, validation, decisions
- **perl:** subroutines
- **claude-code:** hooks-design

I did not open the golang, postgres, product-development or agentic-saas sets, and I took no finding from the requirements set. This design does not turn on them.

**b- edits:** both of last round's best-practice findings are applied. TC-D4b is now named, and no correction is asked for when the answer could not be kept. D2 and D3 match the revised FR1 and AC4.

**What fits the sources:** counting fences before parsing, and one strict rule in every mode, follow `~/analysis/software-design-best-practice/best-practice-analysis/interfaces.md` ("Be Strict at an Interface From the First Release"). Removing `verdict_summary` and the second argument follows `simplicity.md` in the same set.

## Findings

1. **The reason given for keeping `classify_message` is not true of the current code, and the design leaves it with one redundant caller**
   - What the plan does: "Existing code" keeps `classify_message`, the subprocess call. It says its "could not be run" answer "is what lets a stop through when the classifier is broken".
   - What I found: today the stop hook does the opposite. In `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (lines 236-239), an undefined token selects the correction request and blocks. Under D3 a broken classifier would let the stop through only when the message holds a fence. With no fence, the correction is still sent.
   - Why it is redundant: D2 moves the capture gate to an in-process fence test, so the stop hook becomes the only production caller. My search of `.cwf/` found no other. D3 has the hook ask `CWF::SecurityReview` in-process whether there is a fence, then start a subprocess that loads the same module to read the same message. `ReviewCapture.pm` already calls `classify_text` in-process (line 480).
   - Conflicts with: `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`, "The Best Part Is No Part". Also `decisions.md` in the same set, "Record Each Significant Decision With Its Forces and Consequences": a decision rests on assumptions, and this one is wrong.
   - Do: have the stop hook call `classify_text`, and remove `classify_message`, `$CLASSIFIER`, their header and POD text, and their tests in `t/security-review-module.t`. Correct the `security-review.md` sentence that names `CWF::SecurityReview` as a user of the stdin form.
   - What removal loses: the separate "classifier could not be run" answer. The hook's `eval` still allows the stop if the in-process call dies. If you keep the function, correct the stated reason.

   Grade: Simple, minor

2. **"The copy reads as the message does" leaves out the Author Response, which the author writes into the same file**
   - What the plan does: Data Flow step 2 says the copy's header holds no fence, so the copy reads as the message does.
   - What I found: that holds only when the copy is first written. The header ends in a `# Author Response` stub that the author fills in later. `_copy_verdict` in `SecurityReview.pm` (lines 665-688) classifies the whole file, author text included. `lens_detail` in `review-report-preserve` reads only the recorded body.
   - Why it matters: today a block quoted in the Author Response is harmless, because the reviewer's block comes last. Under D1 it makes two fences. If classify or preserve is run again on that round, the lens turns from `findings` to `error`, with a "possible tampering" warning that is false. It fails safe and needs a re-run after the author has written, so it is rare. D5's quoting rule is addressed only to reviewers.
   - Conflicts with: `~/analysis/software-design-best-practice/best-practice-analysis/validation.md`, "Trace the Highest-Priority Scenarios Through the Design Before Building It", and the "Assumptions" item in `decisions.md`.
   - Do: correct the Data Flow sentence, and apply the `> ` rule to Author Responses where authors are told how to write them. Have the copy's warning give the fault's words, so an extra fence is not reported only as tampering. No new parsing is needed.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the subprocess classifier call is kept for a fail-open behaviour the stop hook does not have today, and it becomes redundant beside the in-process reading; and a verdict block quoted in an author's response inside a kept report would now turn that report into an error with a false tampering warning if the round is classified again
```