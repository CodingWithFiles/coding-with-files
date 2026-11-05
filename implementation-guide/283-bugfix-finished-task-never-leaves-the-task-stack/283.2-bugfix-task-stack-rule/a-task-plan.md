# task stack rule - Plan
**Task**: 283.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-283.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: bugfix/283.2-task-stack-rule
- **Baseline Commit**: bf32e72e07d6bbc0594e54aa7c0a0e110ae33722
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Deliver 283's second milestone, the stack rule: the task stack is always exact, the
workflow pushes and pops it, and corruption is reported, never skipped.

**Why (intent):** nothing pops a task when it ends, so one stale entry makes
`task-context-inference` inconclusive for every later task, and every skill that
infers its task is degraded. It is live here: the stack holds 259, 275.1 and 275.2, all
finished, and inference on this branch returns `inconclusive` (candidates 283.2 and
275.2). 283.1 shipped the git-hook dispatcher this task's checkout part runs under.

**Explicit request:** "`/cwf-new-subtask 283 283.2 bugfix "task stack rule"`", the
subtask 283's plan names as "**283.2** (bugfix): the stack rule, including the checkout
hook as a CwF part". Its scope is 283's milestone 2 (`../a-task-plan.md` § Major
Milestones): "the checkout hook as a CwF part, the `DETACHED` frame, pops on finish,
cancel and delete, the refusals, inference taking the top, and the docs". Parent
requirements FR1–FR7 and 283.2's share of FR10 (`../b-requirements-plan.md`), and
design D1–D9 and D12–D14 (`../c-design-plan.md`), bind this task.

**Owner decisions carried from 283's plans** (restated, as each is a decision this task
executes):
- The stack is a CPU call stack: it holds exactly the chain of active tasks, current
  on top, nothing more, nothing less. Starting a task pushes it; finishing it pops it,
  and its parent is current again.
- A finished or non-existent entry, or a missing current task, is corruption. It is
  reported, never skipped, filtered or worked around. Inference takes the top; it does
  not rank entries.
- A task leaves the stack when its retrospective finishes, when it is set Cancelled, or
  when it is deleted.
- The stack records **intent**. A deliberate branch checkout may change it; a
  git-internal HEAD move may not. A detached HEAD pushes a `DETACHED` frame, which a
  re-attach removes.
- The stack stays uncommitted. When a checkout changes it with uncommitted changes
  present, a warning names the files.
- Don't hamstring the agent: out of step warns, corrupt refuses, and manual pop, clear
  and list stay available as the repair.
- Existing stacks are not migrated. This repo's is repaired once, at testing-exec.

**Owner decisions on 283.1's open questions (2026-09-25):**
1. The stub calling the dispatcher by an absolute path fixed at install: not for now.
2. A managed-sandbox write-deny on `.githooks`: no.
3. A glossary entry for hook, part and slot: yes, in 283's own implementation-exec, not
   here.
4. A warning at session start when a clone's hooks are not switched on: yes, **in this
   task**. This widens 283.2 beyond 283's milestone 2 by owner direction.
5. A project whose hooks path a hook manager owns calls the dispatcher itself: accepted.

**Owner decisions at plan review (2026-09-25):**
- Where a hook manager owns the hooks path, the session warning stays silent: "post
  install don't keep warning".
- No user hook may be left silently not running. A bare `git config core.hooksPath
  .githooks` (as `INSTALL.md` advises for a fresh clone) strands any hook in
  `.git/hooks`, and today's install skips the move once the path is already
  `.githooks`. Owner: "we don't want to silently break things for users, 1) we need to
  move it so that it keeps working, and 2) we need to actively tell the user that it
  has happened." This widens 283.2 again, by owner direction, into 283.1's install.
- A hooks path of `.githooks` with no `.githooks/` in the checkout is not "on": "it
  might be 'configured' but obviously nothing will run." Owner's choice: "on" means
  CwF's hook copies are present **and** match the hashes recorded for their templates
  in `script-hashes.json` ("presence and sha"), with "one function, two callers":
  `cwf-manage validate` and the session warning. A missing copy is fixed by
  `cwf-manage update`; a modified one is surfaced for `cwf-manage validate`, never
  overwritten. This widens 283.2 into 283.1's `validate` check, which today reports
  neither a missing stub nor a missing part.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Creating a task or subtask, or checking out its branch, makes the stack that
      task's ancestor chain, with no manual step. Checking out any other branch empties
      it; a detached HEAD sets the frame and re-attaching clears it.
- [ ] Finishing, cancelling or deleting a task removes it from the stack, with no manual
      step, and its parent is current again.
- [ ] A stack that breaks the rule is reported as an error naming the offending line and
      the repair, and no workflow operation or inference silently tolerates it.
- [ ] With a correct stack, inference on a task's branch is conclusive for that task.
- [ ] A session in a clone whose git hooks are not switched on is told so, with the fix,
      when it starts.
- [ ] A project's own git hook never silently stops running: wherever CwF's hooks path
      would leave it unrun, it is moved so it keeps running, and the user is told.
- [ ] The documentation of the stack and the `state` signal describes the real file, its
      format and the rule.
- [ ] Regression tests cover push, pop, the corruption classes, the hook cases and
      inference; `prove -r t/` has no new failures (the known
      `t/backlog-roundtrip-live.t` failure is out of scope).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.25 h · c Design: 0.25 h · d Implementation plan: 0.25 h
- e Testing plan: 0.25 h · f Implementation: 2.5 h · g Testing: 0.75 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 4.6 h
**Complexity**: High (a rule enforced at every stack operation, across six callers and a
git hook)
**Dependencies**: 283.1's dispatcher and `CWF::GitHooks`; `CWF::SubtaskGate`; the
`task-stack` helper; task creation, the status writers and delete; inference

## Major Milestones
1. **Module and gate**: one stack module holds the format, the rule, the lock and every
   mutation; SubtaskGate answers "has this task ended?".
2. **Callers**: create, end, delete, the helper, inference and the checkout part all go
   through it.
3. **Session-start warning** for clones with hooks switched off, and **no stranded
   hooks**: the install moves a hook left behind in `.git/hooks` and says so.
4. **Docs and verification**: the FR10 set; tests; this repo's stack repaired and
   inference conclusive on this branch.

## Risk Assessment
### High Priority Risks
- **Risk 1 — self-hosting**: this task's code runs this task. Once the rule is live, the
  repo's corrupt stack makes inference return an error, which the planning write guard
  turns into denied writes, and the status writers' end check refuses.
  - **Mitigation**: the live stack stays untouched until the one-off repair at
    testing-exec (283's plan). If the rule blocks work earlier, repair it then with
    `task-stack sync` on this branch, and record where and why.
- **Risk 2 — a missed end path**: a status writer, cancel or delete path that skips the
  pop leaves the stack wrong again.
  - **Mitigation**: requirements enumerate every path that writes a terminal status or
    removes a task, and each gets a test.
- **Risk 3 — the hook sees a different environment**: 283.1 found that Claude Code sets
  `GIT_CONFIG_*` in every session, and hermetic tests strip them.
  - **Mitigation**: testing-exec runs the checkout part in this repo, in a real session,
    as 283.1's E5 did.

### Medium Priority Risks
- **Risk 4 — hash refusal during edits**: editing the CwF part mismatches its recorded
  hash, and the dispatcher then refuses it on checkout.
  - **Mitigation**: refresh the hash as part of each edit, last.
- **Risk 5 — a noisy session-start warning**: a warning that fires where the hooks are
  deliberately elsewhere (a hook manager) teaches users to ignore it.
  - **Mitigation**: requirements define exactly when it fires (Open Decisions).

## Dependencies
- 283.1 (done, on this branch): `cwf-git-hook-dispatch`, the `.githooks/` stubs, the
  `hooks-dispatch` install, `CWF::GitHooks`, and `validate`'s check of CwF parts.
- `.cwf/task-stack` is file-protected: changes go only through the `task-stack` helper
  or the new module, never a direct edit.

## Constraints
- Core Perl only. New and edited hashed files get their `script-hashes.json` entries
  through the hash-update procedure, with recorded permissions restored.
- Deterministic stack work lives in code, not skill prose.
- The glossary entry (owner decision 3) is 283's, not this task's.

## Open Decisions
Everything in 283's design for the stack rule is decided (D1–D9, D12–D14). Open, for
requirements and design here:
- Session-start warning: which surface carries it (a Claude Code `SessionStart` hook,
  the existing per-prompt context injection, or another)? CwF registers no
  `SessionStart` hook today.
- Session-start warning: what counts as "not switched on" (`core.hooksPath` not
  `.githooks`; an environment override; `.githooks/` absent on this commit), and is it
  silent where a hook manager owns the path (decision 5)?
- Does 283.1's `CWF::GitHooks` carry the "switched on" test, so the install and the
  warning share one definition?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the rule and its
      module, its six callers, the session-start warning.
- [ ] **Risk**: Are there high-risk components that need isolation? No: 283.1 isolated
      the hook install; the rule's risk is self-hosting, handled by ordering.
- [ ] **Independence**: Can parts be worked on separately? Partly: the warning could
      stand alone, but it shares the "switched on" definition with 283.1's code and is
      small.

One signal. No further decomposition: the parent already split along the risky seam.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 283.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four milestones met; 1.9 active hours against 4.6 estimated. See j-retrospective.md.

## Lessons Learned
The self-hosting mitigation (stack untouched until the one-off) held. See j-retrospective.md.
