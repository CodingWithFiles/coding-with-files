<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 285
     Plan revision: c87ed61b493aa1d476bf1e4c6e93f18cd9474bde   Run key: c87ed61b493a-1790372388
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 one `zeroes` count instead of name list + unparsed: applied — D1.

**Improvements lens: design plan, Task 285**

**Prior context.** I read `a-task-plan.md` and `b-requirements-plan.md` in full. I read the prior improvements report for the requirements phase whole; its marker names the improvements lens. Its three findings were applied in b-, and none of them comes back in this design: off-set reporting stays in validate, the dedup reuses `%_warned_types`, and the duplicates were removed. This is the first round on this file, so there was no prior-round review and no change record. I did not read the four plan-source history artefacts, because nothing in this lens depended on the history of those files.

**Code checked.** `.cwf/lib/CWF/TaskState.pm`:
- `_preserve_cutover` and `_reset_cutover_cache` (lines 129–151)
- `state_done` (250–288)
- `state_achievable` (311–368)
- `_get_all_statuses` (3250–3303)

`.cwf/scripts/command-helpers/status-aggregator-v2.1`:
- `list_v21`, `calculate_progress`, `get_workflow_status`, `build_tree` (92–369)

`.cwf/lib/CWF/TaskLayout.pm`: `resolve` (line 177).

Callers checked with grep:
- `calculate_progress` has one caller, `build_tree` at line 369.
- `get_workflow_status` has one caller, at line 449.
- `_get_all_statuses` is called only from `state_done` and `state_achievable`.
- `_reset_cutover_cache` is used only by `t/checkpoint-anchor.t`.

**Overall the design is small.** Every part of it reuses something that already exists:
- the `missing` list that `compare()` already returns;
- the existing early returns in `state_done`, which keep FR2's rows ahead of the new counting;
- the existing MIN formula, which gives the pinned 25;
- `%_warned_types`;
- the existing cutover reader;
- a one-clause change to the discriminator.

No new module or helper is added. Sharing `_preserve_cutover` as `_cutover(...)` is the right trade: two call sites of about six lines, against keeping a second copy of the rule that a malformed value falls back to the default. There is no premise finding: the defect is real, and there is no simpler home than the two readers that currently look only at present files.

1. **D1: `_get_all_statuses` should return a single count, not a name/reason list plus a separate `unparsed` count (R3).**
   - Where: D1, and Interface Design § Library (`missing => [ {name, reason} ]`, `unparsed => N`).
   - What is wrong: the only callers are `state_done` and `state_achievable`. `state_achievable` reads only `statuses`, and `state_done` only needs to know how many `0`s to append, treating missing and unparsed alike. The names and reasons are never used from this hashref. The aggregator takes them from `list_v21` (D4), which calls `compare()` itself.
   - Do instead: return one integer, for example `zeroes => N` (in-scope missing count plus in-scope unparsed count, 0 when out of scope), and append that many `0`s.
   - Trade-off: D1 says the unparsed term is the part that hangs on the owner's decision and is cut by deleting it. It stays one term to delete, the `+ $unparsed` in the sum. What goes is an unused list on a private interface, which would otherwise be a second place carrying the missing names alongside `list_v21`, the kind of duplication NFR3 guards against.

No other findings.
- The split into `Missing` status plus a `missing` reason field (D4) is needed: the status keeps plan-review 0d's allowlist closed, and the reason field is what FR3 asks for.
- Gating `phase_accounting_applies` at two call sites is lighter than adding a new shared "gated missing" API.
- D3 is the smallest answer FR7 allows.

```cwf-review
state: findings
summary: the private status aggregate should carry one count of zero-scored phases rather than a missing-name/reason list plus a separate unparsed count; the names are never read there, since the per-phase view gets them from its own layout comparison
```