<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 297
     Plan revision: 33d0c680bc48323f27648a10e6c7ae155381ceb1   Run key: 33d0c680bc48-1791185636
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 AC8 test asserts opposite: applied — FR1 AC: inverted and kept; compose fixtures named in FR2 AC.
- 2 FR3 source/identifier: applied — enumerate manifest `.claude/agents/` entries, compare frontmatter `name:`.
- 3 measured agent_type rendering: applied as evidence, not a new AC — NFR4 cites review-capture's exact lookup on the same value working in production; prefix match stated case-sensitive.
- 4 upgrade loses bound silently: applied — CHANGELOG security-posture entry (FR5); `--check` decision recorded with rationale.
- 5 FR5 AC unverifiable: applied — named grep at g-, code comments and test prose included (now FR4).

Robustness review: requirements plan, Task 297. I read the plan, `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` (`is_subagent_call`, `verdict` gate order), the `CWF::Common` reviewer roster, the `agents` section of `.cwf/security/script-hashes.json`, and the tests that supply `agent_type`. I did not open the two supplied source-history artefacts. None of the findings below depends on them.

The scope is sound: narrow only, main-agent handling unchanged, gate position 1 kept, and the fail direction is stated. Five gaps need fixing.

1. **FR2's "unmodified" AC is wrong for one existing test.** `t/agent-scope-lint.t:634`, subtest "AC8: every subagent is bounded", asserts that `general-purpose`, `Explore` and `Plan` are **denied**. That test has to be inverted, not just given a different agent type. Fix: in FR2/AC2, carve it out and say it becomes FR1's test, inverted and kept, not deleted. Otherwise an implementer can satisfy FR2 by dropping it and lose FR1's regression guard. The compose fixtures that hard-code `general-purpose` to reach the plugin (`t/pretooluse-bash-tool-check-compose.t:82`, `t/tool-check-compose.t:216/233/268`) are covered by the type-swap wording. Name them, so the swap is done and they don't silently start testing abstain.

2. **FR3 doesn't say what to enumerate or which identifier to compare.** The harness keys `agent_type` on the agent's `name:` frontmatter, not its filename. The shipped set has an authoritative list: the `agents` section of `script-hashes.json`. A directory glob of `.claude/agents/` would also pick up an adopter's own agents. Fix: the FR3 AC should enumerate from the manifest's `agents` entries, read each file's frontmatter `name`, and assert that exact string is in scope. That makes NFR4's "a CwF agent must not fall out of scope because a name differs" testable. As written it has no AC.

3. **NFR4 has no AC for how the harness actually renders a CwF agent's type.** `is_subagent_call` only accepts a type matching `\A[A-Za-z0-9_-]+\z`. If the harness ever supplies a namespaced or decorated type (e.g. a `plugin:agent` form, or different case), a CwF reviewer reads as main agent and abstains. That is exactly the out-of-scope fall NFR4 forbids, and it happens silently. Fix: add an AC that the in-scope check runs against a measured `agent_type` value for a real CwF subagent, as Task 241 measured field presence. Also say whether matching is case-sensitive.

4. **Upgrades silently drop protection for adopters who relied on it.** NFR2 ("adopter needs to do nothing") reads only as a benefit. Anyone who armed agent-scope from a trusted layer specifically to bound `general-purpose`/`Explore` loses that bound on upgrade, with no signal. Fix: FR6 should require the CHANGELOG entry to call this out as a security-relevant behaviour change and say what they lose. It should also either settle the open `--check` question so the narrowed scope shows at runtime, or record why docs alone are enough.

5. **FR5's AC has no stated check.** "No shipped file asserts that every subagent … is bounded" needs a stated way to verify it: a named grep pattern set, or a test. Include the code comments that currently say so: the `verdict()` DD7 block and the `is_subagent_call` doc comment in `AgentScope.pm`, and the test prose at `t/agent-scope-lint.t:636-638`. Otherwise AC4 rests on a manual reading.

```cwf-review
state: findings
summary: one existing test asserts the opposite of the fix; the shipped-agent check has no named source or identifier; upgraders silently lose the bound
```