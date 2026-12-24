<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 338
     Window start: a9f072a17a7e7b7219c78f80bd4ea0104ce25311   Run key: a9f072a17a7e-1798097006
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the same defect and fix as improvements-1 (Correct)
- misalignment-2: applied — minor; the same as best-practice-1, and the comment in the flag helper with it (Correct)
- misalignment-3: applied — minor; the flag helper's help says when an applied finding is fixed (Correct)

## What I checked

I read the changeset, the alignment set, the previous misalignment report for this phase, and the current text of the code and documents the change touches.

**Degradation.** The alignment set has `dropped: 0` and `defects: 1`. The defect is a truncated `applies-when` on `central-template-pool`. This change edits no template and reads no phase set, so that entry does not apply.

**Previous round.** All three earlier findings are fixed as the changeset stands.
- `.cwf/docs/skills/plan-review.md` and `.claude/skills/cwf-testing-exec/SKILL.md` now give the glossary's order.
- The test pattern in `t/limit-decision-units.t` is loose enough to catch the old wording.
- The flag helper's description points to the glossary for when a phase closes.

**Aligned.**
- `docs/conventions/perl.md`: no raw I/O, no shell and no new module.
- `.cwf/docs/conventions/hash-updates.md`: each hash-recorded file in the diff has its entry changed in the same diff. I did not recompute the digests; `cwf-manage validate` settles those.
- `docs/conventions/cross-doc-references.md`: the new glossary references use the link form, and the POD ones use path and anchor.
- Tests: `graded` now reuses `report`, and `flags_record` replaces two copies of the same composition.
- The new pass check in `_below_limit` does not repeat the check at `.cwf/lib/CWF/Seal.pm:976`. That one is still needed at the round limit, which `_below_limit` does not serve.

## Findings

1. **The new "round does not pass" reason guesses the cause, although the seal already carries it**
`_below_limit` (`.cwf/lib/CWF/TaskState.pm:3486`) returns a fixed text: a reviewer is missing or its signature does not verify. `CWF::Seal::records` already stores the exact cause in `$seal->{problem}` whenever `pass` is false (`.cwf/lib/CWF/Seal.pm:463`). The existing pattern for reporting it is at `.cwf/lib/CWF/Seal.pm:1017`, which appends `$newest->{problem}`.
The fixed text is wrong for other causes the seal can record: a findings lens with no report, a lens outside the phase's set, a merge commit, or a round file that cannot be read. `control` prints this reason to the author, so it can send them after the wrong fault.
Fix: use `"the round does not pass: $latest->{seal}{problem}"`. The `unsealed` fixture in `t/limit-decision-agreement.t` then needs a `problem` value.
Grade: Correct, minor

2. **Two contracts in `TaskState.pm` no longer describe the code this change edits**
   - The POD of `finding_resolution_refusal` (`.cwf/lib/CWF/TaskState.pm:2668-2670`) still lists "an uncounted lens" among the `owner` causes. `_declined_round_route` now sends it to `fix`, unless that lens raised a finding. The comment in `.cwf/scripts/command-helpers/cwf-record-finding-resolution:162-163` says the same old thing ("the gate sends that lens to the owner"), which is now true only at the limit.
   - The rewritten POD of `limit_decision` (`TaskState.pm:3434-3436`) says `{labels}` is left out only when every reviewer's findings are flagged. The early return in `_below_limit` tests only that each reviewer has at least one flag. With `robustness-1` declined and `robustness-2` unflagged, it returns no labels, and `control` asks for flags without its new "still to flag" names.

   Fix: correct the first POD and the comment. For the second, either say "every reviewer has a flag" or make the early return check each finding.
Grade: Correct, minor

3. **The flag helper still defines `applied` as already fixed**
`.cwf/scripts/command-helpers/cwf-record-finding-resolution` says the finding "is fixed" in its header (line 9) and in its `applied` help item (line 348). The glossary's `flag` entry (`.cwf/docs/glossary.md`) says "to be fixed, once `control` has said when". This changeset made that same correction in `plan-review.md` and the testing skill, and edited the paragraph just above the help item. An author who follows the help text fixes before `control` answers, which the glossary says costs another round.
Fix: say "is to be fixed when `control` says" in both places.
Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the new reason for a round that does not pass is a fixed guess although the seal already stores the exact cause; function contracts still send an uncounted reviewer to the owner; the flag helper's help still says an applied finding is already fixed
```