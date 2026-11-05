# Stop an empty phase set reading as terminal - Plan
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Baseline Commit**: 4cb9254c9bee88ea33e0967f1c17856e0d2e20ec
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop an empty phase set reading as terminal.

**Why (intent):** `CWF::SubtaskGate::_blocking_phases` iterates the expected phase set and
treats "no blocking phases" as "the child is terminal" — the comment above it
(`SubtaskGate.pm:175`) states the reading outright. When the phase set cannot be
determined, the loop body never runs, every subtask of that type becomes vacuously
terminal, and the parent's closure gate **opens**. A gate that cannot evaluate a child
must not pass it. That is the defect: not a weak gate, an absent one.

The condition is reachable today. `CWF::WorkflowFiles::template_phase_entries` returns an
empty list on three existing environment conditions — the type's template directory is
missing, is unreadable (`opendir` fails), or holds no entry matching `phase_entry_name`.
Each `carp`s, but a `carp` on stderr is not a gate, and `%_warned_dirs` fires once per
process, so a long-running consumer may see it once and never again.

**Explicit request:** "create a new task for the empty expected_files subtask gate bug",
then, after the tradeoff discussion, **"option 1 as described"** and **"convert all the
callers to use the same abstraction obviously with their own decisions depending on the
returned result"**. Option 1 is the backlog entry's first candidate fix: *have
`expected_files` return a distinct unusable-set signal that consumers treat as blocking
rather than terminal* — as opposed to option 2, fixing only the gate. The owner chose the
shared discrimination with per-consumer dispositions, explicitly rejecting a one-site fix.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] **SC1**: A subtask whose phase set cannot be determined **blocks** its parent's
      gate. Each of the three reachable conditions (directory missing, unreadable, holds
      no phase entry) is exercised, and in each the parent is refused with a message that
      names the cause rather than reporting the child as terminal.
- [ ] **SC2**: "The phase set could not be determined" and "the phase set is legitimately
      empty" are distinguishable by a caller without inspecting the filesystem itself. No
      consumer has to re-derive which case it is.
- [ ] **SC3**: Every consumer of the expected phase set states its own disposition for the
      undeterminable case, and none of them arrives at it by accident of an empty loop.
      The existing behaviours are preserved where they are already correct — the changeset
      builder still widens, the checkpoint helper still records no anchor and says so, the
      status aggregation still reports 0%.
- [ ] **SC4**: A consumer added later cannot repeat this bug by omission — obtaining the
      phase set without handling the undeterminable case is not silently possible.
- [ ] **SC5**: `prove -r t/` green and `cwf-manage validate` reports no violations against
      the real repository tree.

## Original Estimate
**Effort**: 0.5–1 day
**Complexity**: Medium — the change itself is small, but it alters a contract with eight
call sites across four files, one of which is a security-relevant gate.
**Dependencies**: None external. Builds directly on Task 263, which established the
"one predicate, several deliberately different dispositions" pattern this task reuses.

## Major Milestones
1. **The contract**: decide what an undeterminable phase set looks like to a caller, where
   it originates, and how the v2.0 path satisfies the same contract without ever producing
   it.
2. **The gate**: `SubtaskGate` blocks on it. This is the defect being fixed and it is
   testable on its own.
3. **The other seven call sites**: converted from hand-rolled emptiness guards to reading
   the signal, each keeping its existing disposition.
4. **The omission guard**: whatever makes SC4 true, so the eighth consumer cannot repeat
   the bug.

## Risk Assessment
### High Priority Risks
- **Changing a contract with eight call sites introduces a new bug at a missed site.**
  This is the standing cost of option 1 over option 2, accepted by the owner.
  - **Mitigation**: the sites are enumerated below and the count is fixed and small.
    Seven of the eight already perform the discrimination by hand, so each conversion is a
    like-for-like replacement whose correct behaviour is already visible in the code being
    replaced. SC3 requires each disposition to be *stated*, which makes a missed site show
    up as an unstated one.
- **A fix that makes the failure fatal rather than blocking.** The obvious way to make an
  undeterminable set impossible to ignore is to throw. Task 263 established why that is
  wrong here: a die in a widely-called helper has blast radius far past its own check, and
  `SubtaskGate` has no `eval` on its path. `cwf-manage`'s un-`eval`'d validator list is the
  worked example, and it is on this task's backlog already.
  - **Mitigation**: ruled out at plan time. The signal must be non-fatal. Recorded here so
    design does not rediscover it as an option.

### Medium Priority Risks
- **The v2.0 path satisfies the new contract by accident.** `V20::get_workflow_files`
  falls back to `$WORKFLOW_FILES{feature}` and so can never return empty. It will pass any
  test written for it without the contract ever being asserted, and a later edit could
  change that silently.
  - **Mitigation**: make V20's compliance explicit rather than incidental (OD-3).
- **Over-fitting the fix to the duplicate-letter case that surfaced it.** The condition
  was found while reviewing Task 263's first-draft FR5, which would have added a *fourth*
  empty-list trigger. FR5 was changed and 263 added no exposure, so the duplicate letter
  is not one of the live triggers and must not become the shape of the test.
  - **Mitigation**: SC1 names the three real conditions. The property under test is the
    general one — an undeterminable set must not read as terminal — not any single cause.
- **Preserving a behaviour that is wrong rather than merely different.** SC3 says the
  seven existing dispositions are preserved "where they are already correct". They were
  written independently and never compared.
  - **Mitigation**: requirements states each of the eight dispositions explicitly rather
    than inheriting it, so preservation is a decision per site and not a default.

## Dependencies
The eight call sites, which are the whole of this task's surface:

| File | Sites | Current behaviour on an empty set |
|---|---|---|
| `.cwf/lib/CWF/SubtaskGate.pm` | `:184` | **no guard — child reads terminal, gate opens** |
| `.cwf/scripts/command-helpers/security-review-changeset` | `:785, :897, :911, :1022, :1082` | guards, returns empty/undef, changeset widens |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | `:259` | guards, warns "could not determine the phase set", records no anchor |
| `.cwf/lib/CWF/TaskState.pm` | `:927` (`_get_all_statuses`) | guards, returns `()`, so `state_done` yields 0 |

Producer chain: `CWF::WorkflowFiles::template_phase_entries` →
`CWF::WorkflowFiles::V21::get_workflow_files` (`V21.pm:83`) →
`CWF::TaskState::expected_files` (`TaskState.pm:308`) → the four consumers.

`.cwf/lib/CWF/WorkflowFiles/V20.pm:100` is the other branch of `expected_files` and is in
scope only for its obligation under the new contract.

## Constraints
- **The signal must be non-fatal** — see the High risk above. Not an open decision.
- **V2.0 compatibility**: `expected_files` serves both format versions and must keep doing
  so. This is not a migration.
- **`cwf-checkpoint-commit` already names the distinction** in a comment ("could not
  determine the phase set") and in a warning string. Its local invention is the precedent
  this task generalises, so its user-visible message should not regress.
- **Hash-recorded files**: `SubtaskGate.pm`, `TaskState.pm`, `WorkflowFiles/*.pm` and both
  helper scripts are in `.cwf/security/script-hashes.json`. Per
  `.cwf/docs/conventions/hash-updates.md` the sha256 refresh lands in the same commit.
- The working tree carries an uncommitted `BACKLOG.md` deletion from the previous session
  (an entry the owner rejected as intended behaviour). It rides along in this task's first
  checkpoint by the owner's instruction.

## Open Decisions
The mechanism choice this task exists to make — one shared discrimination versus a single
-site fix — was **resolved by the owner before planning**: option 1, all callers converted,
each keeping its own disposition. It is recorded in the Goal, not here. What remains open:

- **OD-1**: What shape does the undeterminable signal take — `undef`, an empty list plus a
  separate error accessor, a result object, or a two-value return? Constrained only by
  "non-fatal" and by SC4.
- **OD-2**: Does the signal carry *why* the set could not be determined (missing /
  unreadable / no matching entry), or only *that* it could not? `template_phase_entries`
  knows which of the three it was and currently flattens that to a bare arrayref; carrying
  it would let `cwf-checkpoint-commit` stop saying "could not determine" and start naming
  the cause. Carrying it also widens the contract.
- **OD-3**: How does `V20::get_workflow_files` satisfy the contract explicitly rather than
  by never reaching the branch?
- **OD-4**: What makes SC4 true? Options range from a naming convention through a wrapper
  that forces the caller to unpack, to leaving SC4 as documentation only. This decides
  whether the task has a fourth milestone or three.
- **OD-5**: Is a legitimately-empty phase set a real state? No shipped task type has zero
  phase symlinks, so today "empty" always means undeterminable. If that stays true it is an
  invariant worth asserting rather than relying on; if it does not, SC2's distinction is
  load-bearing for a case that can actually occur. Either answer is fine — leaving it
  unstated is not.
- **OD-6 — raised and closed at plan time, recorded so it is not re-opened silently.**
  The owner asked whether the fix should be symmetric: should the expected-set contract
  also report files present in the task directory that are *not* expected ("nothing over
  and nothing under"), rather than only the undeterminable case? **Answer: not in this
  task**, for two reasons.
  1. The two directions are not twins. "Under" (a phase file missing) is already detected
     correctly at every consumer and needs nothing. "Over" (an unexpected file) is
     detected nowhere, but it is not a free addition, because two existing carve-outs say
     a legitimate mismatch exists: `SubtaskGate.pm:186-201` (the Task 260 retroactive
     `b-requirements-plan.md` carve-out — directories predating it legitimately lack it)
     and `cwf-checkpoint-commit:268` (a leftover `c-` file in a chore task dir). Deciding
     which mismatches are damage and which are history is a policy question, not a
     symmetry freebie.
  2. It does not belong on `expected_files`. That function is a function of *task type*,
     not of a directory — it takes `$task_dir` solely to sniff a format version — and five
     of its eight callers want a pure ordered list. The comparison against
     `implementation-guide/{num}-{type}-{slug}/` is a second function with a second
     contract.

  Both are folded into the BACKLOG entry *"Aggregate the phase-set/task-directory cluster
  into one owned contract and step iterator"*, which sequences after this task: 264 settles
  the undeterminable-set contract at eight call sites; the refactor generalises the pair.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — under a day of work.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. One concern — the
      meaning of an undeterminable phase set — expressed at eight sites. Breadth is not
      complexity; splitting the contract change from its call sites would ship a
      half-converted contract, which is worse than either end state.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The gate is
      security-relevant but is one function, and isolating it is what option 2 would have
      done — explicitly rejected.
- [ ] **Independence**: Can parts be worked on separately? No, and they should not be: the
      call-site conversions are only correct against the contract chosen in milestone 1.

**Zero signals triggered.** No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. SC1: each of the three reachable conditions blocks the
parent gate with a message naming the cause. SC2: `{ determined, files }` makes the
distinction without a filesystem re-check. SC3: twelve consumers (not eight — see below),
each stating its own disposition; the changeset builder still widens, the checkpoint
helper still records no anchor and says so. SC4: the `phase_set_contract`
`PerlConventions` rule fails a file that reaches a backend without exempting itself.
SC5: `prove -r t/` 95 files / 1685 tests green; `cwf-manage validate` OK.

Delivered in one day against a 0.5–1 day estimate. Two departures from this plan:
the call-site count was **eight in the plan and twelve in fact** (the survey followed the
gate's dependency chain and missed four helpers reaching a version backend directly), and
the FR9 premise recorded in `b-requirements-plan.md` proved **false** — a `Bug_Fix`-typed
child never reaches the gate, being filtered by `resolve_num` one layer above it.

## Lessons Learned
**The estimate was accurate because it reasoned about the contract's reach rather than
the diff's size.** "Small change, eight call sites, one of them a security gate" predicted
the day correctly; the 15-line hinge function on its own would have predicted an hour.

**"Convert all the callers to use the same abstraction" was the load-bearing instruction.**
The owner's rejection of the one-site fix is what turned a gate patch into a contract, and
the contract is what makes SC4 achievable at all — there is nothing to enforce omission
against when the fix lives at one site.
