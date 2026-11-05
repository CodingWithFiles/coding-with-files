# git hook dispatcher - Plan
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Baseline Commit**: 9fec34a086046a0c58863c46540b3106dc028a6b
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
git hook dispatcher

**Why (intent):** Task 283 makes the workflow keep `.cwf/task-stack` exact, and a git
checkout is one of the events that must change it (owner: "if i do a checkout surely i
**intended** to change the stack"). CwF therefore needs to run its own git hook in
every project without taking a project's existing hooks away. This subtask supplies
that: one ordered dispatcher, installed everywhere, that runs CwF's hook parts and the
project's own. 283.2's checkout part plugs into it.

**Explicit request:** the owner's words at 283's requirements review, verbatim: "ship
to all projects; we'd use a "perl port of run-parts" (just the numbering and execution
parts)... `.githooks/pre-commit.d/[0-9][0-9]-*`... existing pre-commit hook ... move it
to `.githooks/pre-commit.d/50-repo-default`... same numbering system that
`dh_installgsettings` uses (10/20/50/90)." Plus, at 283's plan review: `.githooks/` is
tracked; CwF parts `1[0-9]-cwf-<slug>` are hash-verified, project parts are not; a hook
manager's path is detected and warned about, not taken over; a symlinked hook has its
target copied to slot 50.

Scope is 283's FR8 and FR9 (and FR10's install documentation), designed as D10 and D11
and planned as `d-implementation-plan.md` Step 2. Those parent plans are Finished and
owner-signed; this subtask's plans narrow them, they do not reopen them. The stack
rule, the `10-cwf-task-stack` part and `CWF::TaskStack` are 283.2's, not this task's.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] A project's git hooks, CwF's and its own, run from one place in a fixed numeric
      order, and a failing hook is named without stopping the others.
- [ ] A CwF hook whose content does not match its recorded hash does not run.
- [ ] Installing or updating CwF in a project with its own hook leaves that hook
      running exactly once per event, reports the move, and records the old hooks
      setting; running it again changes nothing.
- [ ] A project whose hooks belong to a hook manager, or live outside the repository,
      is warned and left unchanged.
- [ ] This repository runs its hooks through the dispatcher, and `prove -r t/` has no
      new failures (the known `t/backlog-roundtrip-live.t` failure is pre-existing).

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.1 h · c Design: 0.1 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.25 h · **Total**: 3 h
**Complexity**: Medium (new program plus a new install strategy that rewrites a
project's hook setup)
**Dependencies**: `cwf-apply-artefacts` and its manifest, `CWF::Validate::Security`,
`CWF::ArtefactHelpers`, git's hook mechanism

## Major Milestones
1. **Dispatcher**: parts run in order, with verification of CwF's parts.
2. **Install**: the artefact and its strategy, moving an existing hook to slot 50.
3. **Self-hosted**: installed into this repository at testing-exec; fast-forwarded into
   283's branch at the retrospective, so 283.2 is created on top of it.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The install rewrites a project's hook setup; a lost, doubled or
  unreachable hook breaks that project's checks (parent Risk 5).
  - **Mitigation**: Copy, then config, then remove (D11), so a failure part-way leaves
    the old hooks reachable; tests for each existing-hook shape before the strategy is
    written.
- **Risk 2**: The dispatcher runs code on every checkout. A part it should not run
  (a leftover, a symlink out of the tree, a tampered CwF part) would run with the
  user's rights.
  - **Mitigation**: Strict part-name rule, `lstat` regular files only, hash check for
    CwF parts (NFR4). The stated limit stands: project parts are unverified, and a
    hostile branch can change a CwF part and its hash together.

### Medium Priority Risks
- **Risk 3**: Self-hosting: this repository's `core.hooksPath` is set to an absolute
  path to `.git/hooks`. Installing here changes this repository's git config (owner:
  intended).
  - **Mitigation**: Its hooks directory holds only samples, so nothing moves; the
    previous value is recorded as `cwf.previousHooksPath`.
- **Risk 4**: 283.1 ships no CwF part (the first is 283.2's), so there is nothing of
  CwF's to watch fire at testing-exec.
  - **Mitigation**: Open decision below.

## Dependencies
- Parent 283's Finished plans: FR8, FR9, NFR4, NFR5 (b), D10, D11 (c), Step 2 (d),
  TC-D and TC-I (e).
- 283.2 depends on this task being fast-forwarded into 283's branch first.

## Constraints
- Core Perl only. Hashed files get `script-hashes.json` updates with recorded
  permissions restored.
- Tests never touch this repository's git config or hooks; they use
  `CWFTest::Fixtures` temp repos.
- `.cwf/task-stack` is not touched by this task, and must not be edited directly.
- Never merge to main; suggest only.

## Open Decisions
- How is "the stub fires" confirmed in this repository at testing-exec when 283.1
  ships no CwF part: an untracked throwaway project part, or the dispatcher's own
  output with no parts?
- Which stubs ship in 283.1: only `post-checkout` (D10: hooks in use are those with a
  `.d` directory), or none until 283.2 adds its part?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: dispatcher and install.
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated
      from the stack rule by this decomposition.
- [ ] **Independence**: Can parts be worked on separately? The install needs the
      dispatcher to exist; not worth splitting.

No further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 283.1
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Goal met: the dispatcher, the stub, the install strategy and the `validate` check ship,
and this repo's hooks path is switched over. 1.4 active hours against 3 h estimated.
Four owner decisions are still open; see `j-retrospective.md`.

## Lessons Learned
See `j-retrospective.md`.
