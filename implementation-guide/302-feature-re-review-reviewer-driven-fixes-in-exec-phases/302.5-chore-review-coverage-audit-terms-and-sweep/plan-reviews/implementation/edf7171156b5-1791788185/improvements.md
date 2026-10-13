<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 302.5
     Plan revision: edf7171156b575748c95f4e75190133442a25e6a   Run key: edf7171156b5-1791788185
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — `cwf_ref_patterns` croaks on an invalid task; the unreachable `@p == 2` guard and its test are gone; the per-ref prefix check stays.
- improvements-2: applied — `round_records` stores `round_shape`'s value directly; `latest_end` refuses `evidence-free` as it refused `none`.
- improvements-3: applied — the content marker comes from the `j-` record alone; the audit lists no refs and `no keepalive ref` is dropped, with the trade-off recorded.

**Improvements review: 302.5 `d-implementation-plan.md` (implementation)**

**What I read.** I read `a-task-plan.md` and `b-requirements-plan.md` in full. `c-design-plan.md` is absent from the enumeration, which matches the phase set in `a-`: a chore has no `c-`. From the parent I read only the given ranges: `b-` FR11–FR13 (L189–208), `c-` D-H and the Component Overview (L363–405), and `e-` § 302.5 (L200–214). I did not open the three `plan_source_history` artefacts, because none of my findings depends on history. Code I checked: `TaskState.pm` (`phase_round_records`, `_phase_runs`, `finding_resolution_refusal`, `third_round_refusal`, `latest_end` L1759–1760), `security-review-changeset` `round_records` (L1424–1449), `checkpoints-branch-manager` (whole), `TaskPath.pm` (`validate`, `cwf_ref`, `parse_branch`), and `security-review.md` L340–380.

**Input inconsistency.** You passed `prior_round_lens_review: none — first round on this plan file`. The plan file disagrees: it already holds a completed implementation round, run key `75e34823f69b-1791787904`, with an Improvements `findings` summary and an owner Re-review record. So this is not the first round on the file, and I could not check last round's report against the plan. Going only by the summary embedded in the plan, all four of last round's points look applied:
- one fixed listing per walk;
- a croak instead of a third return shape;
- the git-only test moved to the parent's `j-`;
- `security-review-changeset` added to the file list.

**Findings**

1. **The "invalid task" branch in the sweep can never run, and its Step 4 test cannot reach it** (Files to Modify, `checkpoints-branch-manager` item 2, and the matching Step 4 case).
   - `create` only reaches the sweep when `parse_branch` returns a number. `parse_branch` already matches `$TASK_NUM_RE` (`TaskPath.pm` L1208), and `refuse_task_record_gaps` then also requires a resolved task directory.
   - A branch whose number is invalid never reaches the sweep. The planned test "with an invalid task number, nothing is listed or deleted" therefore tests `parse_branch`, not the guard.
   - The per-ref prefix check before each delete (item 4) already stops any ref outside the task's prefix from being deleted, even if a listing were unscoped.
   - **Do:** have `cwf_ref_patterns` croak on an invalid task, since its one caller has already validated the number. Drop the `@p == 2` guard, the `keepalive refs kept: invalid task` message and that end-to-end test. Keep a croak unit test in `t/taskpath.t`, and keep the prefix check as the safeguard at the point of deletion.
   - **Trade-off:** this loses one of three overlapping guards on a destructive path. The two that remain (validated input and the per-ref prefix check) are the ones that actually execute.

2. **`round_records` maps `round_shape`'s value back to `none` for no reason** (Primary Changes, the `round_shape` bullet: "keeps `terminal|partial|none` for `latest_end`, mapped from `round_shape`").
   - `latest_end` only tests for `eq 'terminal'` and `eq 'partial'` (`TaskState.pm` L1759–1760). Any other value, `evidence-free` included, is already not accepted.
   - **Do:** store `round_shape`'s value directly in `$r{round}`. That is one shared rule with no translation table. Behaviour does not change; `t/latest-end.t` uses `'none'` only as a fixture value.
   - **Alternative:** leave `security-review-changeset` alone this subtask. That saves a hash-recorded edit and a hash refresh, at the cost of keeping a fourth copy of the "every lens terminal" rule as literal tokens (R3 against R4). I'd make the direct switch rather than add a mapping.

3. **The per-round content marker needs a git listing in the status walk, but the requirement only needs `j-` status** (Decision 3; the `status-aggregator-v2.1` bullet; Step 3 cases "failed listing" and "`no keepalive ref`").
   - FR1, D-H and the `a-` success criterion ask only that swept content reads as swept, not as an error.
   - The planned audit never resolves trees (that is step 0's job), so it cannot raise an error on swept content anyway. `content swept` can therefore come from the walk's existing `j-` record alone: `j-` reads `Finished` means the content is swept.
   - What the listing adds is `no keepalive ref` before `j-`. That is a keepalive-failed round or a ref deleted by hand. The first is already reported when it happens (`# note keepalive-failed`, plus a warning from `security-review-changeset`, `security-review.md` L367). Its consequence also shows later as step 0's `tree-absent`.
   - **What dropping the listing removes:** the only git spawn in an audit the plan otherwise keeps git-free, the failed-listing branch, the `cwf_ref` lookup per round, two Step 3 cases, and part of the glossary and `retrospective-extras.md` caveats.
   - **Cost:** `content swept` would also be claimed for a ref the sweep failed to delete. The sweep warns about that at the time and names the ref. The plan already accepts the same inaccuracy for a ref that was never written, and only the hand-deleted-ref signal before `j-` is lost.
   - **Do:** either make that trade, or record why `no keepalive ref` is worth a spawn on every walk. Nothing in FR11 or D-H requires it.

Everything else is already small:
- The audit reuses `_phase_runs` and `resolutions_read`.
- There is no new glossary test; the `SectionRefs` `_slugs` check is a one-off in `g-`.
- The sweep sits in the existing `create` gate rather than a new helper.
- The three retirements reuse `backlog-manager`.

```cwf-review
state: findings
summary: the keepalive sweep's invalid-task guard can never run because the branch parser already validates the number; the round-shape change maps values back to "none" for no reason; the per-round "swept" marker could come from retrospective status alone without listing refs in every status walk
```