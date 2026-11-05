<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303
     Window start: 0c9e808c697031e1dbb8c8c0d3ccc2e7aa7af919   Run key: 0c9e808c6970-1791924026
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: Task 303, b-requirements-plan.md (requirements)**

**Prior context.** I read `a-task-plan.md` in full. I also read the changeset file. It contains only this task's new phase files (a- to j-, mostly template stubs) and no code, so the FR4(a–e) rubric had nothing to apply to. `plan_source_history[#1]` was refused by the caller (path shape), so I did not use it. I did not read `workflow-steps.md` history because none of my findings depends on it.

**What I checked in the codebase.** I looked at `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (header and usage), `INSTALL.md` § "Format v2.2: migrating task trees" (lines 238–259) and `t/migrate-v21-to-v22.t`. The shipped tool already does four things relevant to this plan:
- **Lists every tree.** Report mode gives each tree's state, including `not v2.1 (<version>)`, and each tree's judgement items, in `implementation-guide/.migrations/v2.2/<tree>.md`.
- **Keeps the mechanical commit separate.** It enforces a judgement-commit → mechanical-commit order.
- **Checks provenance.** `cwf-manage validate` accepts a migrated record only from the mechanical commit, unchanged since.
- **Recovers from interruption.** An interrupted `--write` is undone and redone byte-identically, and the test suite covers this.

Overall the requirement set is close to minimal and matches the owner's three-step order. The goal and the scratch-install decision are owner-owned, and I raise nothing against them. Six requirements repeat each other or something the codebase already guarantees:

1. **NFR1 (10-minute run) is not needed (R3, R4).** The run happens once, it is measured at 63 s, and nothing depends on its speed. The requirement adds an acceptance obligation with no consumer. **Do:** delete NFR1. Trade-off: none that I can see. A slow run would show up as a surprise and already falls under FR10.

2. **NFR4's second bullet is covered by NFR5 (R3).** `cwf-manage validate` already fails on any permission above its recorded ceiling, and NFR5 requires validate to pass after every commit. Its first bullet (never clear a hash mismatch by recomputing it) restates the binding `hash-updates.md` convention. **Do:** delete "Permissions stay at or below their recorded ceilings after every step". Keep the hash bullet only if you want a local reminder for the security lens; it adds no new obligation.

3. **NFR5's second clause adds nothing.** "A run interrupted before its commit leaves nothing committed" is true by definition. The real risk, a half-written working tree, is already handled and tested in the migration tool (undo-and-redo on `--write`). **Do:** keep "each step can be undone by reverting its commits" and "validate passes after every commit"; delete the interrupted-run clause. If the concern is the hand edits in 303.3, which have no such tool, say that explicitly.

4. **NFR2's second bullet repeats FR6.** FR6 already says "by the means the owner approves for its blocker class", which is the same once-per-class rule. **Do:** merge them into FR6 ("one owner decision per blocker class") and drop the NFR2 bullet.

5. **FR8 and FR9 should name the hand-edited trees, not the whole migration.** For mechanically converted trees, the shipped converters and validate's provenance check already guarantee FR8 and FR9: they rewrite only review blocks, records and headers, and refuse anything the converter cannot classify. The part that is new to this task, and actually at risk, is the hand-edited trees in 303.3 (a-plan § Risk: "Hand edits rewrite review history"). As written, AC4's "sample of migrated trees" can be met entirely from mechanical trees, so the risky set might never be checked. **Do:** scope FR8 and FR9, or AC4's sample, to include every hand-changed tree (or a sample per blocker class). FR7 then pairs with FR8 and FR9 on the same set. This is cheaper than sampling 200+ trees and aims the check at the real risk.

6. **FR5 is mostly existing tool output.** For v2.1 trees and listed v1.0/v2.0 subtasks, report mode already produces the "list with blockers". Only top-level v1.0/v2.0 trees are uncertain: the code reports them as `not v2.1`, but INSTALL.md only promises to list subtasks. This is not a request to delete FR5, since it must hold whatever format a tree is in. **Do:** say in FR5 that the existing report is the expected means, so design does not build a second lister. Only a top-level v1.0/v2.0 tree missing from that report would justify new code.

I found nothing to cut among FR1–FR4, FR6, FR7 or FR10. FR3 overlaps with the decomposition order, but it is the owner's stated ordering and is fine to keep.

```cwf-review
state: findings
summary: one-off 10-minute performance target, permission-ceiling and interrupted-run clauses repeat what validate and the migration tool already guarantee; history-integrity checks should target hand-edited trees, not a generic sample
```