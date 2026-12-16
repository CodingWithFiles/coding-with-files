<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 325
     Window start: 4a8132ebc7a61caf01ac29b657b494fed26a5d1a   Run key: 4a8132ebc7a6-1797421011
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; option (a): j-'s work under review extends the exec chain's set with the phase files and BACKLOG.md; f-/g- set unchanged (Correct)
- misalignment-2: applied — minor; FR7 now names the glossary entries and the two skill docs (Correct)
- misalignment-3: applied — minor; glossary terms used (Simple)

## Misalignment review: Task 325 b-requirements-plan.md (requirements)

**Checked:** the plan, the alignment set, and the changeset. The changeset holds only this task's a- to e- phase files and no code. I also read the glossary entries for seal, round record, privacy step, owner route, code-review waiver and review window. I read the exec-chain definitions in `.cwf/docs/skills/security-review.md` and `.cwf/docs/skills/checkpoint-commit.md`, and `%PHASE_LENS_OVERRIDE` in `.cwf/lib/CWF/TaskState.pm`.

**What already aligns:** NFR3 adds j- as data in the existing per-phase lens table, and that table is in use today (it gives g- its own set). FR4 and FR5 reuse the existing round limit, owner route and code-review waiver instead of creating new routes. NFR4 relies on the existing privacy step that runs before every round. The standing-requirements block is verbatim.

**Inputs:** The alignment set reports `defects: 1`: the `central-template-pool` applies-when is truncated. That does not affect this plan, because it does not change templates or phase sets. One plan-source history was refused (path shape). The phases.md history was supplied but was not needed.

## Findings

1. **FR2's window contradicts the documented exec-chain scope, and FR6 claims nothing changes**
   The glossary `seal` entry (§ Chains, `.cwf/docs/glossary.md`) and `.cwf/docs/skills/security-review.md` § "The window" say the exec chain leaves out the task's `f-` to `j-` phase files, round output and `BACKLOG.md` from work under review. The squash also leaves out all a to j phase files, "so `j-`'s prose does not reopen it". `checkpoint-commit.md` § closure gate repeats this.
   FR2 asks j-'s round to review the phase-file prose j- writes and the backlog retirements, both of which are excluded now. The plan does not say whether j- gets its own work-under-review rule or whether the shared exec-chain exclusion set changes. If the shared set changes, what f- and g- review changes too, which breaks FR6.
   The a- plan leaves open whether the squash range stops excluding these files, and b- answers it only by implication.
   **Fix:** state the requirement against the existing definitions. Either (a) j-'s work under review adds the f- to j- phase files and `BACKLOG.md`, while the f-/g- set and the squash exclusion stay as they are, or (b) the exclusion changes, and FR6 is reworded to match. Cite the glossary `seal` entry as the definition being extended.
   Grade: Correct, important

2. **FR7 leaves out the canonical definitions this change makes stale**
   FR7 lists only the retrospective skill and its extras doc. The glossary is the source of truth for terminology, and it says the exec chain is `f`, `g` and that the squash leaves j- prose out. `security-review.md` (§ The window, § closure) and `checkpoint-commit.md` (§ closure gate) say the same. After this task all three will be wrong.
   **Fix:** extend FR7's acceptance to cover the glossary `seal`, `review window` and `round limit` entries, plus those two skill docs.
   Grade: Correct, minor

3. **The plan uses its own terms where glossary terms exist**
   FR2 says "the last seal of the task's execution review"; the glossary term is the exec chain's tip. FR4 says "naming the finding route"; the glossary has owner route, and a finding is resolved by flag or owner. Using the defined terms ties the requirements to the existing contract.
   **Fix:** use "the exec chain's tip" and "owner route" or "flag".
   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: j-'s privacy window includes phase-file prose and BACKLOG.md, which the documented exec-chain scope and squash range exclude; the plan neither says how that exclusion changes nor updates the glossary and skill-doc definitions it makes stale
```