# finished task never leaves the task stack - Plan
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Baseline Commit**: 4aaa83d9cf1060e59af61870b7cf513f4371fcf7
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Fix the BACKLOG entry "a finished task never leaves the task stack, and one stale entry
makes task inference permanently inconclusive" (BACKLOG.md, identified in Task 275.1).

**Why (intent):** `.cwf/task-stack` is read by `task-context-inference` as current-task
evidence (the `state` signal, weight 85), and correlation must be unanimous for a
conclusive result. Nothing pops a task when it finishes, so one stale entry forces
`current: inconclusive` for every later task until someone pops it by hand. Every skill
that relies on inference to resolve the task when no task number is given is degraded.
Reproduced live when this task was planned: the stack holds 259, 275.1 and 275.2, all at 100%, and inference
for task 283 on its own branch returned `inconclusive` with candidates `275.2,283`.
The owner is clearing user-friction items before a release.

**Explicit request:** "`A finished task never leaves the task stack.`; ok, let's fix
this". The backlog entry names two defects:
1. A finished task left on the stack corrupts task inference.
2. `state-tracking.md` documents the `state` signal with the wrong file
   (`.cwf/current-task`) and the wrong format (bare number, not dirname).

**Owner direction (design review, superseding the backlog's reader-side preference):**
"the stack is supposed to be like a stack on a CPU; it is **always** supposed to be
correct with **ONLY** what is supposed to be on there, nothing more, nothing less."
"The workflow itself must do the push and the pop" — "that's why we're here". So:
- Starting a task pushes it (a call). Finishing it pops it (a return), and its parent
  becomes current again.
- The stack holds exactly the chain of active tasks, current on top. A finished or
  non-existent entry, or a missing current task, is corruption, and it is reported,
  never skipped or worked around.
- Inference takes the top as the current task. It does not filter or rank entries.

**Owner decisions (requirements review, round 2):**
- The stack's lines, first to last, are the task-path elements of its last line, from
  the top-level task down. A top-level task is created only onto an empty stack, and a
  subtask only onto its parent.
- A task leaves the stack when its retrospective finishes, when it is set Cancelled, or
  when it is deleted.
- The stack is stored, not derived on read. It records **intent**: "I'm in this state
  because I explicitly intended to be". A deliberate branch checkout is intent, so it
  may change the stack. A git-internal HEAD move is not (rebase, bisect, a file
  checkout, CwF's own detach inside delete).
- A git checkout hook keeps the stack in step with the branch. On a task branch the
  stack becomes that task's ancestor chain; on any other branch it becomes empty. A
  worktree has its own stack, which its creating checkout builds (measured: `git
  worktree add` fires post-checkout in the new worktree).
- A detached HEAD pushes a `DETACHED` sentinel frame over the stack rather than
  replacing it. The frame comes off when HEAD is re-attached (post-checkout to a branch,
  or post-rewrite at the end of a rebase). `git rebase --abort` fires no hook (measured,
  git 2.43), so an operation that finds `DETACHED` on top with HEAD re-attached to the
  branch of the frame beneath treats it as a clean return and drops it. For now; if it
  causes trouble it becomes a warning, not an error.
- `.githooks/` is tracked. CwF's parts are named `<hook>.d/1[0-9]-cwf-<slug>` and are
  verified against `script-hashes.json` before they run. Project hooks, the moved
  `50-repo-default` included, are also tracked but are not hash-verified.
- A hooks path owned by a hook manager (husky, the `pre-commit` framework) is detected,
  and the install warns rather than taking it over.
- Design review: no post-rewrite hook (the next stack operation's clean return drops a
  leftover `DETACHED` after a rebase as after `--abort`); a `task-stack sync`
  subcommand, run by the creation skills after their checkout, keeps the stack correct
  where the hook does not run; no hooks run on commits that predate the install
  (stated limit).
- Plan review (owner sign-off): "ended" is SubtaskGate terminality; a corrupt stack
  blocking crown writes is intended; out-of-step warns, corrupt refuses (to be watched);
  tasks in flight must be on the stack before they end or are deleted; delete leaves
  `DETACHED`; a symlinked project hook has its target copied to slot 50;
  `CWF_STACK_OP` and the hostile-branch limit of hash verification are accepted; this
  repo's git config changes at 283.1's testing-exec by intent.
- Guiding principle: don't hamstring the agent. The stack gives it tools that make the
  right thing easy, without blocking deliberate surgery when it is really needed. The stack stays uncommitted, because it does not always reflect a
  commit. When a checkout changes the stack while there are uncommitted changes, the
  hook warns that the stack changed and names the files that may clash, so an agent or
  a human who did not mean it gets a heads-up.
- Git hooks run through a dispatcher shipped to every CwF project: a Perl port of
  `run-parts`, only its numbering and execution parts. It runs
  `.githooks/<hook>.d/[0-9][0-9]-*` in order. Slots follow `dh_installgsettings`'s
  10/20/50/90. CwF's hooks take the 10s. A project's existing hook is moved to
  `.githooks/<hook>.d/50-repo-default`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Creating a task or subtask, or checking out its branch, makes the stack that
      task's ancestor chain, with no manual step. Checking out any other branch
      empties it.
- [ ] Finishing, cancelling or deleting a task removes it from the stack, with no
      manual step, and its parent is current again.
- [ ] A project's git hooks, CwF's and its own, run through one ordered dispatcher, and
      an existing hook keeps running after install.
- [ ] A stack that breaks the rule (a finished or non-existent entry, or the task being
      finished is not the top) is reported as an error naming the entry and the fix. No
      workflow operation or inference silently tolerates it.
- [ ] With a correct stack, inference on a task's branch is conclusive for that task.
- [ ] The documentation of the stack and the `state` signal describes the real file,
      its format and the rule.
- [ ] Regression tests cover push, pop, the corruption cases and inference, and
      `prove -r t/` has no new failures. The known `t/backlog-roundtrip-live.t` failure
      is pre-existing and out of scope.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 0.75 h · d Implementation plan: 0.25 h
- e Testing plan: 0.25 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 4.5 h (as first planned;
  the subtasks carry their own estimates, and this parent's own phases shrink to
  coordination)
**Complexity**: High (a new installed subsystem, plus a rule enforced at every stack
operation)
**Dependencies**: git hooks and the install/update artefacts, task creation, finishing,
cancel and delete, the `task-stack` helper, inference

## Major Milestones
1. **283.1, git-hook dispatcher**: the dispatcher, its install to every project, and
   the move of an existing hook to slot 50.
2. **283.2, stack rule**: the checkout hook as a CwF part, the `DETACHED` frame, pops
   on finish, cancel and delete, the refusals, inference taking the top, and the docs.
3. **Verified**: tests added; the suite passes apart from the known failure.

## Risk Assessment
### High Priority Risks
- **Risk 1**: Existing stacks are already wrong. This repo's holds 259, 275.1 and
  275.2, all finished, and 283 is missing. Once the rule is enforced, every workflow
  operation reports an error until the stack is corrected.
  - **Mitigation**: The error names the fix. How existing stacks are brought into line
    is an open decision.
- **Risk 2**: A task can end by more than one path. Delete is one: today it pops the
  task only if it is on the stack, and it silently goes ahead when the task is absent,
  which the rule makes corruption. A path that misses the pop leaves the stack wrong
  again.
  - **Mitigation**: Enumerate every path that starts or ends a task before design.
    Delete is in scope: it pops the task, refusing a stack that breaks the rule.

- **Risk 5**: Installing the dispatcher rewrites a project's git hook setup. A project
  may already have hooks, or a configured hooks path (this repo sets `core.hooksPath`).
  A lost or doubled hook breaks that project's own checks.
  - **Mitigation**: 283.1 requires an existing hook to keep running exactly once after
    install, and tests an existing hook and a configured hooks path.

### Medium Priority Risks
- **Risk 3**: "Finished", as used to detect corruption, is judged with the status
  machinery, which BACKLOG records leaving absent phases out of the percentage.
  - **Mitigation**: Design names the predicate and records this dependency.
- **Risk 4**: Enforcing the rule turns today's silent `inconclusive` into hard errors in
  skills that call inference.
  - **Mitigation**: That is intended. Tests pin the error path and its message.

## Dependencies
- `task-workflow create` (task and subtask creation), the retrospective's finishing
  step, `task-workflow delete` (already pops a topmost entry), the `task-stack` helper,
  and `task-context-inference`.
- `.cwf/task-stack` is file-protected. Mutations go only through the `task-stack`
  helper, never direct edits.

## Constraints
- Core Perl only. Hashed scripts need `script-hashes.json` updates with recorded
  permissions restored.
- Deterministic stack work lives in code, not in skill prose.

## Open Decisions
Resolved by the owner: push, pop and cancel points, the checkout hook, the dispatcher,
its slots, tracking and verification, hook managers, and installing it everywhere
(§ Goal). Left for design:
- Which git hook names the dispatcher covers: all of them, or only those in use?
- Whether a CwF part holds its logic or calls a script under `.cwf/scripts/hooks/`.
- Where in create, finish, cancel and delete the stack change sits relative to their
  other effects, so that a failure part-way leaves a state that a rerun completes.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the hook dispatcher,
      its install and migration, and the stack rule.
- [x] **Risk**: Are there high-risk components that need isolation? Yes: the install
      rewrites a project's existing git hooks.
- [x] **Independence**: Can parts be worked on separately? Yes: the dispatcher is useful
      on its own, and the stack rule builds on it.

Three signals triggered. The owner chose two subtasks:
- **283.1** (feature): git-hook dispatcher and its install.
- **283.2** (bugfix): the stack rule, including the checkout hook as a CwF part. Depends
  on 283.1.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 283
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned, as 283.1 then 283.2. Every success criterion met: a finished task leaves the stack, and this repo's corrupt stack was repaired. Planning took 1.0 h against 0.5 h, because the design was reworked once.

## Lessons Learned
Planning a subsystem and its first consumer as two subtasks, in dependency order, kept each reviewable.
