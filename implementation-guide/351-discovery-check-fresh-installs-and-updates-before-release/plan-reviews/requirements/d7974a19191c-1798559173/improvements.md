<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 351
     Window start: d7974a19191cc52a98a85a8df8912dcb40cbd1a8   Run key: d7974a19191c-1798559173
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; the trial's v2.1 tasks come from v1.1.257, the last tag whose templates are v2.1, and AC4 requires the migration's report to list both as v2.1 before it writes. This reverses improvements-4 of round 1 as far as it named v1.1.307's own helpers.
- improvements-2: applied — minor; the clause about a typed confirmation is deleted and the real reason given. This reverses improvements-3 of round 1's reason, not its route.

## What I checked

- **Prior plan context**: `a-task-plan.md` read in full.
- **Previous round**: my lens's report read in full; its marker names this lens. All five findings are applied in the current file. Two of them gave poor advice on the migration, corrected below.
- **Changeset**: read in full, as context only.
- **Source history of `phases.md`**: not read beyond its size (993 lines). The plan cites that file only for status values, and nothing here turns on it.
- **Codebase**:
  - `INSTALL.md` lines 1-246 and 505-789
  - the phase templates and `scripts/install.bash` at the tags `v1.1.183`, `v1.1.257` and `v1.1.307`, by grep
  - the migration script's item planning and its documentation
  - Task 313's design D1-D5, and its testing and retrospective records by grep
  - the related `BACKLOG.md` entries
- No trial was run.

**Problem in one sentence**: before a release, find out whether the documented installs, and updates from recent releases, leave a working CwF and the user's own work intact, without touching anything real and without pushing or tagging.

**Moving parts**: four installs, two updates, one before/after comparison, one migration, one fault record.

**Is it more complex than the problem?** Only FR4 goes beyond it. The plan says so, and the owner was asked and struck nothing, so I do not propose cutting it.

**Reuse**: Task 313's method fits, and its known costs are small here. But 313 hand-built its v2.1 task because its starting release already made v2.2 ones (its design, D3). The plan reuses the method without that step, which leads to finding 1.

## Findings

1. **The migration trial would have nothing to migrate**

   - **Where**: FR4, AC4, FR3's two tasks, and the constraint "tasks made by the installed release's own helpers".
   - **What is wrong**:
     - `v1.1.307` already creates v2.2 tasks: its phase templates say `Template Version: 2.2`. The change came with Task 302.
     - The migration reports such a task as `already v2.2` and changes nothing.
     - "Clean migration" would then pass without testing anything: no v2.1 task left, no unlisted change, and an open task that still continues. The owner would be told step 7 works when it never ran.
     - "Cost: small once FR3's tasks exist" is wrong for the same reason.
     - My previous finding 4 suggested making the tasks with `v1.1.307`'s helpers. That advice was wrong.
   - **What to do**: make the `v1.1.307` trial's tasks with `v1.1.257`, the last tag before that release. Its templates say 2.1, and its installer supports file copy. Two ways, both keeping the owner's choice of starting releases:
     - Smaller: create the finished and open tasks in a scratch `v1.1.257` install, then commit their directories into the `v1.1.307` project before its update.
     - More realistic: install `v1.1.257`, create the tasks, update to `v1.1.307`, then run the FR2 update. This is how a real `v1.1.307` user comes to hold v2.1 tasks. It adds an update that is not itself under test, and a fault there would need separating out.
   - I would take the smaller one. Also:
     - Require in AC4 that the migration's report lists both tasks as v2.1 before `--write`, so an empty run cannot pass.
     - Correct the cost line and the "own helpers" constraint.
   - **Trade-off**: one more scratch install, against a trial that otherwise proves nothing. If that is not worth it, dropping FR4 is the owner's decision. Leaving it as written is the worst option.

   Grade: Correct, important

2. **FR4 steers around an owner confirmation that can no longer happen**

   - **Where**: FR4, "needs no typed confirmation from the owner".
   - **What is wrong**: the migration script's own documentation says it raises no closure items since Task 324, and that the owner-confirmation step cannot be reached. The backlog entry "Remove the unreachable migration closure-waiver branch" says the same. My previous finding 3 raised this as a live concern, and that was wrong.
   - **What to do**: delete the clause. Keep "the open phase is finished under v2.1 first", with its real reason: a reviewed phase that has started but is not finished is an open item, and `--write` refuses the task until it is finished or the task is excluded. The finishing has to be done with the v2.1 release's helpers, which the scratch `v1.1.257` install from finding 1 supplies.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the v2.1 to v2.2 migration trial is empty because release v1.1.307 already creates v2.2 tasks, so it would pass untested; make its tasks with v1.1.257, the last tag before it, whose templates are still v2.1
```