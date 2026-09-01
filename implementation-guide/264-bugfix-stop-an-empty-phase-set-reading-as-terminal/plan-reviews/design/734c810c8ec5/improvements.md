<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 264
     Plan revision: 734c810c8ec5a6d36d9044c22c5c1a947bddcf9e   Run key: 734c810c8ec5
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- F1 the wrapper alternative, and the 30 uncounted test call sites: applied, and it changed the design. This finding pulled directly against the security and robustness reviewers, who required the `determined` hinge to be test-reachable and to sit below the three backend-direct consumers. Both positions are satisfied by placing the hinge one layer lower than either proposed: `CWF::WorkflowFiles::phase_set_from_dir($templates_dir, $type)`, directory-taking. The producer, both `get_workflow_files`, `TemplateRefs` and all ~30 test sites are then untouched (this reviewer's saving), while the hinge is executable against a temp tree and covers all eleven consumers (the other two reviewers' requirement). The reviewer's strongest point is kept verbatim in D2: preserving TemplateRefs by not touching it beats preserving it by argument.
- F1 belt rule restated as a presence check on `get_workflow_files`: applied — materially more reliable than "mentions phase_set and also mentions determined", which any mention anywhere satisfies.
- F2 the self-contradiction on the three backend-direct consumers, and the v2.0-sniff behaviour change: applied. The "only function any consumer calls" sentence is deleted, and the reason the two v2.1-only helpers must NOT be routed through the seam is now stated — the `-f f-implementation-exec.md` sniff would resolve an in-flight v2.1 task to the v2.0 static set. That was a real behaviour change hiding inside a tidy-up.
- F3 weigh bare `undef`: applied — D1 now records why it loses (`defined $set` is textually indistinguishable from the emptiness guard being abolished, so the belt rule could not tell converted from unconverted).
- F4 OD-5 still open; `determined => 1, files => []` representable: applied — the invariant is written into the contract and made structural by the `@names ?` hinge. OD-5 is answered: empty and undeterminable are the same value, so a legitimately-empty phase set is not a representable state.
- F5 `central-template-pool.md:74` also goes stale: applied — Constraints now names both bullets.
## What I read

Read in full: the design plan under review, `a-task-plan.md` and `b-requirements-plan.md` (both declared written), and the predecessor improvements report at `plan-reviews/requirements/46c6c4c8b7ce/improvements.md` — its marker names my lens, so I used it. Nothing in the closed list resolved outside the repository root.

Codebase confirmation for everything I assert below: `.cwf/lib/CWF/WorkflowFiles.pm:195-256` (the producer, its three empty-list returns, and the comment at `:225-229` stating those are the only ones), `.cwf/lib/CWF/WorkflowFiles/V21.pm:50-89` (the non-settable `$TEMPLATES_DIR` and its recorded rationale), `V20.pm:100`, `.cwf/lib/CWF/TaskState.pm:293-314`, `.cwf/lib/CWF/SubtaskGate.pm:125-229`, `.cwf/lib/CWF/Validate/TemplateRefs.pm:95-130`, `.cwf/lib/CWF/Validate/PerlConventions.pm:48-78` (`@SCAN_ROOTS`, `_check_file`), `status-aggregator-v2.1:85-124`, `context-inheritance-v2.1:175-190`, and `.cwf/docs/abstractions/central-template-pool.md:62-82`.

I did not consider proposing that the eleven-site conversion be narrowed — the owner named it ("convert all the callers…"), so it is goal, not means. The premise is sound: the gate really does read an undeterminable set as terminal, and the fix should be built.

## Findings

**1. The discrimination can live at the seam alone; reshaping both version backends is the largest avoidable part of this change — and D2's cost is understated by an order of magnitude.**

D2 renames and reshapes three accessors. The design counts the cost as "eleven consumers, eleven hash-recorded files". The tree says otherwise: `get_workflow_files` and `expected_files` are called at **30 further sites in `t/`** — `t/workflowfiles-v21.t` (15), `t/workflowfiles-v20.t` (11), `t/subtask-gate.t:46`, `t/checkpoint-anchor.t:765`, `t/lib/CWFTest/Fixtures.pm:45`, `t/security-review-changeset.t`. Every one breaks under the rename, on top of the return-shape rewrite FR7 already concedes. None of this appears in the design's Constraints or Decomposition Check.

Named alternative, and it is not invented — it is `a-task-plan.md`'s own producer chain read the other way: leave `template_phase_entries`, `V21::get_workflow_files` and `V20::get_workflow_files` exactly as they are, and give each backend a four-line sibling `phase_set` that wraps its existing accessor:

```
sub phase_set { my $f = get_workflow_files($_[0]);
                return @$f ? { determined => 1, files => $f }
                           : { determined => 0, files => undef }; }
```

The mapping "empty ⇒ undeterminable" is exact today and confirmable, not assumed: the empty return has exactly three producers, `WorkflowFiles.pm:225-229` states outright that they are the only ones, and the duplicate-letter path deliberately returns the full set rather than an empty one.

What drops out: `WorkflowFiles.pm` is not edited at all; the producer tests keep their assertions, so FR7's accepted collateral disappears; the 30 test call sites keep compiling; and — the one that matters most — **`Validate::TemplateRefs:110-111` needs no edit whatsoever**. Under the design as drawn it must be touched purely to follow a rename, on the one consumer FR6 explicitly exempts and whose fail-closed `die` the requirements go out of their way to protect. Preserving it by not touching it is stronger than preserving it by argument. That takes the hash-recorded file count from eleven to nine.

The trade-off, stated rather than hidden: this keeps the ambiguous accessor alive, so D2's strongest claim — "there is no longer an ambiguous accessor to reach" — is given up for the two backends. It is *not* given up at the seam: `TaskState::expected_files` → `phase_set` is still an `@EXPORT_OK` rename and still fails at compile time for the eight importers, which is where eight of the eleven sites are. The three backend-direct sites lose their run-time "Undefined subroutine" tripwire; the D2 belt rule covers them instead, restated as "a file outside `TaskState.pm` and `TemplateRefs.pm` calling `get_workflow_files`" — a *presence* check on a fixed name, which is materially more reliable than the design's proposed check that a file mentioning `phase_set` also mentions `determined`, since the latter is satisfied by any mention anywhere in the file. Same walker, same gate, no extra branch.

I weighed this against D2 as written and judge the alternative better here because the churn D2 buys its guarantee with is real and undisclosed, and because the guarantee is only partial anyway — the design still needs the belt rule for the "converted but ignored the flag" case, so both mechanisms are being paid for regardless.

**2. The design contradicts itself on how the three backend-direct consumers reach the set, and the resolution has a behaviour change in it.**

Component Overview says of `TaskState::phase_set`: "This is the only function any consumer calls." The per-consumer table then routes `status-aggregator-v2.1:94`, `context-inheritance-v2.1:183` and `TemplateRefs:110-111` through the version backend, as they do today. Both cannot be true, and the choice is not free: `TaskState::phase_set` sniffs the version with `-f "$task_dir/f-implementation-exec.md"` (`TaskState.pm:311`), so a v2.1 task directory that has not yet reached the f- phase resolves to the **v2.0** static set. Those two scripts are v2.1-only and hard-call V21 today; routing them through the seam silently changes which phase set they report for every in-flight v2.1 task. State explicitly that they call `V21::phase_set`, and delete the "only function any consumer calls" sentence.

**3. D1 closes OD-1 without weighing OD-1's own cheapest option.**

`a-task-plan.md` OD-1 lists four shapes; the first is bare `undef`. D1's rationale rejects only "a companion predicate beside the existing list return". `return undef` satisfies AC7 identically (one scalar, same in both contexts), gives the same loud deref failure D1 wants, and needs no hash. It should still lose — the D2 belt rule needs a greppable `determined` token, and `defined $set` is textually indistinguishable from the emptiness guard this task exists to abolish — but that argument is load-bearing for D2 and is currently unwritten. One sentence in D1.

**4. OD-5 is still open, and this contract has a representable state no disposition covers.**

`a-task-plan.md` OD-5 asks whether a legitimately-empty phase set is a real state and says "leaving it unstated is not" acceptable. Neither `b-` nor `c-` answers it. The design's Interface Design leaves `determined => 1, files => []` representable, and the per-consumer table has no row for it — `_blocking_phases` would pass such a child as terminal, i.e. the original defect, reachable through the new contract. Add one line to the contract block: `determined => 1` never carries an empty `files`. It is already asserted in-tree by `t/workflowfiles-v21.t:69` ("all supported task types return non-empty") and `:59` (every type includes `b-requirements-plan.md`), so this costs a sentence and no new test.

**5. The documentation scope in Constraints is one bullet too narrow.**

FR8/AC9 and the design's Constraints scope the `central-template-pool.md` edit to the "Where it leaks" entry at `:66-70`. A second bullet at `:72-78` names `CWF::TaskState::expected_files` by its current name; under D2 it goes stale in the same commit. Widen the stated scope to both bullets.

## Sound as written

D3 (one scoped `eval` at the seam rather than eleven), D4's refusal of a settable `$TEMPLATES_DIR` against the recorded `V21.pm:60-62` rationale, and the decision to state D4's limit rather than gloss it are all the smaller of the options available, and I would not change them. I also weighed cutting the D2 belt rule entirely as an unneeded component: it survives, because `SubtaskGate` is a consumer that called the accessor and ignored the emptiness, so the hazard it guards has already materialised rather than being speculative.

```cwf-review
state: findings
summary: the discrimination can be added as a wrapper at the seam instead of reshaping both version backends, which would leave the producer, its tests, 30 test call sites and the deliberately fail-closed template validator untouched; the rename's cost across the test tree is not counted anywhere in the plan
```