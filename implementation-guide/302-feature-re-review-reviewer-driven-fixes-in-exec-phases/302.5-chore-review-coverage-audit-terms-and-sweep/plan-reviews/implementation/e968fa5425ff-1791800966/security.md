<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Plan type: implementation   Task: 302.5
     Plan revision: e968fa5425ffd425730094d4fc8b86d74ac9697b   Run key: e968fa5425ff-1791800966
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied [old code: the literal prefix dates from r6; raised as a side note in r20] — anchored `\Arefs/cwf/\Q$task\E(?:\.[1-9][0-9]*)*/`; `302.backup` and `302.x/k` are refused; tested.

Security review of the implementation plan at /home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/d-implementation-plan.md

I left the six owner decisions alone. I checked the following and found them sound:
- **Sweep spawns:** git is run in list form through `capture_git`, with hooks off (`core.hooksPath=/dev/null`). Deletes use `--no-deref`, so a hand-made symref cannot take out its target branch. Each delete carries the listed oid as the old value, symrefs go first, and nothing is deleted after a failed listing.
- **Order:** the sweep only runs once `j-` is exactly `Finished` (checked by lstat, in this worktree) and the task is committed. The subtask gate now also reads the worktree.
- **Fixed decline line:** it contains no model-written text.
- **Printed walk output:** it contains only closed-set tokens, counts, run keys and backlog UIDs. I checked `resolutions_read`: each line must match `$RESOLUTION_LINE_RE` before its UID is kept (`.cwf/lib/CWF/TaskState.pm` ~1382).
- **Audit failures:** `eval` is judged on its success flag, and a failure prints a fixed token, never the error text.
- **Manual command in the doc:** the rewrite gains `--no-deref` and the hooks-off setting.
- **What the doc says the sweep leaves:** objects, pushed refs and bundles are stated.

Finding:

1. **The literal prefix test deletes more than the plan says it ever will.** The plan's own rule (Goal, "Not in this subtask") says the sweep "never deletes a ref outside `refs/cwf/<task>/` and `refs/cwf/<task>.*/`". `ref_in_task` (Files to Modify, `TaskPath.pm` bullet) instead accepts anything starting with `refs/cwf/<task>.`. For task 302, that includes:
   - a leaf ref with no slash, such as `refs/cwf/302.backup`;
   - a ref whose first part is not a task number, such as `refs/cwf/302.x/…`.

   The sweep would delete both. The doc's manual pattern `'refs/cwf/<task>.*/*'` does not match the leaf ref, so the walk's count, the sweep and the doc command would disagree on it. The real producer (`cwf_ref`) only ever writes `refs/cwf/<task>/<key>`, so only hand-made refs are affected and the harm is small. Even so, this is the scope check of a destructive operation, and the code should match the stated rule.

   Fix: accept `refs/cwf/<task>` followed by zero or more `.<n>` parts and then `/`, where each `<n>` follows the `$TASK_NUM_RE` part rule. A quoted, anchored regex built from `$TASK_NUM_RE`'s own pieces does this without the unquoted-dot problem the plan is avoiding. Add two Step 1 cases to `t/taskpath.t`: `refs/cwf/302.backup` and `refs/cwf/302.x/k` are both refused for task 302. If the wider prefix is what you want, change the stated rule and the doc's manual pattern to match it instead.

```cwf-review
state: findings
summary: the keepalive-ref sweep's literal "task number plus dot" prefix also deletes hand-made refs such as refs/cwf/302.backup or refs/cwf/302.x/…, which the plan's stated boundary (task prefix, then a dotted descendant, then a slash) promises never to touch
```