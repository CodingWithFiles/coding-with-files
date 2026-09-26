# Own the phase-set/task-directory contract - Plan
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Baseline Commit**: c7460f5b93a2d69a4c24c63dd01c45da23a73aa7
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Own the phase-set/task-directory contract in one module with a step iterator, and carry
the undeterminable-set signal through to the completion answers so no consumer has to
hand-roll a guard.

**Why (intent):** Two questions — *what phase set does a task type have?* and *does this
task directory match it?* — have no owner. `CWF::TaskState::expected_files` answers half
of the first and takes `$task_dir` only to sniff a format version; every consumer then
invents its own comparison and its own disposition for each way the comparison can fail.
Twelve open backlog entries are facets of that one gap. It is a recurring shape, not a
recurring bug: the check gets written correctly seven or eight times and omitted once —
which is exactly how Task 264's defect arose. Task 264 settled the
undeterminable-vs-empty distinction for one question at eight call sites; the signal it
introduced is then discarded one function later, so `state_done` still answers a
confident `0` for a set nobody could determine, and two consumers already work around
that by hand. Fixing the twelve entries one at a time yields twelve more local guards,
which is the disease rather than the treatment.

**Explicit request:** "create a new feature task that rolls the concerns of 1 and 3
together" — where (1) is the backlog entry *"Aggregate the phase-set/task-directory
cluster into one owned contract and step iterator"* and (3) is *"state_done still
answers 0 for an undeterminable phase set, so consumers hand-roll the guard"*. Task
description as given at creation: *"Own the phase-set/task-directory contract in one
module with a step iterator"*. Backlog entry (2), *"A malformed subtask type makes the
child invisible to the subtask gate"*, is explicitly **out of scope**.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A consumer can obtain a task type's phase set, and that set's comparison against a
      given task directory, from one place — and no consumer retains its own derivation
      of either.
- [ ] An undeterminable phase set is distinguishable from a determined one at every
      completion-shaped answer, so no consumer needs a pre-check to learn whether the
      answer it just received is meaningful; the two existing hand-rolled pre-checks are
      gone.
- [ ] A consumer asking "what phase comes next / previous here?" gets an answer derived
      from the resolved set; no independent inverse derivation of the phase letter and no
      fixed prose phase order remains.
- [ ] A task-directory file that is not in the expected set has a recorded policy and an
      observable disposition, and the two known legitimate mismatches are classified as
      history rather than damage — a sweep of every existing task directory raises no
      false alarm.
- [ ] The named duplications are eliminated: the task-type sniff has one implementation,
      and `security-review-changeset` derives the workflow layout once.
- [ ] Existing behaviour is preserved: the full suite passes, `cwf-manage validate` is
      clean, and a consumer that reproduces Task 264's original defect — by any of the
      routes now available, not just the one the current belt rule keys on — is caught
      automatically.

## Original Estimate
**Effort**: 3-5 days
**Complexity**: High
**Dependencies**: Task 264 (merged, `c7460f5b`), Task 261 (symlink-derived phase sets),
Task 235 (partial directory-scan consolidation)

## Major Milestones
1. **Cluster re-read**: every member entry checked against the current tree; each
   recorded live, stale or already-retired; the set this task actually closes is fixed.
2. **Contract defined**: one owned answer to both halves, including the policy for the
   unexpected-file direction and the disposition of the two known carve-outs.
3. **Contract adopted**: consumers switched over; hand-rolled derivations, comparisons
   and guards removed rather than left alongside.
4. **Signal carried through**: undeterminable reaches the completion answers, and the
   automatic check covers the surfaces a future consumer can actually reach.
5. **Backlog reconciled**: the entries this task closes retired against 265, any residue
   re-recorded as its own entry.

## Risk Assessment
### High Priority Risks
- **Changing an exported completion metric mis-reports status silently**: `state_done`
  and `state_achievable` feed status aggregation, the subtask gate and context
  inference, across two workflow-file format versions. A semantic change is invisible
  until a percentage is wrong.
  - **Mitigation**: characterisation tests over the current answers before touching
    them; treat the v2.0 path as behaviour-frozen unless the owner decides otherwise;
    make every changed answer distinguishable in tests, not just in prose.
- **The unexpected-file policy raises false alarms on legitimate history**: two
  carve-outs already exist (`SubtaskGate.pm:186-201`, the retroactive
  `b-requirements-plan.md` for bugfix/chore/hotfix; `cwf-checkpoint-commit:268`, a
  leftover `c-` file in a chore task dir). Older task directories legitimately do not
  match today's sets.
  - **Mitigation**: derive the policy from a sweep of every existing task directory
    before enforcing anything; the policy must classify what is already on disk.

### Medium Priority Risks
- **Cluster members are stale**: Tasks 261 and 264 have already moved the ground under
  at least one member, and the cluster spans entries written across many tasks.
  - **Mitigation**: milestone 1 exists for this; no member is acted on before it is
    re-read.
- **Scope creep across twelve entries plus a chore**: the task can grow to a rewrite of
  status aggregation.
  - **Mitigation**: scope fixed at milestone 1; decomposition into subtasks if the
    boundaries do not close cleanly (see Decomposition Check).
- **Unifying the type sniff collides with an out-of-scope bugfix**: `resolve_num` matches
  `[a-z]+`, `parse_dirname` matches `(\w+)` with no default — the exact disagreement
  recorded in the excluded malformed-subtask-type entry.
  - **Mitigation**: surface the collision to the owner as a decision; do not silently
    fix or silently inherit either regex's behaviour.

## Dependencies
- Task 264's `determined` signal and the `phase_set_contract` belt rule in
  `CWF::Validate::PerlConventions` — this task extends both.
- Task 261's symlink-derived per-type phase sets — the source of truth for half one.
- No external or team dependencies (single-maintainer repo).

## Constraints
- Perl core modules only; POSIX targets; `use utf8;` everywhere under `.cwf/`.
- Both workflow-file format versions (v2.0 and v2.1) remain supported.
- Recorded permissions are a ceiling; hashed scripts keep their recorded modes.
- Installed artefacts under `.cwf/` bind all CwF users, not just this repo.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Which module owns the pair — a new one, or an extension of `CWF::TaskState` /
  `CWF::WorkflowFiles`? And does the owner expose an interface (the version-dispatch
  entry already proposes `list_wf_steps` / `get_task_progress`) or plain functions?
- Is a file present in a task directory but absent from the expected set damage or
  history — and how is that decided: recorded data, task-creation date, or code?
- What is the observable disposition of an unexpected file — ignored, warned, reported,
  or blocking — and does it differ per consumer?
- Does `state_done` change the value it exports for an undeterminable set, or gain a
  companion answer that carries the distinction? Does `state_achievable`'s single `undef`
  stay covering three conditions?
- Does the shared task-type sniff become a widened `CWF::TaskPath::parse_dirname`, or a
  new function, given the excluded bugfix entry disagrees about the character class?
- Does `CWF::WorkflowFiles::V20` keep its silent fall-back to the feature phase set, or
  align with V21's post-261 behaviour?
- Which of the twelve cluster entries does this task retire, and which stay open as
  separate work?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? If yes, consider decomposition — borderline;
      3-5 days estimated, but the estimate assumes milestone 1 shrinks the set.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — the owned contract,
      the step iterator, the unexpected-file policy, the completion-answer semantics,
      and the deduplications are five.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — the exported
      completion metrics and the unexpected-file policy each carry a silent-failure mode
      and want isolating from the mechanical deduplications.
- [x] **Independence**: Can parts be worked on separately? Yes — the deduplications and
      the iterator are separable from the semantics change.

**4 of 5 signals triggered — decomposition was recommended.**

**OWNER DECISION: do not decompose. All of it is done in 265.** The signals are real and
stay recorded; the owner's judgement is that splitting a contract whose whole point is
single ownership across three task directories costs more than the risk isolation buys.
The isolation is preserved instead by the three-tranche commit sequence in
`d-implementation-plan.md` — same seam, same review boundaries, one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 265
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
