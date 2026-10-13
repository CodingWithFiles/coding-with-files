<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 302.5
     Plan revision: 7649012b8b6a7db58e5bc8bf51b54314c09695ae   Run key: 7649012b8b6a-1791793419
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied [new code: the walk's `ref_in_task` bucketing came in round 13] — the sweep lists `refs/cwf/` once and keeps what `ref_in_task` accepts; `cwf_ref_patterns`, its croak, the empty-pattern hazard and the nested-ref limit are gone; a nested ref is tested as swept and counted.
- improvements-2: raised [oscillation: `round_shape` at the gates dates from rounds 1–5; misalignment this round counts the single copy as a strength] — two reviewers disagree, and the finding itself calls the single copy defensible; the owner decides. Owner decision: keep the single copy; all three sites call `round_shape` as planned.
- improvements-3: applied [oscillation: round 5 robustness asked for the line] — `create` keeps today's silent skip on a branch with no task; `sweep` keeps its non-zero exit.

**Improvements review: 302.5 `d-implementation-plan.md` (implementation)**

**Inputs.** I read the plan whole, and `a-` and `b-` whole. From the parent I read only the ranges given: `c-` D-H (L363–405) and `b-` FR11–FR13 (L189–208). `c-` for this task was absent from the enumeration, which is expected for a chore. There was no prior-round lens review and no change records, as this is the first round. I did not read the four supplied source-history artefacts; none of my findings depends on history. I left alone the owner decisions already taken (the `sweep` subcommand, and the per-task `keepalive refs:` line). The previous round's improvements finding, one listing per walk, has been applied.

I checked these against the code: `checkpoints-branch-manager` (L33–53, L82–130), `TaskPath.pm` (only `cwf_ref` exists today, L124–135), and `TaskState.pm`. In `TaskState.pm` the "every lens terminal" test exists at L2759 and L2919, `%REVIEW_TERMINAL` is at L734, and `security-review-changeset` has its copy at L1449.

**Findings**

1. **The sweep should use the same listing as the walk; drop `cwf_ref_patterns`** (Files to Modify, `TaskPath.pm` bullet and its three "Stated limit" / "empty pattern list" sub-bullets; Step 1; Step 4 `sweep_refs` step 2).
   - **Problem.** The plan builds two different statements of "this task and its descendants":
     - The walk lists `refs/cwf/` once and buckets the refs with the literal prefix test `ref_in_task`.
     - The sweep lists through the glob pair `refs/cwf/<task>/`, `refs/cwf/<task>.*/*`.
   - **They disagree on a nested descendant ref** such as `refs/cwf/302.5/a/b`. `ref_in_task` counts it, so the walk prints `keepalive refs: 1 kept`. The glob does not match it, so neither `create` nor the `sweep` repair can ever remove it. The walk would report a ref as standing that the repair path cannot clear, and the plan does not mention this.
   - **Named alternative.** Have `sweep_refs` list `refs/cwf/` once, as the walk does, and keep only the refs where `ref_in_task($ref, $num)` holds. That one predicate then decides both what is listed and what is deleted, and it is already the per-delete safeguard.
   - **What it removes:**
     - the `cwf_ref_patterns` function, its croak and its tests;
     - the empty-pattern hazard (the pattern becomes the constant `refs/cwf/`);
     - the nested-ref stated limit and its glossary sentence;
     - the walk/sweep mismatch.
   - **Trade-off.** Each sweep lists every `refs/cwf/` ref (41 today), which is negligible. Deletion reaches nested descendant refs, but that is still inside the task's own and its subtasks' prefixes, the scope `a-` sets. The `security-review.md` manual command can keep the two-pattern form, because that copy is accepted as a mirror anyway. (R3, and R1 for the mismatch.)

2. **Leave the two gate sites out of the `round_shape` switch** (`TaskState.pm` bullet, `finding_resolution_refusal` ~2759 and `third_round_refusal` ~2919; Step 2 first item).
   - **Problem.** The audit and `round_records` need the three-way shape. The two gates only need "all lenses terminal". Routing them through `round_shape` forces a per-site exception:
     - `finding_resolution_refusal` becomes stricter on an empty lens set.
     - `third_round_refusal` needs a carve-out ("counts unless `partial` or a *non-empty* `evidence-free`"), plus a direct test to show its empty-set behaviour did not change.
   - When a shared rule needs a different exception at each caller, the shared form does not fit those callers. It also changes gate behaviour in a task that is about reporting.
   - **Named alternative.** Use `round_shape` only in `security-review-changeset` `round_records` and `phase_review_audit`. Leave the two gate one-liners as they are.
   - **Trade-off.** Two inline copies of the "all terminal" test remain, so this is not the single copy the plan claims. In exchange there is no gate behaviour change, no carve-out, and one test fewer. The plan's version is defensible if the owner values the single copy more; this finding is advisory. (R3 against R2.)

3. **Drop the new `keepalive refs kept: branch names no task` line from `create`** (end of the `checkpoints-branch-manager` bullet; Step 4's last test item).
   - Today `create` deliberately skips all task gates on a branch that names no task (L36–45: "left to the pre-existing behaviour"). On such a branch there is no task whose refs are being kept, so the new line asserts something that does not apply and adds output and a test for it.
   - **Alternative.** Keep the status quo silent skip for `create`. Keep the non-zero exit for `sweep`, where reaching no task really is a failure.
   - **Trade-off.** None worth keeping: the line protects nothing, because there is no gate to explain on that path. (R3.)

Everything else is already small for what it delivers:
- `create_gates` is the minimum needed to share the gates between `create` and `sweep`.
- `phase_review_audit` reuses `_phase_runs` and `owner_round_record`.
- There are no JSON additions.
- There is no permanent glossary test, and the anchor check reuses `SectionRefs::_slugs`.

```cwf-review
state: findings
summary: the ref sweep and the status walk use two different tests for which refs belong to a task, so the walk counts nested subtask refs the sweep can never delete; one listing plus the existing prefix check would do both and drop a function; the shared round-shape rule needs a per-gate exception at both closure gates
```