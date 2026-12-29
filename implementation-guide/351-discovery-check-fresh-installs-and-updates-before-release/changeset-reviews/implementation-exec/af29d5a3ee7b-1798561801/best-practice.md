<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 351
     Window start: af29d5a3ee7b4ac51a166591be39f6e710b7c489   Run key: af29d5a3ee7b-1798561801
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the guide does cover repairing modes after a checkout. The sentence will claim only the merge
- step-back: no — the faults and the answer stand; these correct the hints for later fixes and the reach of F5; reversal: none

Best-practice review of the `implementation-exec` changeset for Task 351, second round.

**Verdict on the two earlier findings: both are met.** The new text answering the second one has one small wrong statement, raised below.

**What I checked**
- **Changeset:** it is empty (0 files in scope, 60 withheld by anchor). As the caller asked, I judged `f-implementation-exec.md` and the five `BACKLOG.md` entries identified in it.
- **Sources read this round:** the three sections the earlier findings cited.
  - `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/process-conventions.md`, "Every Deferral Names a Landing Phase and an Owner"
  - `~/analysis/software-design-best-practice/best-practice-analysis/validation.md`, the whole file
  - `~/analysis/claude-code-best-practice/best-practice-analysis/security-design.md`, "What an Organisation Can Actually Enforce"
- **Not reopened:** the other listed sources, because there is no new changeset content to hold against them. No source I tried to open was unreadable.
- **Evidence:** I compared the new text with the trial output, `INSTALL.md`, `tool-check-rules.md`, the `cwf-init` skill, the release check and `c-` D5 and D6. I ran no trial.

**Earlier finding 1 (agent-scope left out of the record): met**
- **Tables:** both now have an agent-scope row, and the rows match the trial output. The user-global layer is `absent` in `manual-tree` and `manual-copy`, and `ok` in `script-tree`, `script-copy`, `from-328` and `from-307`.
- **Fault F5:** it says whom it affects, that it blocks the release, and how to show it. The Answer at the top names it, so the owner sees it when deciding.
- **"Whom it affects":** the exception for an earlier script install on the same computer is right, because the settings file is in the user's home.
- **Backlog entry:** "A manual install leaves CwF's reviewer agents without their read-only Bash limit" has High priority and Medium security impact.
  - Its cause is right: neither manual method in `INSTALL.md` runs `seed-agent-scope`, and `/cwf-init` runs only `tool-check-seed seed`.
  - Medium fits the glossary's level for a protection that can be passed without anyone noticing.
- **Release claim:** `cwf-release-check` does refuse on any open issue above Low.
- **Late discovery:** Step 7 says openly that the result was measured but first left out.

**Earlier finding 2 (two judgements without a result): met**
- `f-` has a new section that answers both questions, and both answers are "no".
- The main points hold. Upgrade steps 1 to 8 and the migration section do not tell the user to merge the upgrade into an open task's branch. They also do not say that the migration sees only the tasks on the checked-out branch.
- The entry "The upgrade steps end in a failing validate and leave new agent links uncommitted" now has a bullet for both, and that bullet is accurate.

## Findings

1. **The new answer says the guide omits a step that it does give**

   - **Where:** `f-implementation-exec.md`, § "Does the guide tell a user with an open task what to do?", first bullet. It says that repairing modes after each switch "came from the trial's design", and that step 5 says only the "working branch" words.
   - **What the guide says:** `INSTALL.md` lines 242-244, straight after step 8, tell the user to run `fix-security` again after any later checkout that leaves permission violations. `c-` D5 also says this is done "as `INSTALL.md` directs".
   - **Effect:** small. The answer is still "no" because of the merge, and the backlog entry does not repeat the mistake. The record does count one gap in the guide that is not there.
   - **Conflicts with:** `process-conventions.md`, "Every Deferral Names a Landing Phase and an Owner; Unverified Is PENDING, Not PASS" (record a result only on its evidence).
   - **Fix:** say that only the merge came from the trial's design, and that the guide does cover repairing modes after a checkout.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: both earlier findings are met (the missing reviewer Bash limit after manual installs, and the guide's silence on open tasks on another branch, are now recorded with backlog entries); the new text wrongly says the install guide omits repairing file modes after a branch switch
```