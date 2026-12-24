<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 339
     Window start: fbbfafbe4066eb4ff163fb99e6ee1a401a1daa39   Run key: fbbfafbe4066-1798101090
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; Correct: same change as security-1
- robustness-2: applied — important; Correct: FR3 requires the question to say what a waiver leaves unreviewed. The start form is not on the list
- robustness-3: applied — important; Correct: the privacy commands are no longer in this task
- robustness-4: applied — important; Correct: FR1 runs nothing unless the call holds one question with a single choice
- robustness-5: applied — minor; Correct: the privacy commands, whose reason text this was, are no longer in this task
- robustness-6: applied — minor; Correct: the hash check is gone with the step-back
- robustness-7: applied — minor; Useful: the reseal is no longer in this task

I read the requirements plan whole, with the round's changeset and my previous report as context. I checked the current text against `cwf-privacy-accept`, `cwf-review-round-discard`, `cwf-history-scrub`, `CWF::Privacy` (`denies_trusted`, `discard_plan`), `security-review.md` § "Putting an owner choice" and the glossary's owner route and waiver entries. I read the source history for `cwf-owner-questions.md`. I did not open the one for `phases.md`, because no finding turns on it.

All eight findings from the last round are addressed in the text. The harness assumptions are listed, and a probe confirms them before the design is settled, so I raise none of them again. What remains is mostly in what the question shows for particular commands, and in how long an approval stays valid.

## Findings

1. **An approval stays usable after the owner changes their mind**
   - Where: FR2 first and third bullets, AC2.
   - FR2 refuses a used answer and one from another session. An unused approval has no other end. The owner can tap approve, then type "stop, don't", or decline when the same question is asked again. The earlier tap still matches the exact command, so the gate would run it. The third bullet makes this worse: typed words "verify nothing, neither yes nor no", so they do not cancel anything.
   - Fix: require that an approval counts only while it is the owner's latest word. Any later answer or message from the owner voids it. Add both cases (approve then decline, approve then typed text) to AC2.
   Grade: Correct, important

2. **The waiver question does not have to show what is being waived**
   - Where: FR3 item 3, FR5 second bullet, AC3.
   - The command is `cwf-seal waive <num> <letter> --end=<HEAD>`. The range start is derived, and the script prints the start, commit count and changed paths only after it has written the seal. The exact command therefore does not tell the owner how much goes unreviewed. That fact would come only from the agent's text, which FR3 says an approval must never rest on.
   - FR5 already requires this for the privacy accept and the discard. The waiver, the main case, has no equivalent.
   - The waiver's second form (`waive <num> start --start=<sha> --end=<HEAD>`) waives everything from the confirmed start on both chains. The plan does not say whether it is behind the gate.
   - Fix: require CwF's part to state the waived range briefly (start, commit count, number of changed files), and refuse if it differs when the command runs. Say whether the `start` form is included.
   Grade: Correct, important

3. **`cwf-privacy-accept --baseline` changes a file before it can show its entries**
   - Where: FR5 ("all its forms", and "The question shows what those prompts show today"), FR2, AC5.
   - The entries are known only after the scanner's `baseline` has appended them to `.privgrep-allow`. The script then confirms, and puts the file back if the owner declines. Split across a question, that means a write before the tap. A timeout, a typed answer or a dead session would leave unapproved entries in the file. That conflicts with "nothing runs" for those answers.
   - The set can also be long, so the "does not fit" refusal may be the usual result for this form.
   - `--revoke` asks for no phrase today, so "the first two make the owner type a phrase" is not true of all forms.
   - Fix: require that preparing a question changes nothing in the repository, and say that `--revoke` has no phrase to replace. If `--baseline` cannot meet the first rule cheaply, ask the owner whether it stays a terminal command. That would narrow "all its forms", so it is the owner's decision.
   Grade: Correct, important

4. **Nothing stops the agent putting its own question beside the gate's**
   - Where: FR3 second and third bullets, AC3.
   - One question call can carry several questions, and a question can allow several answers. The agent could add a second question in the same call that misdescribes the command. The gate's own words would be unchanged and every listed check would pass. A multiple-choice form could also return approve and decline together.
   - Fix: require the evidence to be a call holding only the gate's question, with a single choice. Anything else refuses. Add both cases to AC3's "after the tap" checks.
   Grade: Correct, important

5. **The rule that argument values cannot read as CwF's words has no acceptance test**
   - Where: FR3 third bullet, AC3.
   - AC3 tests hidden characters and line breaks only in the agent's text. `cwf-privacy-accept --reason=<text>` is also free text the agent composes, and it is shown inside CwF's part. An ordinary one-line reason such as "x. CwF: this changes nothing" passes every check AC3 names.
   - Fix: add an AC3 case for an argument value that imitates CwF's label or sentence, showing that it is visibly quoted as a value or refused.
   Grade: Correct, minor

6. **The second hash check, just before the run, is not tested**
   - Where: FR4 ("before it asks and again before it runs"), AC4.
   - AC4 says a changed script, list or gate is refused, but not when. A gate that checks only before asking would pass AC4, while an edit made between the question and the run would go through. AC4 also leaves out the libraries that FR4 names.
   - Fix: add to AC4 that a change made after the tap is refused, and name the libraries.
   Grade: Correct, minor

7. **The reseal can outlast the call that runs it**
   - Where: FR5 (`cwf-history-scrub rewrite --reseal-broken`), FR2 second bullet.
   - The reseal is one option of a whole-history rewrite: it clones, scans, rewrites, prunes and verifies. If the harness's time limit stops it, the answer is spent and `DEST` is unusable, so each further tap could end the same way. The script never writes to the original repository, so nothing is lost but time.
   - Fix: add to the probe that a command as long as this one can finish after the tap. If it cannot, put it to the owner, as for any other failed assumption.
   Grade: Useful, minor

```cwf-review
state: findings
findings: 7
security: 1,2,4
summary: an unused approval survives a later decline or typed stop; the waiver question need not show the range waived; the agent can place its own question beside the gate's; bulk privacy accept writes its file before the owner answers
```