<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 312.3
     Window start: d7bf5053c5cf81a11f7b39d4b42fed6125e2aedb   Run key: d7bf5053c5cf-1795537832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — objective naming is enforced for declined (FR2) and a convention for other values; NFR2 gains an AC (Correct).
- best-practice-2: applied — two legacy fixtures, each with its route (Correct).

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/b-requirements-plan.md` (requirements, round 2).

**What I read.** Everything under `/home/matt/analysis/requirements-best-practice/best-practice-analysis/`, plus `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-requirements.md` and `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md`. I listed the golang, postgres and perl directories but did not apply them, because this plan specifies no code in those languages. The changeset holds only the diff of the plan file, so there is no code to check.

**Last round's findings.** I checked all three against the current file:
- The baseline is now in AC9: 73 findings, all `applied`. I counted the round directories under 303.3's `plan-reviews/implementation/` and there are 8, so the round count in the plan is correct.
- The closure rule is now its own requirement, FR3, and its AC lists exactly the flag sets it covers.
- The ambiguous open decision has been removed.

**Facts the plan relies on** (`domain-properties.md` § "Check Each Domain Property Against the World Before Relying on It"):
- FR5's three kinds of security finding match `is_security_finding` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:3878`.
- FR6's claim that the v2.1 `applied | declined` verb has the same meaning matches `/home/matt/repo/coding-with-files/.cwf/docs/skills/plan-review.md:838-850`.
- "Raise-only" is an existing property of `--security`, so FR5's AC is a regression check, not a new requirement.

Everything else is free of named solutions, singular and measurable. The "Today" paragraph is correctly written as a statement of fact rather than a requirement.

## Findings

1. **Three requirements have no acceptance criterion**
   - **What the plan does:**
     - FR1 requires each Author Response line to name the objective its resolution serves or trades. FR1's AC tests only that the questions have one copy and are cited from the named places. AC9 checks objective naming only for the 303.3 replay.
     - NFR2's two bullets have no AC: a refusal names the missing piece and the line to write, and the weighing step adds no tool call. AC10 and AC11 cover only NFR4 and NFR5.
   - **Source:** `/home/matt/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md` § "Check Each Requirement Against Five Criteria" (Verifiable: you can state its acceptance criterion). Also § "Split Compound Requirements": FR1 bundles the home, the per-line objective and the citations.
   - **What to do:** either give the objective-naming rule its own requirement and AC, or state that it is held by convention, as FR2 does for declining important findings. Add an NFR2 AC: each new refusal fixture asserts that its message names the missing line.

2. **FR6's legacy-fixture AC can be read as one fixture or two**
   - **What the plan does:** it says "one legacy fixture holding `dropped`, including one on a security finding".
   - **Source:** `quality-criteria.md` (Unambiguous: two careful readers reach one interpretation).
   - **What to do:** say whether it is one fixture with both a minor and a security `dropped`, or two fixtures, and the route each must give.

```cwf-review
state: findings
findings: 2
summary: the per-finding objective naming and both usability requirements have no acceptance criterion, and the legacy-dropped fixture criterion can be read as one fixture or two
```