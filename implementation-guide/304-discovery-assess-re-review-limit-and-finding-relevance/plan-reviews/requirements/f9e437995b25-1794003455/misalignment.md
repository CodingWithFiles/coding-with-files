<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 304
     Window start: f9e437995b2587af82f2fb8915242de719d125b8   Run key: f9e437995b25-1794003455
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: both new-code.

- misalignment-1: applied — FR4 states dispositions in the record's terms (applied/backlog/raised, round-level owner records, `unrecorded`); FR2 adds the 302.4 `resolutions` era; FR1 names Author Response blocks as the pre-302.4 source.
- misalignment-2: applied — cross-references corrected.

**Misalignment review: requirements plan, Task 304 (fix round)**

What I checked: the plan as it stands, the alignment set (18 entries, 1 defect: a truncated `applies-when` on central-template-pool, which does not bear on this plan), the round-1 misalignment report, the changeset, and `CWF::TaskState`'s `resolutions` reader. The applicable entries are standing-requirements and the glossary, plus cross-doc-references for the plan's references to its own requirements. R1–R4 match the convention. The only non-plan files in the window are excluded stubs and review records, none of them code. I did not need the history for `workflow-steps.md`.

Round-1 findings: all four are applied in the file as it now stands. FR1 names the round, resolutions, migrated and blank records. The Constraints require the existing `CWF::*` readers. FR2 has the v2.1 → v2.2 era. The Goal says the re-review limit is the glossary's round limit.

**Findings**

1. **The disposition words in FR3 and FR6 are not the words the records use.** FR6 derives its outcome from "the recorded disposition (fixed, waived, deferred)". FR3 brings in "every finding the owner waived or deferred". The per-finding record names now called the primary source holds other values: `applied`, `backlog <UID>` and `raised` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:1491`, `:1502`).
   - A waiver is not recorded per finding. It is a round-level Waived owner record (`TaskState.pm:3231`) or a phase-level code-review waiver.
   - In the glossary, `waived` and `deferred` are code-review disposition routes (glossary § "code-review waiver", § "waived", § "over-cap halt"), not per-finding states.
   - `resolutions` records only exist from Task 302.4 on. Earlier rounds keep their dispositions only in the free-text Author Response blocks of the preserved reports, if at all.

   Left as written, the extraction would have to invent a mapping, or would find no "waived" findings. That is an R1 risk to the FR3 sample and the FR6 outcomes.
   *Fix:* state the dispositions in the record's own terms: `applied`, `backlog`, `raised`, a round covered by a Waived owner record, and `unrecorded` for rounds before `resolutions` existed. Define once how each maps to the outcomes FR6 derives. Add the start of `resolutions` records (302.4) to FR2 as an era boundary, and the Author Response blocks to FR1 as the pre-302.4 disposition source.

2. **Cross-references inside the plan still point at the old numbers.** The round-1 fix renumbered the FRs, but several references were not moved:
   - FR3 "(FR3 rework class, FR5)" should be FR4 and FR6.
   - FR3 "every finding in a round some candidate FR6 rule would cut": the stopping rules are now FR7.
   - FR6 "(FR8's escape lookup)": escape rate is now FR9.

   Each of these sends the reader to the wrong requirement (R2; cross-doc-references, intra-file references).
   *Fix:* point each one at the requirement it now means.

```cwf-review
state: findings
summary: the dispositions the plan derives outcomes from (fixed/waived/deferred) are not the per-finding values the records hold (applied/backlog/raised, with waivers recorded per round or phase), so extraction has no stated mapping; several requirement cross-references still use the pre-renumbering numbers
```