<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 302.4
     Plan revision: 4b6f68a306d03253d474162e4e99da6953ef3a85   Run key: 4b6f68a306d0-1791729038
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 unflagged finding routing: applied — finding-unresolved carries {unflagged => 1} first, routed to continue / record the flags; a missing resolutions file means no flags; cases added.
- 2 control with no round: applied — no round gives no D-J refusal and today's output; d- and g- cases added.
- 3 exit 4 in the summary: applied — as best-practice 1.

## Robustness review: 302.4 d-implementation-plan.md (round 8)

I read the round-7 robustness report as data. Its marker names the robustness lens.

**The round-7 fix is in the plan, and it works.** `control` no longer sends `post-round-probe-failed` to `continue` from its own mapping. That class is now left to `cwf-set-status` / `cwf-checkpoint-commit`, which refuse with exit 4 and print the explain body (lines 313–317). The body is addressed to a human: fix the named cause, or put the waiver to the owner and wait, and never retry closure (lines 222–225).

The status branch in today's `control` (lines 108–109 of `workflow-manager.d/control`) still says "set Finished and re-run". The loop is now broken by the refusal body, not by `control`. That is the posture `code-review-halted` already has, so I accept it.

The other round-7 changes are also sound:
- `control` calls `finding_resolution_refusal` directly, so a D-E refusal cannot hide a `raised` flag (Step 6 has a case for this).
- A failed third-round count exits 4 in both helpers. I checked that exits 3 and 4 are unused today in both `security-review-changeset` and `plan-mechanical-check`.
- `phase_round_records` returns an empty list only when the directory is absent, so "no round" cannot be confused with a failed enumeration.

**Findings:**

1. **A `findings` lens with no flag at all is routed inconsistently.** See lines 212–217 (D-J detail) and 308–312 (`control`).
   - `{applied => 1}` is defined as "every unresolved finding's flags are `applied`". For a finding with no flags, that is vacuously true. Read that way, an unflagged finding gives `continue` / `fix round: re-run Step 8`, even though nobody has decided on a fix.
   - Read the other way (`{applied => 0}`), the agent's own omission becomes an owner question, "waive or re-review". This happens straight after every round with findings, before the agent records its flags.
   - The plan also does not say whether a missing `resolutions` file means "no flags" (the normal state before the first flag is recorded) or an "unreadable record". The second reading sends it to `control`'s die/unreadable → `ask-user` branch.
   - **Fix:**
     - State that a missing `resolutions` file means no flags.
     - Give an unflagged finding its own detail, e.g. `{unflagged => 1}`. `control` should map it to `continue` / "record a flag for each finding with `cwf-record-finding-resolution`", not to a fix round or an owner question.
     - Keep `{applied => 1}` only for findings whose flags are all `applied`. Note that a mix of unflagged and `applied` findings is still unflagged.
     - Add Step 6 `control` cases for an unflagged finding and for a missing `resolutions` file.

2. **There is no case for `control` when no round exists yet.** See Step 6 (lines 445–454) and TC-4.23.
   - `control` now runs D-J for every `d`/`g` call, including every call before Step 8. In that state `phase_round_records` returns an empty list.
   - The plan does not say that `finding_resolution_refusal` returns nothing here and that today's status branch follows. No test pins it either. A regression would put every `d-`/`g-` before review behind an owner question, or behind `ask-user` through the die branch.
   - **Fix:** state "no round → no D-J refusal" next to `finding_resolution_refusal` (line 208). Add a Step 6 case: `g-` In Progress with no `changeset-reviews/` tree, and `d-` with no `plan-reviews/implementation/` tree, each gives today's `continue` output exactly.

3. **The interface summary leaves out exit 4** (line 479). § Code Changes lists only `exit 3 third-round-needs-owner` for the run-boundary helpers, but lines 243–247 and 279–281 add exit 4 (failed count). The skills and `plan-review.md` are written against the interface, so that block should list both. Step 7's "exit 3 included" (line 458) has the same omission.

Apart from these, the plan is sound for robustness:
- Every closure clause fails closed.
- A failed count stops the run.
- Owner records fail safe.
- A clean second round closes without asking the owner.

```cwf-review
state: findings
summary: a review finding with no resolution flag is routed ambiguously — either to an unplanned fix round or to an owner waive/re-review question — and a missing resolutions file may read as unreadable; workflow-manager control's behaviour before any review round exists is unspecified and untested; the interface summary omits the new exit 4
```