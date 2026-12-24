<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 338
     Window start: a9f072a17a7e7b7219c78f80bd4ea0104ce25311   Run key: a9f072a17a7e-1798097006
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the reason is the one the seal records (Useful)
- improvements-2: applied — minor; the same defect and fix as best-practice-1 (Correct)

# Improvements review: Task 338, implementation-exec changeset (fix round)

I read the whole changeset and the previous round's improvements report. I also read the touched code in `TaskState.pm` and `SecurityReview.pm`, the seal code in `Seal.pm`, `workflow-manager.d/control`, `agent_closed_note` in `security-review-changeset`, the glossary's agent close entry, and both limit-decision test files. This was by reading only; I ran no tests.

**The previous round's two findings are fixed**
- `owner_question` now has one line that asks for a missing flag, and it names the finding. The second copy inside the `fix` route is gone, and `_below_limit` returns `labels` alone.
- `graded` now builds its text through `report`. `decide` and `put_flags` share `flags_record`.

**Looked at and not raised**
- `_below_limit`'s new seal check overlaps the tip comparison in `Seal.pm` (lines 973-976). That comparison is still needed at the round limit, where `_below_limit` does not run. The new check is what lets `control` give the same answer as the gate below the limit.
- "still to flag: ..." is now built in two places in `owner_question` (lines 3076-3078 and 3099-3100). The sentences around it differ, and two uses do not justify a helper.
- The new closing-gate assertions reuse the real round that subtest already runs, so they add no new fixture.
- The `$GRADE_RE` change adds forms to the one existing pattern. It does not add a second reader.

## Findings

1. **The reason for a round that does not pass is a fixed guess, although the seal already holds the exact cause**
In `.cwf/lib/CWF/TaskState.pm`, `_below_limit` (lines 3485-3487) returns the literal "the round does not pass: a reviewer is missing or its signature does not verify". `CWF::Seal::records` sets `pass` to `!defined $s->{problem}` (`.cwf/lib/CWF/Seal.pm` line 463), so every seal that fails also carries `problem`. It is specific: `_round_problem` (lines 706-733) gives "lens security is missing" or "lens robustness has findings but no report", and line 460 gives "signature does not verify".
The fixed text does not say which reviewer is missing. It is also wrong for the other causes, such as a report absent from the seal or a lens outside the phase's set.
Existing code to reuse: `$latest->{seal}{problem}`, as `Seal.pm` line 1017 already does for the j seal. For example: `{why => "the round does not pass: $latest->{seal}{problem}"}`. `owner_question` already puts `why` through `_one_cause`, so it stays on one line.
Test to adjust: `decide` in `t/limit-decision-agreement.t` (line 404) should set a `problem` on its unsealed seal, and the row at line 468 can then check that text.
Grade: Useful, minor

2. **The documentation of `finding_resolution_refusal` still gives the old route for an uncounted lens**
In `.cwf/lib/CWF/TaskState.pm`, the POD at lines 2666-2671 lists "an uncounted lens" among the causes of route `owner`. This changeset makes `_declined_round_route` answer `fix` for that case, unless the lens has a `raised` flag. The comment above that sub was updated, but the public description was not, so the two now disagree.
Fix: move "an uncounted lens" from the `owner` list to `fix` in the POD. No code changes.
Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the reason shown for a round that does not pass is a fixed guess, though the seal record already holds the exact cause; one function description still says an unreadable finding count goes to the owner, when it now means another round
```