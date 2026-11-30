<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 315
     Window start: e9451a2fcb5eda3f4ce326b2cce250a9ce29bd00   Run key: e9451a2fcb5e-1795966281
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — the FR5 threshold is now a rate (per run, or a share of the baseline), so it is independent of corpus size (Correct)
- best-practice-2: applied — AC3 now covers FR4 and AC1 covers subagent separation; FR8 is narrowed to the skills top candidates affect, matching AC4 (Correct)
- best-practice-3: applied — FR1 now defines "unattributed" itself and cites the glossary only as an analogy (Correct)

Best-practice review of `./implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/b-requirements-plan.md` (requirements), round 2.

**What I checked.** I checked the plan as it stands against `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md`, using the same requirements, discovery and Claude Code sources as round 1. I left out the golang, postgres, agentic-saas, perl and software-design directories because nothing ships and the tooling is scratch-only. The changeset holds only this task's phase files, so there was no code to apply a rubric to. I read the cited glossary section directly.

**Round-1 findings.** All four are present in the current text:
- "top" is now defined by a decision threshold stated before counting (FR5).
- The merge rule is now one call site, in one skill's text, at most once per run (FR6).
- "nothing worth building" is now a valid result (FR5).
- The per-skill median baseline is now required (FR3, FR5).

**Path coverage.** Three of the eight in-scope cited paths were not supplied. None of my findings depends on them.

## Findings

1. **The decision threshold is an absolute count over a corpus whose size is not known until counting.**
FR5 defines a top candidate as one above "a decision threshold of turns saved, stated before counting". Turns saved is frequency × (calls − 1), totalled over the corpus. The corpus size only becomes known during FR1, and NFR1 allows it to be cut by date. So the same candidate can pass or fail depending on how much history happened to be on disk. That breaks `quality-criteria.md` § "Replace Unmeasurable Qualities With a Threshold and Conditions": without the conditions, the threshold is still ambiguous. Fix: state the threshold as a rate, for example turns saved per run of the affected skill, per week, or as a share of the skill's baseline, so it can be fixed before the corpus is.
Grade: Correct, important

2. **Some acceptance criteria cite requirements they do not check.**
- AC3 cites FR4–FR6, but none of its items checks cross-skill reuse (FR4: shared sequences with the skills that share them).
- AC1 does not check that subagent calls are kept out of main-agent sequences (FR1). Breaking that rule is what would inflate the counts.
- AC4 checks adherence only for top candidates. FR8 asks for adherence per skill, comparing observed runs against the prescribed reference.

Each requirement must have an acceptance criterion that can verify it (`quality-criteria.md` § "Check Each Requirement Against Five Criteria", Verifiable). Fix:
- add the FR4 report to AC3;
- add the subagent separation to AC1;
- widen AC4's adherence clause to every skill that meets minimum support, or narrow FR8 to match.
Grade: Correct, minor

3. **"Unattributed" is borrowed from the glossary with a different meaning.**
FR1 calls a tool call that cannot be tied to a skill run "*unattributed* (the glossary's word, `.cwf/docs/glossary.md#active-hours`)". In the glossary, unattributed means active time on another branch within a task's span. That is a different unit (time, not calls) and a different test (branch, not skill-run boundary). Citing it as "the glossary's word" invites a reader to apply the glossary's definition. Two careful readers then reach different counts (`quality-criteria.md`, Unambiguous; § "Anchor Ambiguous Terms to a Shared Exemplar"). Fix: keep the word but define it in FR1 ("a tool call outside every skill run, by the run-boundary rule"), and cite the glossary only as an analogy.
Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the go/no-go threshold for a controller is an absolute turns-saved count that shifts with corpus size, several acceptance criteria do not check the requirements they cite, and "unattributed" is borrowed from the glossary with a different meaning
```