<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 284
     Plan revision: f80147569a03933f861ba09185437974e05be122   Run key: f80147569a03-1790356712
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (edge-case tests have no home): applied — Step 5 enumerates them, with the object-removal method for Check 9's failure.
- 2 (-1/-2 reported as exit codes, detail dropped): applied — `git_failed` formats fork failure, abnormal exit and exit code, using `$detail`.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/d-implementation-plan.md` (implementation)

The predecessor report is marked robustness and reviewed `c-design-plan.md`. Its findings 1 and 2 are applied in this plan: the query uses `refs/heads/main`, and the first line is cited only if it is full hex, with cannot-tell wording otherwise. Finding 3 was rejected with a stated reason (out of scope, recorded in BACKLOG), so it is not re-raised here.

What I checked:
- The After shape against the current `.cwf/scripts/command-helpers/task-workflow.d/delete`, Checks 7–9 and cleanup A–F.
- The shape against `capture_git`'s contract in `.cwf/lib/CWF/Common.pm:340-430`.
- The existing tests that invoke delete: `t/task-workflow-delete-stack.t` and `t/taskstack-hook.t` K5. Both fixtures create a `main` branch and commit the task directory only on the task branch. So the hoisted Check 8 finds no history for them and continues, and AC3 (stack test unedited) holds.

The three-way outcome fails closed on every path:
- A non-zero exit or a -1/-2 return refuses.
- Empty output, or a first line that is not a sha, gives the cannot-tell refusal.
- A path outside the top refuses.
- A missing `refs/heads/main` exits 128 and refuses.

Replacing the Check 9 pipe with a capture checked for its exit status closes the silent empty read.

Findings:

1. **The edge-case tests the design says are "closed and tested" have no home yet.** (Step 4; Supporting Changes, `t/task-workflow-delete-merged.t`)
   - Step 4 says only "FR2–FR5 cases", and `e-testing-plan.md` is still an unfilled template.
   - The design commits to these cases, and nothing in this plan carries them:
     - a tag named `main` on an older commit (the fail-open that `refs/heads/main` closes);
     - a task directory whose realpath is not under the repository top (the not-inside-repo refusal);
     - a missing `refs/heads/main` (exit 128, cannot tell);
     - Check 9's new non-zero-exit refusal.
   - None of these is an FR1–FR5 happy path, so they are the likeliest to be dropped when the test plan is written.
   - Fix: list them in Step 4, or add a line saying `e-testing-plan.md` must enumerate them.
   - Check 9's failure is hard to trigger after the baseline `rev-parse --verify` passes, so name how to do it, for example by deleting the task-branch tip's object from the fixture.

2. **Fork and signal failures are reported as "exited -1/-2", and `$detail` is dropped.** (After shape, both `$cannot->("git … exited $code")` calls; Step 3's "refuse with the exit code")
   - `capture_git` returns -1 (fork failed, `$!` in `$detail`) and -2 (signalled or close failed, the signal number in `$detail`).
   - The refusal still fails closed, but "exited -2" hides the cause. The design-round security finding asked for exit code *and* detail, so that a missing ref, a corrupt repository and a fork failure can be told apart.
   - Fix: take the third return value and say "could not run git ($detail)" for -1, "git killed by signal $detail" for -2, and "exited $code" otherwise. Apply this to all three calls: rev-parse, rev-list and Check 9's log.

Nothing else found. The hash refresh, the pre-refresh history check and the mode restore follow `hash-updates.md`.

```cwf-review
state: findings
summary: tests for the fail-open and cannot-tell cases the design says are closed (tag named main, task dir outside repo top, missing main ref, Check 9 git failure) are not planned anywhere yet; fork/signal failures are reported as "exited -1/-2" with the cause discarded
```