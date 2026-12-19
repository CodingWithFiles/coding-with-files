<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 327
     Window start: ed6d60732bad1ba079db5ddf20e0e1871f8e7c27   Run key: ed6d60732bad-1797683455
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; FR1's list adds `plan-review.md` step 7, and names `wf-phase.md` and the glossary's `flag` entry as the statement the other texts must agree with (Correct)
- misalignment-2: raised — important; the widening from g- to every phase end, and whether phases chain without a stop, goes to the owner as a scope decision (Correct). Owner answer (2026-12-19): the widening to every phase end is accepted; FR5 records it and adds the skills' end-of-phase text and the glossary's `Next phase:` entry to the texts that must agree

Misalignment review: requirements plan, Task 327 (`./implementation-guide/327-feature-fix-regressions-from-recent-cwf-updates/b-requirements-plan.md`)

What I checked:
- The plan against the alignment set's applicable entries: the glossary, `wf-phase`, standing requirements, `hash-updates` and `design-alignment`. The set reports one defect: the `central-template-pool` entry's `applies-when` text was truncated. That entry does not apply here.
- The changeset. It holds only phase files `a-` to `e-` and no code.
- Live code and docs: `workflow-manager.d/control`, `cwf-manage`, `TaskState.pm`, `cwf-active-hours`, the phase skills and the glossary.
- Supplied inputs. One source-history input (`#1`) was refused for its path shape. The `phases.md` history was not needed for this lens.

What is aligned:
- FR2, FR3, FR4 and FR6 describe outcomes, not mechanisms, and do not overlap anything that already exists.
- FR4's key list matches every shipped reference: `cwf-manage` (around line 1479), `TaskState.pm` and `security-review.md` §1185–1193.
- The Constraints section follows the hash-updates convention.

## Findings

1. **FR1's closed list of agent-close texts misses one, and does not cite the abstraction that already states the route**
FR1 lists every text an agent follows at the round limit: the glossary, `checkpoint-commit.md`, the phase skills and `control`'s line. It omits `.cwf/docs/skills/plan-review.md` step 7 (lines 53–56). That step tells the agent that at the round limit `control` answers `continue` and it should "flag each finding, then commit: an agent close". This is the same claim FR1 exists to correct, so FR1's acceptance check would pass with that step still saying it.
Separately, the route FR1 wants is already stated correctly in `.cwf/docs/abstractions/wf-phase.md` lines 51–55: an agent-closed phase relies on the next reviewed phase. The `flag` entry in the glossary (lines 1386–1387) says the same. The texts listed in FR1 should be made to match that existing statement, not given a new wording of their own.
Fix: add `plan-review.md` to FR1's list. Name `wf-phase.md` (with the `flag` glossary entry) as the reference the other texts must agree with. Base FR1's text-agreement check on it. The other files that mention agent close (`security-review.md` §339–345, `retrospective-extras.md` §48–53) describe the changeset note and the status walk, not the close route, so they can stay out.
Grade: Correct, important

2. **FR5 changes the end-of-phase output every phase skill relies on, and widens the a- scope without putting it to the owner**
The `Finished` branch of `control` (lines 181–193) prints `ask-user` followed by `Next phase: …`. All the phase skills follow the same rule at a phase end: "Run the skill `workflow-manager control` names (`Next phase: …`)". The glossary (around line 1586) records this too. So the bare `ask-user` at a phase end is part of a shared contract, not only a g- defect.
FR5 changes the first line for every finished phase. That decides whether an agent goes straight into the next phase or stops for the owner. The a- success criterion only covered a Finished testing phase (g-). FR5 notes the wider reach in a parenthesis but never asks the owner. Goal integrity requires a scope change in either direction to go to the owner as a decision.
Fix: state the existing contract in FR5 (the skills' end-of-phase step and the glossary's `Next phase:` line) and require it to stay consistent. Either limit FR5 to g-, as a- framed it, or record the widening to every phase as an owner decision, since it changes whether phases chain without a stop. Also add the affected skills' end-of-phase text to the texts FR5 must keep in agreement.
Grade: Correct, important

```cwf-review
state: findings
findings: 2
summary: agent-close doc fix misses plan-review.md, which still tells agents to commit the fixes, and ignores the existing wf-phase route; control change alters every phase end, a scope widening not put to the owner
```