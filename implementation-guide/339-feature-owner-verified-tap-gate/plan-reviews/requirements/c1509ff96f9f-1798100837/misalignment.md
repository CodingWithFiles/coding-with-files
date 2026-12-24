<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 339
     Window start: c1509ff96f9fd6672a5eb52b13a5a94ae8c6ea71   Run key: c1509ff96f9f-1798100837
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; Correct: same change as security-1
- misalignment-2: applied — important; Correct: same change as security-2
- misalignment-3: applied — minor; Correct: same change as robustness-3
- misalignment-4: applied — minor; Simple: FR1 links the glossary term, and the constraints name the two texts that change

I checked the plan against the alignment set, the glossary, the `requirements.md` conventions, the backlog entry it implements, and the code of the owner-only commands it names. The alignment set was degraded: 1 defect, `central-template-pool`, `applies-when` truncated. That entry does not bear on this plan.

These parts are aligned:
- The Dropped lines follow `requirements.md`, and the standing-requirements block is in place.
- The narrowing to CwF scripts is recorded as the owner's.
- Verifying a tap from the transcript is an existing carve-out in the glossary, so FR2 does not contradict its general rejection of transcript parsing for gates.
- For the design: `CWF::IO::is_answered` already detects timeouts and empty answers. `CWF::TaskState` still holds a `path dialog session <id> call <id>` line grammar. Both are candidates for reuse.

## Findings

1. **FR5 conflicts with the constraint that the commands do not change**
   - Where: FR5, its cost line ("three list entries, their sentences and tests"), FR4/AC4 ("by a list entry alone"), and the Constraints line "What the owner-only commands do does not change".
   - What is wrong: two of the three commands have their own terminal gate. `cwf-privacy-accept` (`confirm()`, lines 204-212, for its `--id` and `--baseline` forms) and `cwf-review-round-discard` (lines 58-62) refuse when stdin is not a terminal. They then require a typed phrase through `CWF::IO::confirm_typed`. Run from the gate after a tap, both refuse, so AC5 cannot pass with list entries alone. A typed phrase would also break FR1's "types nothing".
   - The same prompts show the owner facts computed at run time: the scanner's findings in the round, or the baseline entries that will be recorded. A fixed sentence per command would lose those.
   - What to do: state that the tap replaces the typed confirmation for these commands. Reword the constraint to "their effect does not change; how the owner confirms may". Correct FR5's cost. Say whether part 3 of the question must carry what the prompt shows today. If the owner finds that cost too high for commands that come up rarely, FR5 is the owner's to reconsider.
   Grade: Correct, important

2. **"Still denied to the agent" assumes a deny that two of the commands do not have**
   - Where: FR2 ("The agent still cannot run the command directly") and AC5 ("is still denied to the agent without one").
   - What is wrong: `CWF::ToolCheck::Plugin::TrustFiles` denies `cwf-seal waive` and `--reseal-broken` by name. It has no rule for `cwf-privacy-accept` or `cwf-review-round-discard`, and I found neither in `.claude/settings.json`. Their only barriers are the lack of a grant and the terminal check, which the source calls "friction, not a control". Once finding 1 relaxes that check for the gate, a direct call by the agent has nothing equivalent stopping it.
   - What to do: require that every command behind the gate has a `TrustFiles` deny on its direct form. The backlog entry's agreed shape already says this: the bare command is denied by the hook and the gate form is allowed. Reword "still" and add the two deny rules to FR5's cost.
   Grade: Correct, important

3. **FR5 says "the other commands that only the owner may run" but lists only three**
   - Where: FR5, and AC5 ("the three other commands").
   - What is wrong: CwF has more owner-only commands. `cwf-manage approve-phase-set` and `cwf-manage update-phase-baseline` are marked "Owner only, in a terminal" in `COMMANDS.md` lines 108-109, and `.claude/settings.json` denies both. `cwf-privacy-accept` also has `--baseline` and `--revoke` forms. A reader would take the three as the complete set, and a-'s milestone 3 asks for a reason for each exception.
   - What to do: say "three more of the owner-only commands", then name the exact forms covered. Add one line saying the two `cwf-manage` commands (and any uncovered form) stay in the terminal, and why. Widening to include them is the owner's choice.
   Grade: Correct, minor

4. **The plan does not use the glossary's term "owner route", whose definition this task changes**
   - Where: throughout ("owner-only command", "the owner's own command").
   - What is wrong: `.cwf/docs/glossary.md` defines "owner route" as a command only the owner runs, from their own terminal, which skills name only as a printed `!` line. The gate makes that definition untrue.
   - What to do: link the term once at FR1, and note that its definition and `security-review.md` § "Putting an owner choice" change with this task.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
security: 2
summary: privacy-accept and round-discard require a terminal and a typed phrase and have no hook deny, so putting them behind the tap gate needs code changes and new deny rules, not just list entries; other owner-only commands are left out without a reason
```
