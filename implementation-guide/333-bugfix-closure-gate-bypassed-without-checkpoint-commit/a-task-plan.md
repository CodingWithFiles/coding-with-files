# Closure gate bypassed without checkpoint commit - Plan
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Baseline Commit**: 823fe1dba488729cd70a80ed0a49b6a6a55cff21
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Fix two backlog bugs in how a phase's closure is judged:

1. "Closure gate is bypassed by committing a phase without cwf-checkpoint-commit" (High,
   `HUaxHfWnofqnZTbmUFF_vw`). The closure gate (`CWF::Seal::closure`) runs only from
   `cwf-checkpoint-commit` and `cwf-set-status`. A phase set Finished and committed with
   plain `git commit` escapes it: post-round changes, unresolved findings and the
   agent-close checks all go unchecked.
2. "control reports a committed phase as uncommitted when it had nothing to review"
   (Medium, `kO2t5dgbCQ0_4FKzzTSycQ`). `CWF::Seal::phase_closed` accepts a checkpoint
   commit of a reviewed phase only above one of that phase's own seals, so a phase with
   an empty range under review never reads as closed, and `workflow-manager control`
   names no next phase.

**Why (intent):** a reviewed phase must not close on work no review or waiver covers,
whichever command made the commit; and a phase that closed correctly must read as closed,
so `control` can say what comes next. Both are about one question: did this commit close
this phase legitimately?
**Explicit request:** "Shall I start 'Closure gate is bypassed by committing a phase
without cwf-checkpoint-commit' as Task 333, and fix the Medium bug about the wrong
'uncommitted' report in the same task?" — owner: "yes, go ahead".
**Useful?** Yes. The bypass is the one gap left in sealed review between "an agent
should run the helper" and "the commit is checked": without it the gate is advisory for
any agent that commits by hand. The alternative, relying on skills to call the helper, is
what failed before. The cost is a check on every commit that sets a phase Finished.
- "Closure gate is bypassed by committing a phase without cwf-checkpoint-commit": the
  only cheap place to catch it is at commit time; afterwards the round's end tree is gone
  once the task is squashed.
- "fix the Medium bug about the wrong 'uncommitted' report": small; without it every
  phase with an empty range under review leaves `control` stuck, as in Task 332's g-.
**Existing code touched:** `.cwf/lib/CWF/Seal.pm` (`closure`, `phase_closed`),
`.cwf/scripts/command-helpers/workflow-manager.d/control`,
`.cwf/scripts/command-helpers/cwf-checkpoint-commit`, the git hook parts under
`.githooks/` and `cwf-git-hook-dispatch`, and their tests.

## Success Criteria
- [x] A commit that sets a v2.2 reviewed phase Finished, made without
      `cwf-checkpoint-commit`, is refused when the closure gate would refuse that phase,
      with the same cause and route the helper gives.
- [x] Commits the gate would accept (including `cwf-checkpoint-commit`'s own, waivers,
      seals and commits that close no phase) behave as before.
- [x] A reviewed phase whose range held nothing to review, once committed, reads as
      closed: `workflow-manager control` names the next phase.
- [x] A hand-made checkpoint subject over unreviewed work still does not read as closed.
- [x] The full test suite passes, with new tests for each case above.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.7 h · c Design: 1 h · d Implementation plan: 0.7 h
- e Testing plan: 0.5 h · f Implementation: 2 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6.7 h
**Complexity**: Medium
**Dependencies**: the git hook dispatcher; the closure gate as it stands after Task 332.

## Major Milestones
1. **Requirements and design agreed**: which commits are checked, where, and what the
   check judges (the staged tree, not the working tree).
2. **Bypass closed**: the commit-time check refuses what the helper refuses.
3. **Empty-range closure read correctly**: `phase_closed` and `control` agree with
   `cwf-checkpoint-commit`.

## Risk Assessment
### High Priority Risks
- **The check judges the wrong tree**: at commit time the gate must judge what is being
  committed (the index), not the working tree, or it refuses a correct commit or passes a
  wrong one.
  - **Mitigation**: tests that differ only in working tree vs index.
- **The check refuses `cwf-checkpoint-commit`'s own commit, or runs the gate twice**:
  slower commits, or a refusal of the legitimate path.
  - **Mitigation**: a test of the normal helper path; measure commit time before and after.

### Medium Priority Risks
- **Hooks are detection, not prevention**: `--no-verify` or an uninstalled hook skips the
  check. This task narrows the gap; it does not close it against a determined agent.
  - **Mitigation**: say so in the docs; consider whether `control` or validate should
    also notice a closed phase the gate would refuse (open decision).
- **Loosening `phase_closed` lets a hand-made subject close a phase**.
  - **Mitigation**: the success criterion above, tested directly.

## Dependencies
- Git hooks installed through `.githooks/` (core.hooksPath), as INSTALL.md § "4. Git
  hooks" sets up.

## Constraints
- Perl core modules only; hash-tracked files get their hash refreshed in the same commit.
- The check must not stop commits outside a v2.2 task, or in repositories without CwF's
  hooks.
- Never a route around the gate: no option to skip the check.

## Open Decisions
- Where does the check run: pre-commit, commit-msg, or both? (commit-msg sees the
  subject, which tells a checkpoint commit from others.)
- What marks a commit as "closing a phase": the staged phase file's Status becoming
  Finished, a checkpoint subject, or either?
- Should anything after the fact (`control`, `cwf-manage validate`) also report a phase
  closed past the gate, for the `--no-verify` case?
- For the Medium bug: what proves "nothing under review" between the chain's tip and the
  checkpoint commit, and is that the same test `cwf-checkpoint-commit` uses?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: two, both closure
      judgement.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly, but they share
      `CWF::Seal` and the same tests; one task is cheaper.

No signals triggered: one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria are met. The open decisions were settled in b- and c-: the check
runs at `commit-msg`, goes by the subject, and `control` reports a close made past it.

## Lessons Learned
The goal covered both bugs because they ask one question, and one function now answers it.
