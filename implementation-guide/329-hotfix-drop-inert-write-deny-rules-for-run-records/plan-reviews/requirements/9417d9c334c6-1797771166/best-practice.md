<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 329
     Window start: 9417d9c334c609201a3833ff17cb68f6d0e4a93e   Run key: 9417d9c334c6-1797771166
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; Assumptions entry states the fact and its evidence; AC5 now tests the outcome, not only the denies' presence (Correct)

The best-practice review of `./implementation-guide/329-hotfix-drop-inert-write-deny-rules-for-run-records/b-requirements-plan.md` found one minor finding. The plan is otherwise consistent with the sources.

**Sources read in full:**
- Requirements: `quality-criteria.md`, `precision.md`, `requirements-versus-design.md` and `domain-properties.md` in `~/analysis/requirements-best-practice/best-practice-analysis/`.
- Claude Code: `configuration-requirements.md`, `security-requirements.md` and `security-design.md` in `~/analysis/claude-code-best-practice/best-practice-analysis/`.

**Sources not read:** the golang, postgres, agentic-saas, perl and product-development directories, and the Claude Code explainers. None was unreadable. I judged them not to apply to the requirements for a settings-generator change: there is no Go, no database and no product scope here, and Perl practice belongs to the implementation phase. I also searched the plan-source history for `.claude/settings.json`. It confirms the six `Write(...)` entries were added in one change.

**What the plan gets right against the sources:**
- **Verifiable:** every requirement from FR1 to FR5 has a matching AC.
- **Singular:** each requirement states one concern.
- **Cusp:** FR2 and FR3 state outcomes (retired entries removed, user denies kept in order, second run idempotent) without naming a mechanism. NFR3's "one place lists..." is close to design, but it records an existing project constraint (ownership by shape) rather than choosing a solution.
- **Trade-off:** the Trade-offs section says which objective is traded against which, and by roughly how much.
- **Prompt fatigue:** the story's goal, warnings worth reading, matches `security-requirements.md` § "When Restriction Costs More Than It Saves".

## Findings

1. **The protection claim rests on an unstated, unchecked fact about Claude Code**
   The Trade-offs section says "Correct is not traded", and NFR4 says run records "stay unwritable by the file tools". Both depend on a fact about Claude Code rather than a wanted change: that an `Edit(<path>)` deny also blocks the Write tool on that path. The b- file never states this. Its only evidence is the "never matches · use Edit(...)" warning text, which the a- plan's risk section mentions but b- does not. AC5 then checks that the `Edit(...)` denies are present, not that the Write tool is blocked; the a- plan rules out a Write-tool probe on purpose. So the AC tests a stand-in for the outcome, and if the fact is false, NFR4 fails while every AC passes. `~/analysis/requirements-best-practice/best-practice-analysis/domain-properties.md` (§ "Mark Each Statement as Either a Fact About the World or a Wanted Change" and § "Check Each Domain Property Against the World Before Relying On It") says facts like this must be written down and checked before a requirement rests on them. `security-design.md` § "What an Organisation Can Actually Enforce" adds that a control should be shown to be enforced, not assumed.
   Fix: add an Assumptions line to b- stating the fact and its evidence. The evidence is Claude Code's own warning naming the `Edit` form, ideally backed by a reference to Claude Code's permissions documentation. Also note in AC5 that it checks the denies are present, which stands in for the Write tool being blocked.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the claim that run records stay unwritable rests on an unstated assumption that a Claude Code Edit deny also blocks the Write tool; record it with its evidence and note the acceptance check only confirms the Edit denies are present
```