<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 344
     Window start: e38789166b0e4f702f736dccd066d6e92a10510e   Run key: e38789166b0e-1798293740
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; both test files join the list, and one shared fixture makes a parent whose planning is closed. Corner case: letting a parent with no commits pass would spare the fixtures, but opens the check (Correct)

I read the plan, the design, the changeset and both earlier robustness reports. I checked the plan against `SubtaskGate.pm`, `workflow-manager.d/control`, `template-copier-v2.1`, `TaskStack::create_allowed`, `Seal::phase_close_state`, `WorkflowFiles::task_reference_locate` and the tests that create subtasks. I ran no experiment, so conclusions about the code come from reading it. I did not open the source histories, because the finding does not turn on them.

All three of last round's findings are fixed in the current text:
- **Parent with no record:** the check now comes first in Step 4 and in the "Code Changes" block. A damaged or unfilled record counts as a record there.
- **Phase set that cannot be determined:** Step 2 gives it one fixed cause before the loop. Step 4 asks the owner.
- **Reason with nowhere to go:** a missing `a-` template, or one with no place for the line, stops the creation in `main` before the directory is made. `task_reference_locate` does return the `insert` and `cut` that the plan relies on.

These parts are also sound:
- Exit 5 comes after the stack check and before any write.
- A phase or a branch lookup that cannot be judged fails closed.
- `format_blocked` keeps today's text unchanged for children in this checkout, so the existing message tests still hold.
- A planning phase with no file or no commit is not closed by `phase_close_state`, so it counts as open.

One minor gap remains, in the list of tests to change.

## Findings

1. **Two test files that create subtasks under an unplanned parent are missing from the plan**

   Where: "Files to Modify", "Recorded hashes and tests". It gives the "parents whose planning is closed" change only to `t/template-copier-stack.t` and `t/template-copier-branch.t` (with the gate and `control` tests).

   Two more tests create a subtask, expect exit 0, and use a parent whose planning is not closed:
   - `t/template-copier-collision.t`, subtest "a new task, and a subtask of it, are at the pool version" (lines 109-118). It creates task 7 and then 7.1 at once, with no planning phase finished or committed.
   - `t/template-copier-base-path.t`, subtest "subtask under a default parent: created" (lines 82-88). Its parent has only an `a-` file, with no status.

   With Step 3 in place both get exit 5. Step 6's full suite would show it, but only at the end and outside the planned files. The quick repair at that point would be to pass a reason file. That would make both tests cover the out-of-order path and no longer plain creation.

   Fix: add both files to the list, with the same change: a parent whose planning is closed. One shared fixture for such a parent would serve all four copier tests.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: Two existing copier tests (identifier collision and base path) create a subtask under a parent whose planning is not closed and expect success; the new creation order check will refuse them, and the plan does not list them as files to change.
```