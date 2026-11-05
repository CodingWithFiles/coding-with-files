<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303
     Window start: 60acc28fd0e8fcaf3d800d2a041d5d678463d414   Run key: 60acc28fd0e8-1792499416
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I checked the current plan against last round's robustness report and this round's changeset. I also read `closure_refusal` in /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm (lines 2825–2895), the `Cancelled` definition in /home/matt/repo/coding-with-files/.cwf/docs/workflow/workflow-steps.md (line 32), and the resume cases in /home/matt/repo/coding-with-files/t/migrate-v21-to-v22.t (around lines 182–208) and /home/matt/repo/coding-with-files/t/cwf-manage-update-end-to-end.t.

**Last round's finding is fixed.** FR8 now marks the phase `Cancelled`, which is the documented status for abandoned work. It forbids the off-record marker, closes the missing review with an owner waiver, and allows a tested code change if the gate refuses a waiver for a phase with no round. That change is likely to be needed: the waive route today takes `--round=<run-key>`, and a phase with no round has no run key to give it. AC1 now relies on the existing resume tests, and those tests exist. AC2 now names the existing format detection.

**New findings**

1. **No one is named to decide that a tree is abandoned (FR8, FR6, FR5, AC4).** FR8 applies to "an abandoned tree" but gives no test for it and no owner. FR6's owner approval is given once per *class of open item*, not per tree. A live tree that is part way through a phase is the same class of open item as an abandoned one. Calling it abandoned and marking it `Cancelled` would get it through the migration, which is exactly what FR8 forbids for `Finished`. AC4's exception would then accept the result.
   - Fix: make abandonment an owner decision for each tree. Record it in the FR5 list before any hand change, and have AC3/AC4 check it.

2. **The FR8 gate change is not clearly tied to the FR3 re-run or to the commit order.** The migrator calls the same closure check on every terminal phase that keeps review rounds. A change there is therefore migration behaviour, whether or not the plan calls it "migration code". Two things are left open:
   - FR3's "install, upgrade or migration code" does not plainly include a change to the closure gate in `TaskState.pm`, so the fresh-scratch re-run might be skipped after it.
   - The Constraints line requires hand changes to land before the commit that writes the migration record. So the `Cancelled` status, note and waiver must be accepted by the migrator's v2.1 closure check, not only by `cwf-set-status`. FR8 says "the closure gate", singular.
   - Fix: say that a closure-gate change counts for FR3, and that the waiver must clear the closure check both in `cwf-set-status` and in the migrator before migration.

Otherwise the plan is sound for robustness. The fixture states, the interrupted-run recovery, validate after every commit and the write-prompt rule all have acceptance checks.

```cwf-review
state: findings
summary: nothing says who decides a task is abandoned, so a live mid-phase task could be marked Cancelled to force it through the migration; and a closure-gate change for the waiver is not tied to the fresh scratch re-run or to the migrator's own closure check
```