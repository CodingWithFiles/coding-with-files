<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 302.5
     Plan revision: e968fa5425ffd425730094d4fc8b86d74ac9697b   Run key: e968fa5425ff-1791800966
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied [new code: worktree resolution came in r20] — `verify` resolves through the same `$top`-first routine; tested in the worktree-only case.
- robustness-2: applied [new code: r19/r20] — § 10.1 names `create`'s decline line as needing the same action as a sweep warning.
- robustness-3: applied [new code: the line rule came in r13/r16] — for an unaudited task the line depends on refs alone; no second run-directory walk; tested.
- robustness-4: applied [old code: symref-first came in r16] — the symref-chain case is added to the stated `for-each-ref`-skips limit.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/d-implementation-plan.md` (implementation).

**What I checked and found sound**
I read the plan against `checkpoints-branch-manager`, `CWF::TaskPath` (`cwf_ref`, `resolve_num`, `_base`, `parse_branch`), `SubtaskGate::nonterminal_children`, `TaskLayout::compare`, and the `TaskState` sites (`round_records`, `latest_end`/`_end_accepted`, `finding_resolution_refusal`, `third_round_refusal`, `owner_round_record`, the round parser). Results:
- **`round_shape` swap:** `%REVIEW_TERMINAL` is exactly `findings`/`no findings`, the same test `round_records` hard-codes. The parser rejects a duplicate lens, so `values %lenses` and `lens_order` agree. The round value is computed and never persisted, so the change from `none` to `evidence-free` affects no data on disk. The empty-set direction claimed for each site matches the current code.
- **`finding_resolution_refusal` extraction:** the order it describes (record, owner, waived, g- terminal, findings) matches lines ~2749–2762.
- **Keepalive refs:** they only keep end trees reachable. Window computation reads trees from the round records, so a sweep can only widen a window.
- **`parse_branch` on `<branch>-checkpoints`** still yields the task number, so the repair route works.
- **`--no-deref -d <ref> <oid>` on a symref:** git checks the old value against the referent's oid, so the symref-first ordering does what the plan says.
- **Stamp before create:** § "Retrospective Checkpoint Commit" stamps `j-` `Finished` before the commit that `create` requires, so at § 10.1 the `j-` gate normally passes.

**Findings**

1. **`verify` has no stated task resolution after the gate refactor** (Files to Modify, `checkpoints-branch-manager`; Decision 2). `create_gates` resolves the task once under `$top` and passes that result to `refuse_task_record_gaps`, so that routine's input changes. `verify` also calls `refuse_task_record_gaps` (today line 66, through `resolve_num($num)` on the main checkout), but the plan only says `verify` "ignores" the return value. It never says how `verify` gets the worktree-resolved task.
   - If `verify` keeps main-checkout resolution, the planned case "a task directory that exists only in the linked worktree passes every gate and sweeps" passes `create` and then fails § 10.3 `verify` with "has no task directory". The two would also disagree whenever the trees differ.
   - Fix: have `verify` resolve through the same `$top`-first routine (the resolution half of `create_gates`, without the subtask gate). Add a Step 4 test that `verify` passes in that worktree-only case.

2. **The `create` decline at § 10.1 leaves refs standing with no follow-up** (Supporting Changes, `retrospective-extras.md` § 10.1; Decision 2). `create` exits 0 on a `j-` decline and prints only `keepalive refs kept: task <num>: retrospective not Finished`. The planned § 10.1 text tells the model to act on "a sweep warning" that "names any refs left", which this line is not. The plan itself says a decline at 10.1 means a damaged or hand-edited status, and that nothing later catches leftovers for a top-level task. As written, that case passes silently.
   - Fix: have § 10.1 name the decline line explicitly as requiring the same action as a warning (fix the status and run `sweep` until it exits 0, or record the refs left in the results).

3. **The rule for when the `keepalive refs:` line prints has no stated input for tasks the walk does not audit** (Decision 3; status-aggregator bullet). The line prints for "a task that has refs standing or at least one review-run directory". The only enumerator the plan names is `phase_review_audit`, which runs per phase file. It does not run for a task whose phase set is undetermined, or for a phase marked `missing`.
   - For those tasks, nothing says how "has a review-run directory" is decided. An implementer may invent a second run-directory walk, which can follow a symlinked directory the walk has deliberately declined to trust, or may print `none` inconsistently.
   - Fix: state the input. For example, for a task with no audited phase the line depends only on refs standing, and no second run-directory enumeration is written. Pin it with the existing "phase set undetermined" Step 3 case plus its no-refs counterpart.

4. **Minor: a symref chain is left dangling and then invisible** (`sweep_refs` step 2). Symrefs are deleted before plain refs, but no order is given among the symrefs. With a hand-made chain under the prefix (`z → y → b`), deleting `y` before `z` leaves `z` dangling. Its delete then fails the old-value read, and `for-each-ref` skips it from then on. A later `sweep` therefore exits 0 with `z` still standing, which is the very failure the symref-first rule is there to prevent.
   - Hand-made refs only, and the symref-first ordering is an owner decision, so this is not a re-raise of it. Fix: either add the chain case to the existing `for-each-ref`-skips stated limit, or make the sweep re-list once after a failed symref delete.

```cwf-review
state: findings
summary: verify keeps finding the task through the main checkout while create and sweep move to the worktree, so a task that exists only in the worktree passes create and then fails verify; create's exit-0 "retrospective not Finished" line leaves keepalive refs standing with no follow-up step; when the walk prints the per-task keepalive line has no stated input for tasks whose phases it does not audit
```