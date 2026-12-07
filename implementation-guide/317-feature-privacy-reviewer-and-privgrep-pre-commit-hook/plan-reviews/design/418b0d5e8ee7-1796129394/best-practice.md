<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 317
     Window start: 418b0d5e8ee73e50687a473d35b0f91c23e5da32   Run key: 418b0d5e8ee7-1796129394
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — C6 now records that a user-level Read deny can stop the read, recommended in the shipped docs; a private answer appends through a prompted Bash command (Correct)

Best-practice review: design plan, Task 317, round 2 on this file.

Plan reviewed: ./implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/c-design-plan.md

**Sources read** (from <scratch>/task-317/best-practice-context-plan.out):
- software-design: interfaces.md, decisions.md, simplicity.md, design-for-change.md
- claude-code: security-design.md, configuration-design.md, hooks-design.md

All of them opened. I did not review against Go, Postgres or agentic-SaaS, because the design has none of those. I did not use requirements or product-development, because they cover the b- phase. I did not use Perl style, because its rules are about code, not design.

**Out-of-repo reference.** I read ~/.claude/skills/privacy-redaction/SKILL.md (read-only). It has no `--json`, `files` or `redact` mode, and it has `--config DIR`, `baseline`, `.privgrep-allow` and `.privgrep-ignore`. The plan's description of privgrep and of what it changes in C9 matches the file.

**Changeset.** It holds only c-design-plan.md, so there was no code to check.

**Last round's findings are all applied in the current file:**
- **bp-1:** The scanner contract now says the user's privgrep does not implement it and that an `external` scanner must. The Settings example uses an absolute path to a scanner that implements the contract. A contract test is in e-, and C9 records the drift.
- **bp-2:** `--require-scanner` is gone. C4 relies on `privacy.required`.
- **bp-3:** C9 settles the configuration directory: it is privgrep's, and `--config` overrides it.
- **bp-4:** The rewrite writes objects with `git hash-object -w` and `git mktree`. Technology Stack records why fast-import was rejected.

The requirements-phase finding (FR3e's stop condition) is still carried: C2 step 3 names a term in a preserved report.

**What is consistent:**
- D-O5 and D-O6 match the team-guardrail model (configuration-design.md) and the deny-on-persistence rule (security-design.md, "Deny Rules Protect What Allow Rules Cannot Enumerate").
- The versioned contract, with "unknown version is broken", is strict at the interface (interfaces.md).
- The contract test is a test across the boundary (interfaces.md).

## Findings

1. **C6's "Known limit" says reads of the term list cannot be stopped, but the cited source names controls that can**
   - **What the plan says:** "tool grants cannot stop a Read of a user-level file; the lens is simply never told where the term list is."
   - **What is true:** Agent tool grants cannot stop such a read, but permission deny rules can, and they apply to subagents. A `Read(...)` deny on the term-list directory could go in the user's untracked settings, so the repository never names the path. security-design.md also names `permissions.blockReadsOutsideWorkingDirectories`, described there as a young control.
   - **Why it matters:** security-design.md, "Deny Rules Protect What Allow Rules Cannot Enumerate", says "Reads deserve the same treatment as writes, because exfiltration needs only a read". "What an Organisation Can Actually Enforce" says to separate enforced controls from conventions. As written, the limit presents something as impossible when it is a choice.
   - **Likely reason for the choice:** C3's *private* answer has the session write the term list. An Edit needs a prior Read, so a Read deny would block that route unless the append goes through a Bash command, which prompts.
   - **Fix:**
     - Either adopt a user-layer Read deny and send the *private* answer through a Bash append, which prompts,
     - or reword the Known limit so it records that a read-deny control exists and why it was not adopted.

   Grade: Correct, minor

Not raised: D-O6 says the new protection is "the same protection `.claude/settings.local.json` already has". The tracked ./.claude/settings.json has no sandbox section and no deny rule for that file. The protection may be built into Claude Code, but I could not confirm that from the files I read. Misalignment may want to check it.

```cwf-review
state: findings
findings: 1
summary: last round's four findings are applied; the privacy lens's stated limit that nothing can stop it reading the private term list overlooks permission read-deny rules, so a choice is presented as an impossibility
```