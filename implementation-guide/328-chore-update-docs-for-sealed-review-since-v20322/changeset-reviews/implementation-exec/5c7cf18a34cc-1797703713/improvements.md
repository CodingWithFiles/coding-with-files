<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 328
     Window start: 5c7cf18a34ccbd891b6478b9aafaffaae9142315   Run key: 5c7cf18a34cc-1797703713
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- improvements-1: applied — minor; both exec skills' Step 9 cut to a gist plus the checkpoint-commit.md link, which owns the set and the v2.1 sentence (Simple)
- step-back: no — both round-2 findings are the same staging sentence from round-1's fix (one copy too many, one class missing); the fix gives it one home; reversal: none

## Improvements review: Task 328, implementation-exec (fix round)

**What I checked.** The window covers the 10 files changed since seal 5c7cf18a. Most of them are prose, plus two test edits.

- **Prior finding improvements-1 (glossary squash commit).** Applied. The entry is now one clause plus the existing link to `security-review.md` § "Where a task's chain starts".
- **Tests.** The `t/cwf-manage-section-refs-guard.t` addition reuses the file's `_write`, `run_validate` and its existing `git add -A` step, which it already uses at lines 67, 105, 165, 211, 244 and 252. The `t/validate-config.t` change splits one `ok` into two `is` checks with clearer messages. It adds no helpers or fixtures.
- **New-task / new-subtask Baseline Commit wording.** The same sentence goes into both skills. Each skill already carried its own copy of this paragraph, so that repetition is not new. The added claim is that `cwf-delete-task` and active-hours still read the line. I grepped `.cwf/docs` and found no doc that already states it, so it copies nothing.
- **Glossary "plan change input" v2.1 note.** One line. No existing doc owns this point.
- **COMMANDS.md `waive … start` row.** It repeats points that INSTALL step 8 and `security-review.md` already make: run only the printed `!` line, and check that the start is the previous task's squash. It also links to the section that owns them. The cell could be cut to the link alone. But that text is a safety warning at the point where the owner uses the command, and cutting it would weaken a control. I am not raising it under this lens.
- **Step 7 in both exec skills.** It restated the f- to j- / `BACKLOG.md` exemption before this change too. The edit only rewords it.

## Findings

1. **Step 9 in both exec skills now copies the staging rule that `checkpoint-commit.md` owns, which it already links to**

   `.claude/skills/cwf-implementation-exec/SKILL.md` and `.claude/skills/cwf-testing-exec/SKILL.md` (Step 9, diff lines 47 and 101) used to say "and any other bookkeeping only". They now spell out the full rule: only the f- to j- phase files and `BACKLOG.md`; anything else is work under review, already sealed; and the "(v2.1 only) A v2.1 task stages its non-wf files" sentence. The same change adds that same rule and the same v2.1 sentence to `.cwf/docs/skills/checkpoint-commit.md` lines 9–12. Step 9 already opens with "See `.cwf/docs/skills/checkpoint-commit.md`". So the changeset creates three copies of one fact, where NFR3 asks for a link with a one-line gist. Any later change to what may be staged, or to the v2.1 rule, then has to be made in three places.

   Fix: in both skills, keep `Stage: <phase file> and other phase-file bookkeeping only; see checkpoint-commit.md` and leave the full rule, including the v2.1 sentence, in `checkpoint-commit.md`. What this loses: the agent reads the full rule one hop later. `checkpoint-commit.md` is read at runtime anyway, and skills are cached for the session, so a runtime-read doc is the better home for the full rule.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: both exec skills' checkpoint step now copies the full staging rule and v2.1 note that checkpoint-commit.md owns and already links to; a short gist plus the link is enough
```