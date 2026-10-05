<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 297
     Review anchor: ceca9002d645c67226bc404126dc3065a687daa1   Run key: ceca9002d645-1791187737
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**What I reviewed.** I read the changeset and the source list. The listed sources are claude-code (best-practice-analysis/ and explainers/), golang, postgres and perl. I listed the files in all five directories, and every one was readable. The diff contains no Go or SQL, so the golang and postgres sources do not apply and I assessed nothing against them.

The sources I applied:
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/regular-expressions.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/io.md`
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/builtin-functions.md`, § Globbing
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-design.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/security-requirements.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/hooks-design.md`

For the rest of the claude-code directories I searched for subagent, `agent_type` and Agent/Task tool guidance and found nothing beyond the files above.

**What is consistent with the sources:**
- **The scope regex** in `AgentScope.pm` is `\Acwf-[A-Za-z0-9_-]+\z` with `/a`. This follows regular-expressions.md:
  - #149/#150: it anchors with `\A`/`\z`, so a trailing newline cannot slip through.
  - The ASCII-intent note under #157: it uses an explicit character class, which is correct here because ASCII is meant.
  - It matches the shape of the existing `valid_rule_id` regex.
- **The inverted AC8 test** covers boundary and pathological identities, as testing-debugging.md #232/#233 asks: `cwf-`, `"cwf-x\n"`, an embedded space, uppercase `CWF-`, `plugin:cwf-x`. It also includes a `cwf-*` deny under the same state and command, so each abstain is shown to come from gate 1. That answers the earlier implementation-plan finding about missing edge cases.
- **`$1` is only read after a successful match** (regular-expressions.md #161).
- **The dispatch scan uses negated character classes** (#159).
- **`glob` is called by name, in list context** (builtin-functions.md #109).
- **The narrowed scope is documented honestly.** `tool-check-rules.md` § Safety posture says which agents are no longer bounded and which controls remain for them. It also states that the bound holds only while no `cwf-*` agent can dispatch another agent, and points to the test that checks this. That matches security-design.md § "What an Organisation Can Actually Enforce": a convention must not be presented as a control. It also matches security-requirements.md's description of the instruction boundary.
- **The note that forging a `cwf-` name gains nothing** is consistent with security-design.md: `.claude/agents` is repo-authored, and a forged name only moves its caller into the bound.

**Finding (low severity, advisory):**

1. In `t/agent-scope-lint.t`, the `@SHIPPED_AGENTS` front-matter parse uses `/^name:\s*(\S+)\s*$/m` and `/^tools:\s*(.+?)\s*$/m`. regular-expressions.md #158 warns that `\s` also matches newlines. So if a `name:` or `tools:` line is empty, the capture is taken from the next line.
   - Effect: the `has name:` / `has tools:` assertions pass when they should fail, and a later assertion fails with a misleading message instead (for example, `not allowlisted: model: sonnet`).
   - The YAML list form of `tools:` likewise fails as "not allowlisted" rather than being reported as an unsupported format.
   - The test still goes red in every such case, so this is not a silent pass. Only the failure message is misleading.
   - Fix: use `[ \t]*` (or `\h*`) after the colon.

**Observation, not counted as a finding.** The new manifest read opens the file `:raw` and then calls `JSON::PP->new->decode`, which expects characters rather than UTF-8 bytes. io.md asks text I/O to declare an encoding. This copies the existing read at line 924 of the same file, and script-hashes.json is ASCII, so the mismatch is latent only.

```cwf-review
state: findings
summary: test front-matter parse lets \s* cross newlines, so an empty name: or tools: line is read from the next line and fails under a misleading assertion rather than the intended one
```