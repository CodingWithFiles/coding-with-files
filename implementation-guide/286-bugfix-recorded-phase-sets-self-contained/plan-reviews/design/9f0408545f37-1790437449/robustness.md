<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 286
     Plan revision: 9f0408545f37f546a67aad56a9ce15b90ac25b52   Run key: 9f0408545f37-1790437449
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 header-missing escape / mutation / read-back: applied — the set comparison runs for every `recorded` phase set whatever its `type_state`; the backfill never calls `phase_set_record_set` on a recorded doc; fixtures added.
- 2 early returns: applied — `type_state` is computed before them and defined on every path; a header with no Task Reference is tested.
- 3 dotted number compare: applied — `eq` on strings; 275.1 vs 275.10 is tested.

I reviewed the robustness of `/home/matt/repo/coding-with-files/implementation-guide/286-bugfix-recorded-phase-sets-self-contained/c-design-plan.md` (design, round 3). There is one blocking finding: a plan file whose type header is missing escapes the history comparison and can have its recorded phase set rewritten.

**Last round's findings.** The marker in the prior-round report names the robustness lens. All five of its findings are applied in the current file:
- the dangling-link existence test (D1);
- the cross-type phase-letter check, and zero pool links reading as undetermined (D1a);
- the D5 token table, including `no-commits`, and a refused working copy counting as `approvals-uncommitted`;
- `from_type` on approvals, with both types shown when approving a type change;
- `--topo-order` on the history log, with the merge limit stated.

Both requirements-phase robustness findings (the header edge cases, and deciding `type-changed` first) are carried into D1's header reader and D3c. I have not re-raised any of these.

**What I checked this round.** The new material is the recorded type header (`**Task**: <num> (<type>)`, D1, D1b, D3c, D8). I read `CWF::WorkflowFiles::recorded_phase_set`, `CWF::TaskLayout::resolve`, `record_candidate` / `_record_candidate`, `CWF::TaskState::phase_set_record_set`, `.cwf/scripts/migrations/record-phase-sets`, and `parse_dirname` / `task_type_of` in `CWF::TaskPath`. I also measured the repository's plan files:
- 244 have exactly one header line, all in the strict form, subtasks (`275.1`) included.
- 46 have none. All 46 have an H1 on line 1 and a recorded `**Phase Set**` line.

**Findings**

1. **A missing type header lets a narrowed record skip the history check, and the migration would rewrite phase sets that are already recorded.** (D1 "Header reader", last bullet; D5 scope; D1b migration; D8.)
   - D1 says `record_candidate` treats a missing header like a missing phase set, so the task becomes a `candidate`, not `recorded`. D5 and D3c run the set comparison only on `state eq 'recorded'`.
   - But `resolve` still accepts the phase-set record when the header is absent (it falls back to the directory type).
   - **Fail-open:** delete the header line and narrow the Phase Set. The status path uses the narrowed set. The type check (D3c) passes because the directory type is unchanged. The set comparison is never run. The only trace is the Task-285 "unrecorded" line, which is not a violation. This is the same class of hole the previous security round closed for delete-and-re-add.
   - **Mutation hazard:** `record-phase-sets` sends every candidate to `phase_set_record_set` with `names` = present files ∩ resolved set (`_record_candidate`, `.cwf/lib/CWF/TaskLayout.pm` around line 329). That writer replaces an existing `**Phase Set**` line. So for any of the 46 legacy docs missing a phase file, `--write` silently narrows its recorded set.
   - **Run failure:** that script's read-back (`record-phase-sets` line 177) requires `state eq 'recorded'`. That cannot hold while the header is still absent, so the run stops with `EX_WRITE` on the first legacy doc unless the header is written first. The plan does not specify that order.
   - **Fix:**
     - Keep the phase-set state independent of the header. `record_candidate` stays `recorded` when the phase set is recorded, and reports the header state as a separate field.
     - Run the set comparison on every task whose record `resolve` would use, whatever its header state.
     - The header backfill (D1b) is a separate action that never calls `phase_set_record_set` on a doc that already has a phase set.
     - Add fixtures:
       - header deleted with the phase set narrowed → narrowed violation;
       - a legacy doc with a recorded phase set and a missing phase file → backfill writes only the header, and the Phase Set line is unchanged.

2. **`recorded_phase_set` has several early returns with no header result defined.** (D1 "Header reader".)
   - Today it returns early for an absent file, an unreadable or undecodable file, a cut-short section, and `no-section`.
   - The plan adds `type_state` "in the same single read" but does not say what those paths return.
   - A plan file with a valid header but no `## Task Reference` (`no-section`) still matters to D3c's type comparison and to the migration's `absent` test.
   - **Fix:** state `type_state` for every return path, and compute it before the `no-section` / cut-short returns.
   - Add a case: header present with no Task Reference section.

3. **The header-number match has no stated comparison.** (D1, "`type_num` must equal `parse_dirname`'s number".)
   - Numbers are dotted strings (`275.1`). A numeric `==` treats `275.1` and `275.10` as equal, and `01` and `1` as equal.
   - **Fix:** say `eq` on the captured strings, and add a `275.1` vs `275.10` test case.

The rest of the design holds up for robustness: the status path makes no history-check git call, the check never throws, the approvals store fails closed and only the committed copy counts, and environment limits are reported rather than failing validate.

```cwf-review
state: findings
summary: a plan file missing its type header still has its phase set honoured on the status path but is excluded from the history comparison, so deleting the header plus narrowing the set evades validate; the migration would also rewrite already-recorded phase sets for such docs and fail its own read-back; header result undefined on the reader's early returns; dotted task-number match needs string comparison
```