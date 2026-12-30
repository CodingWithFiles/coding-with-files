<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 354
     Window start: 54339f8e391142969c70422145e703d21453f2fa   Run key: 54339f8e3911-1798627255
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — important; as security-1
- best-practice-2: applied — minor; as misalignment-2, with a live assertion for the new line
- best-practice-3: applied — minor; as improvements-1

# Best-practice review: Task 354 design plan

**Checked.** I read the whole plan, the changeset, `b-requirements-plan.md`, `INSTALL.md`, matching lines of the `cwf-init` skill, and the relevant parts of `.cwf/scripts/cwf-manage` and `t/cwf-manage-fix-security.t`. I did not open the two source-history artefacts; no conclusion rests on them.

**Source coverage.**
- I enumerated all nine best-practice sources, and every file I opened was readable.
- I read in full the documents that bear on this plan:
  - software-design: `simplicity`, `decisions`, `existing-systems`, `validation`, `interfaces`, `traceability`, `design-for-change`, `abstraction`
  - agentic-saas: `documentation-conventions`, `pitfalls`, `testing-conventions`, `process-conventions`
  - claude-code: `skill-smells`, `prompt-engineering-design`, `security-design`, `workflow-patterns-design`
  - perl: `testing-debugging`
- I judged the golang and postgres sets not applicable from their file lists (no Go or database work here).
- I did not open the requirements and product-development sets, or the other files in the sets above.

**Consistent with the sources.**
- No new helper, option or setting (`simplicity.md`, "The Best Part Is No Part").
- Decisions record alternatives and trade-offs (`decisions.md`).
- D2 tells the agent which command lines are expected to fail (`pitfalls.md`, harness assumptions).
- D10's open question has a landing phase and a stated fallback (`process-conventions.md`, "Every Deferral Names a Landing Phase").
- D8's figure fits my grep of the scripts under `.cwf`: `--path-format` and `--diff-merges=separate` are used, and `--no-lazy-fetch` is passed only for a partial clone. I did not check git's release notes; AC6 assigns that to g-.

## Findings

1. **No decision covers saving a left-out moved hook across an update and its undo**

   FR2's third sub-item in `b-requirements-plan.md` requires two things:
   - a moved hook that stays out of git is exempt from step 2's "commit or stash `.githooks/`" advice;
   - the uncommitted undo names that hook among the parts to save and put back. AC3 tests that it is in place afterwards.

   The plan lists step 2 and both undo sections as changing, but no decision says what changes for this. D3 covers staging only, D4 covers links only, and data-flow item 3 goes from "directories restored" to "links made again" with no save or put-back.

   D3 makes this case routine. The hook is now untracked by design, and the undo's fixed `git clean -fd … .githooks` line deletes untracked files there. The `<hook>.cwf-moved` copy in `.git/hooks/` normally survives, but git never runs it. The guide's current save instruction uses `git status --short -- .githooks`, which can show an untracked directory as one collapsed line, so the hook itself may not be named.

   Sources: `~/analysis/software-design-best-practice/best-practice-analysis/traceability.md` ("a high-priority scenario with no decision below it is an open risk") and `validation.md` in the same directory (expect gaps more than mistakes; trace scenarios through the design).

   Do: extend D3, or add a decision, giving the step 2 wording and the undo's save and put-back steps. Reuse D3's `git status --short -uall` listing so each hook is named. Add save and put-back to data-flow item 3. The four fixed restore lines need no change.

   Grade: Correct, important

2. **D9 says no test reads the old ending, but one assertion is about it and D9 makes it unable to fail**

   `t/cwf-manage-fix-security.t` line 381 asserts that `fix-security --dry-run` output does not contain `validate: OK`. The only `fix-security` line that prints that text is the live closing line D9 rewords. After the change the test still passes, but it no longer guards against the dry run claiming the live success ending.

   Sources: `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/testing-conventions.md` ("Watch Every New Guard Fail Against Broken Code", which singles out negative assertions) and `process-conventions.md` in the same directory ("Verify Before Asserting").

   Do: correct D9's trade-off line. Name the test file under "Existing code", point that assertion at the new ending, and add a live-run assertion for the new closing line (AC7).

   Grade: Correct, minor

3. **D4 asks for Method 1's loops and also for a skip those loops do not have**

   D4 reuses "the loops that Method 1 uses" and says each loop skips a directory the restored release does not have. The Constraints section says the loops keep Method 1's form. Method 1's loops have no such guard. With no match, Bash runs the body once on the literal pattern and creates a dangling link named `cwf-*.md`; zsh stops with an error, as the plan itself notes. As written, the two statements cannot both hold, and the choice falls to whoever writes the block.

   Sources: `~/analysis/software-design-best-practice/best-practice-analysis/decisions.md` ("Settle Open Design Issues Before Coding Them") and `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/documentation-conventions.md` (a wrong sentence in an instruction document is executed, not just misread).

   Do: state the guard in D4, for example a directory test before each loop, and amend the constraint to say the undo's loops differ from Method 1's in that one respect. Have the test plan run the undo to a release that lacks one of the directories.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: no decision covers saving and restoring a user's untracked moved git hook, which the upgrade-undo clean step deletes; also a dry-run test left unable to fail, and link-rebuild loops lacking the promised missing-directory guard
```