<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 285
     Plan revision: 5e7206b3bdb437659c1c22d15c47abac6788074a   Run key: 5e7206b3bdb4-1790372795
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 TC-11 breaks: applied — Step 5.
- 2 FR4 red test cannot fail; FR10/FR7 missing: applied — Step 2 names the red assertion per FR and marks FR4's echo check as a guard.
- 3 name-sort ordering: applied — Step 6 walks layout files.
- 4 second lstat: applied — Step 3.
- minor TC-11b red between steps: applied — score assertion moved to Step 5.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/d-implementation-plan.md` (implementation).

**What I checked.** I read the plan's steps against the current code:
- `CWF::TaskLayout`: `resolve` and `compare`
- `CWF::SubtaskGate::_blocking_phases` and its POD
- `CWF::TaskState`: `state_done`, `state_achievable` and `_get_all_statuses`
- `status-aggregator-v2.1`: `list_v21`, `calculate_progress`, `get_workflow_status` and both renderers
- every consumer of `compare()->{missing}` (only the gate and `_get_all_statuses` read it, which confirms the design's claim)
- the existing tests that assert scores: `t/task-state.t`, `t/subtask-gate.t`, `t/phase-set-consumers.t`, `t/statusaggregator.t`

Most fixtures build full phase sets, so they are unaffected. The D5 warning condition ("score defined, at least one present file, list non-empty") matches exactly when D1 appends zeros, including the fresh-task and all-unparseable rows. Deleting the gate's `%skip` is sound: the present-loop guard could only fire for a name that lstat found absent.

**Prior lens review.** Its marker names robustness. It reviewed the design; the author dropped the cutover and applied the rest. None of its findings is re-raised here.

**Findings**

1. **An existing assertion breaks, and the plan doesn't name it.**
   - `t/subtask-gate.t` TC-11 (line 208) asserts `is(state_done($child), 100, 'state_done alone reports the partial child complete')`. The fixture is a chore child holding only `a-` and `f-`.
   - After Step 5 that value is 25: the four absent phases are counted as 0, and `b-` is exempt.
   - Step 3 and Files-to-Modify name only TC-11b for this file. The comments at lines 180–181 and 196–197 ("state_done returns 100 here", "`_get_all_statuses` skips absent files") go stale too.
   - Step 8's `prove -r t/` would catch the failure, but only after the fact, and the easy repair is to edit the number without rethinking the test.
   - Fix: list TC-11 in Step 3 or Step 5. Turn line 208 into a check that the score and the gate now agree (25, and blocked), and correct both comments.

2. **Step 2's FR4 red test cannot fail on the baseline.**
   - Baseline `list_v21` already leaves a symlinked phase name out (compare() puts it in `missing` as not-a-regular-file). So the target text is never read or echoed today, and "symlink target not echoed" passes.
   - The part of FR4's AC that is red today is "listed as missing at 0% with reason `not-a-regular-file`".
   - The plan's own list also leaves out two tests that do fail on the baseline: FR10 (one unparseable status gives 100 today, 25 expected) and FR7/D3 (a child holding only `a-task-plan.md` resolves v2.0 today).
   - Fix: say which assertion is expected to be red for FR4, and add FR10 and FR7 to Step 2. Otherwise a "red first" record can be written for a test that was never red.

3. **Step 6 orders the view by sorting names, not by the phase set.**
   - "Sorted by name (letter order = phase order)" relies on an invariant nothing enforces.
   - The gate deliberately ranks by `$cmp->{layout}{files}` ("Set order, not the order the two loops above happen to produce").
   - Fix: build `list_v21` by walking `layout->{files}` and skipping `exempt` names. That also drops the extra sort.

4. **Step 3 runs a second lstat for the exemption.**
   - For `b-requirements-plan.md`, "lstat fails" is exactly `reason eq 'absent'` from the lstat `compare()` has just done.
   - A second stat can disagree with the first if the entry changes in between. That case fails closed (the name stays missing), but two primitives for one fact is how the TC-27b class of bug returns.
   - Fix: key the exemption on the `absent` reason from the existing loop, and keep the comment explaining why lstat, not `-e`, is the primitive.

**Minor.** TC-11b's new assertion "`state_done` is 25" (Step 3) holds only once Step 5 is in, so the suite is red between those two steps. Either note that, or move the TC-11b score assertion to Step 5.

```cwf-review
state: findings
summary: the subtask-gate TC-11 assertion that a partial child scores 100 will break and is not in the plan; the FR4 red-first test cannot fail on the baseline while the FR10 and FR7 red tests are left out; the per-phase view is ordered by name-sort rather than by the phase set; the exemption re-stats a file compare() has just classified
```