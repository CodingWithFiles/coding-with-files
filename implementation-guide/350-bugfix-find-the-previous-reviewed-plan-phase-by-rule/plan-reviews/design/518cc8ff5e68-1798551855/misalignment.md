<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 350
     Window start: 518cc8ff5e68c8c4dfaed8ff042b64c074136b28   Run key: 518cc8ff5e68-1798551855
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; same change as robustness-1 (Correct)
- misalignment-2: applied — minor; same change as robustness-2, with no second check of the record (Correct)
- misalignment-3: applied — minor; the document's causes, the script's comments and the comment above phases_before join the change list (Simple)

# Misalignment review: design plan, task 350

I read:
- the plan, the changeset and the previous phase's misalignment report (its marker names this lens)
- `plan-round-resolve`, and the parts of `CWF::TaskLayout` that resolve and walk a phase set
- the lookup sections of `plan-review.md`
- `central-template-pool.md`
- the existing `phases_before` callers

I took only an outline of the two cited test files, and did not read their supplied histories. No finding depends on them.

**Alignment set:** 18 entries, 0 dropped, 1 defect. The `applies-when` of `central-template-pool` was truncated, so I read that file whole. It applies, because this change acts on a task's phase set.

**What is aligned:**
- The design asks the owner of the (task directory, phase set) pair, as `.cwf/docs/abstractions/central-template-pool.md` requires. It reuses `phases_before` and adds no new helper or second copy of the phase sets.
- Its three answers (names, unknown, undeterminable) match what `phases_before` returns. The unknown wording already exists as `unknown_predecessor`.
- Building paths only from the script's fixed list keeps the script's construct-never-take rule.
- Both findings from the previous phase were applied, and the design is consistent with them.
- Recorded hashes are refreshed with the edits, as `.cwf/docs/conventions/hash-updates.md` requires.

## Findings

1. **The requirements plan can now be told "unknown", where today it is always told there is no earlier phase**

   Where: "When the phase set gives no answer", and Data Flow step 2.

   What is wrong: the script answers `requirements` with "no previous reviewed phase" without reading the phase set. That is right for every task, because `b-` is the first entry in the fixed list. In the new design, an undeterminable set, or a recorded set without `b-`, gives `b-`'s reviewers `predecessor state unknown`. AC3 in the requirements plan says they are told there is no earlier phase, with no exception. The stated reason ("would claim something nobody checked") does not apply to `b-`, since no reviewed plan phase can come before it.

   What to do: say that the unknown answer applies only to `c-` and `d-`, and that a requirements plan keeps "none" whatever the set says.

   Grade: Correct, minor

2. **The claim that callers already pass on `CWF::TaskLayout`'s warnings does not hold**

   Where: "Constraints".

   What is wrong: `plan-review.md` (line 261) tells the caller to surface any `warning:` line from this helper's stderr. `CWF::TaskLayout` reports a malformed record through `carp`, as `[CWF] TaskLayout: ... recorded phase set is malformed; using the task type's templates`. That has no `warning:` in it, so the rule as written does not cover it. In that case the lookup silently uses the type's current templates, the dependency the design's rationale says it avoids.

   What to do: correct the sentence. The least change is to state that the line reaches stderr, is not covered by the `warning:` rule, and is accepted because `cwf-manage validate` reports malformed records. If it should reach the user, widen the rule at line 261, since `plan-review.md` is being edited anyway. Do not add a second check of the record in the script.

   Grade: Correct, minor

3. **Three descriptions of the lookup go stale and are not in the change list**

   Where: "Existing code (from a-)", mainly "nothing else in it moves" and "`CWF::TaskLayout` stays as it is".

   What is wrong:
   - `plan-review.md` lines 320-323 list what causes "unknown" and "absent". The new cause, a phase set that gives no answer, is not among them.
   - Comments in `plan-round-resolve` still describe the table: line 70 ("from the fixed table below"), lines 262-264 ("Both tables are FIXED here") and lines 542-543. The requirements plan's AC4 covers these, but the design says nothing else moves.
   - The comment above `phases_before` in `CWF::TaskLayout` (lines 743-745) says it has "the one caller (security-review-changeset)" and wants the whole prefix, not the immediate predecessor. This task adds a second caller that wants the nearest one.

   What to do: add the first two to the change list. For the third, either drop the caller count from the comment and refresh that file's hash too, or leave the module alone and say the comment is knowingly out of date. Do not add a `prev_phase` function: one caller does not justify it, and the last match from `phases_before` is enough.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: reuse of the phase-set owner is right, but a requirements plan could be told its predecessor is unknown instead of none, the malformed-record message lacks the "warning:" text callers are told to pass on, and some comments and documented causes of "unknown" go stale
```