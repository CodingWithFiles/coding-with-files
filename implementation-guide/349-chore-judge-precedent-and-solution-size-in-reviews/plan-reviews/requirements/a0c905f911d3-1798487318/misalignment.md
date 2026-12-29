<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 349
     Window start: a0c905f911d377e58bf63b6d92504afd08628e84   Run key: a0c905f911d3-1798487318
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the owner's "leave it" is recorded as declined with their decision as its reason, and the flag entry says this is the one exception. Corner case: a flag of its own would remove the exception but needs a helper change, which is more than the problem (Correct)
- misalignment-2: applied — minor; the constraint names both limits and the paragraph that changes with it (Correct)

I read these in full: the plan, the changeset, a-, `repeat-rounds.tsv`, my lens's previous report, the standing-requirements convention, and the alignment and shared rules. I read these in part:
- the previous-round and weighing sections of `plan-review.md`
- the glossary's flag, grade, important-finding and round-limit entries
- the focus section of the improvements reviewer's definition
- the source backlog entry
- the start of the `phases.md` history, because the plan cites that file only in its status footer

Degradation: the alignment set has one defect (`central-template-pool`, `applies-when-truncated`). No entry was dropped.

The previous round's four misalignment findings are resolved in the text as it stands:
- **Parallel launch**: FR4 now judges earlier rounds' findings against the current work, which fits the single-message launch.
- **Which phases**: FR4's "plan reviews and implementation" matches the real lens sets. Testing-exec deliberately launches only security, best-practice and privacy.
- **Partial copy of the rule**: the Constraints section now replaces the clause in "Weighing a finding" with the rule's name.
- **Conflict with the flag rules**: mostly resolved. Finding 1 is what remains.

These also match what exists:
- FR1's wording matches the backlog entry, and the existing splice and compare carry it.
- AC2 protects the "Applying the model" anchor, which `design.md`, `requirements.md`, `retrospective.md`, `plan-review.md` and the shared rules link to.
- The Evidence totals agree with the TSV: 139 rounds, and 62 firm design repeats split 21/16/13/12.

## Findings

1. **"Left unfixed" on the owner's word has no flag that the weighing rule allows**

   FR4 fixes the grade at `Correct, important`. FR5 then lets the owner have the finding left unfixed, with the owner's answer deciding the flag. The only non-security flag for "not fixed" is `declined`. "Weighing a finding" in `.cwf/docs/skills/plan-review.md` says an important `Correct` finding is `applied`, `raised` or `backlog`, and never `declined` on cost. If the author uses `raised` instead, only a waiver answers it, according to the open backlog entry "Let an owner decision resolve a raised finding". So an author following the documents has no permitted way to record an owner's "leave it".

   Fix: have FR5 (or AC6) say that an owner's "leave it" is recorded as `declined`, with the existing `Decision (owner, …)` wording as its reason. Say that this is the one exception to the never-declined-on-cost rule. State it in the glossary's `flag` entry, which calls itself the one statement of when to raise, and have "Weighing a finding" point there. No helper change is proposed.

   Grade: Correct, minor

2. **The independence exception is wider than the Constraints section says**

   The first constraint gives the existing rule as "only its own lens's earlier report". The rule in `plan-review.md` has a second limit: only the immediately preceding phase and the reviewer's own previous round, "Not the full prior history". FR4 has the reviewer read every lens's findings from all the phase's earlier rounds, so it departs from both limits, and the plan names only one. An implementer working from the constraint could supply the previous round only. The other risk is that that paragraph of `plan-review.md` is left contradicting FR4.

   Fix: extend the constraint to say the exception covers every lens and every earlier round of the phase, for the misalignment reviewer only, and that the `plan-review.md` paragraph changes with it. If the previous round alone would do, narrow FR4 instead. That is cheaper, but a cause seen in round 1 and missed in round 2 would then not be recognised in round 3.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: an owner's choice to leave a repeated-cause finding unfixed has no flag the weighing rule permits, since important correctness findings may not be declined on cost; and letting one reviewer read all earlier rounds also breaks the previous-round-only limit, which the plan does not mention
```