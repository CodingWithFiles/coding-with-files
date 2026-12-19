# Anchor seal chain at previous closure - Plan
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Baseline Commit**: 5d9a97206184e194f48ab0f2c47c028663f25cc2
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Anchor the first link of a task's seal chain at the previous task's verified closure (its squash commit), derived from git history, instead of the Baseline Commit line read from the working-tree `a-task-plan.md`. Recognise a closure by checking it commit to commit: its tree equals its checkpoints branch's tip, its parent is that task's baseline, and that task's seal chain closes at the tip. Build that check once and use it wherever CwF reads an anchor or judges a closure.

**Why (intent):** the seals chain each range to the previous seal, but the chain's root is a line any agent can edit. Moving it forward drops every earlier seal from the walk and leaves the work before it unreviewed, with no diff any reviewer sees (backlog: "Seal chain trusts the working-tree Baseline Commit", found by the Task 325 design review). Anchoring the root in history makes moving it a history rewrite, which changes HEAD and, with `cwf.reviewSigning=required`, breaks every later seal's signature. Without it, signed seals cannot pin the chain.

**Explicit request:** "create a task to implement this, and make sure we re-use / refactor this functionality for all our actual and potential users". "This" is the design agreed with the owner on 2026-12-16 and proved by the spike (`spike-closure.pl`, Task 326 scratch): the anchor is the previous task's squash commit; a subtask's anchor is the parent's newest seal reachable from the subtask's first commit; a squash is recognised through its checkpoints branch; the closure check runs commit to commit.

Reading of "all our actual and potential users": both (1) every caller in CwF that reads a task's anchor or judges a closure, and (2) CwF adopters, whose repositories differ from this one (older installs with no seals, other merge styles, checkpoints branches that are not kept). Stated here so the owner can correct it.

**Useful?** Yes. Cost: one bugfix task in `CWF::Seal` plus its callers. The alternative, a check that refuses any change to the Baseline Commit line, is smaller but keeps a recorded root that can still be wrong at creation. It also leaves the closure check duplicated between the squash gate and any future verifier.
- "create a task to implement this": this task.
- "re-use / refactor this functionality for all our actual and potential users": the closure check becomes one function reading up to a given commit. The squash gate, `checkpoints-branch-manager verify`, the anchor derivation and every chain reader call it. Adopter cases are requirements, not afterthoughts.

**Existing code touched:**
- `.cwf/lib/CWF/Seal.pm`: `task_context`, `records`, `tip`, `closure`.
- Its callers: `cwf-seal`, `cwf-checkpoint-commit`, `cwf-set-status`, `workflow-manager.d/control`, `checkpoints-branch-manager` (create and verify), and `security-review-changeset`, which has its own inline Baseline Commit parse and a merge-base fallback.
- `CWF::TaskState`: the seal-records reader at line ~3316 and the files-since-baseline reader at line ~3076.
- `cwf-active-hours`: its baseline read is for timing only. The design decides whether it moves.
- Seal tests: `t/seal.t`, `t/seal-closure.t`, `t/retrospective-round.t`.

## Success Criteria
- [ ] Moving or deleting a task's Baseline Commit line, committed or not, neither narrows nor widens the range any seal check, closure or squash judges. Shown by a test that moves the line forward over unreviewed work and is refused.
- [ ] A squash commit on `main` is accepted as a closure only when its checkpoints branch shows the chain closed. The Task 324 and 325 squashes are accepted. A commit with a `Task <n>:` subject but no matching checkpoints branch, a different tree, or a chain that does not close is refused, naming the cause.
- [ ] One implementation of "does the chain close at commit X" serves the squash gate, the closure verifier and the anchor derivation. No second copy of the walk exists, including in `security-review-changeset`.
- [ ] A subtask's first range starts at the parent's newest seal reachable from it. Unsealed parent work after that seal is reviewed in the subtask.
- [ ] An adopter repository with no verifiable previous closure gets a named outcome (an owner-confirmed anchor or a refusal with its route), never a silent fallback to the editable line.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.8 h · d Implementation plan: 0.5 h
- e Testing plan: 0.3 h · f Implementation: 2.5 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6.4 h
**Complexity**: Medium
**Dependencies**: Task 324's seal chain and Task 325's j seals. Checkpoints branches of earlier tasks exist locally (320–325 verified on 2026-12-16).

## Major Milestones
1. **Closure check at a commit**: one function judges whether a task's chain closes at a given commit. The spike's results on `main` are reproduced.
2. **Anchor from history**: the first link derives from the previous closure (or the parent's seal); the line is display only or a cross-check.
3. **Callers moved**: every reader of the anchor and every closure judge use the one implementation; `verify` becomes a real check.
4. **Adopter cases**: no previous closure, closures before seals, and missing checkpoints branches each have a defined outcome, with tests.

## Risk Assessment
### High Priority Risks
- **Adopter merge styles break recognition**: a host's "squash and merge" or a merge commit makes a commit on `main` whose parent or SHA differs from the local squash. Recognition would then refuse every closure.
  - **Mitigation**: requirements state the supported merge styles; design decides how the anchor is found when `main` holds a host-made commit (e.g. match by tree, or anchor at the task branch's own squash).
- **Cutover strands open tasks**: tasks created before this change, and adopters' first task after upgrading, have no verifiable previous closure.
  - **Mitigation**: a defined cutover (closures before Task 324 have no seals) with an owner-confirmed route, tested.
- **Checkpoints branch missing or deleted**: the evidence is a local ref.
  - **Mitigation**: missing evidence refuses and names a route; never passes.

### Medium Priority Risks
- **Refactor regresses the closure gate**: `closure` is called at every phase close and the squash.
  - **Mitigation**: the existing seal tests pass unchanged before new ones are added; the spike's `main` results are a regression fixture.
- **Size**: refactoring several callers grows the diff.
  - **Mitigation**: a production-line budget set in requirements; reuse over new code.

## Dependencies
- Local checkpoints branches for the closures used as anchors.
- No external services.

## Constraints
- Core Perl modules only; `use utf8;` in every Perl file.
- Hash-tracked files are rehashed in the same commit that edits them.
- Single developer, linear history (CwF scope); adopters may differ, which the requirements must address.
- Never merge to main; the owner does.

## Open Decisions
- How does a commit announce itself as a closure: subject `Task <n>: `, a trailer written by the squash step, or the checkpoints branch alone?
- What anchors a task with no verifiable previous closure (first task, pre-seal history, an adopter upgrading): the root commit, an owner-confirmed anchor, or a refusal?
- What is the anchor when `main` holds a host-made commit (squash-and-merge, merge commit) rather than the local squash?
- Does the Baseline Commit line remain, as display only or as a cross-check that must equal the derived anchor?
- Does the closure verifier check every closure back to the cutover, or only the one used as the anchor?
- Does `cwf-active-hours` (timing, not security) move to the derived anchor?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: ~6 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern (where the chain is rooted). The milestones are parts of it, not separate concerns.
- [x] **Risk**: Are there high-risk components that need isolation? Yes, the closure gate, but it is the whole task, so isolating it means this task.
- [ ] **Independence**: Can parts be worked on separately? Not usefully: the anchor derivation needs the closure check.

One signal; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All four milestones met: one closure check (`verify_squash`), the start derived from history (`start_of`), callers moved, adopter cases tested. 2.5 active hours against 6.4 estimated (g- unmeasured).

## Lessons Learned
The spike on `main` before the task settled the design's hardest question (is recognition by checkpoints branch workable) before any plan was written.
