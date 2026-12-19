# Anchor seal chain at previous closure - Implementation Execution
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–7 of d-; results below.

## Step Results

### Step 1: Groundwork
- **Actual**: no test among the `baseline_line` users depends on task 900 (the four `900`
  hits in `t/` are unrelated numbers), so 900 stays. `_replay` on this repository: 0.24s
  for 357 origins, so no pathspec filter. Spike: 325 and 324 verify; 326's origin parent
  is `5d9a9720` (325's squash), the expected start.

### Step 2: Fixtures and history
- **Actual**: `PhaseSetHistory::origin` and `first_v22` exported; `_replay` keeps each
  origin's rename-followed `paths`; `_first_raise` calls `first_v22`. `origin` refuses
  kind `history` on a shallow or partial clone or a replay error, and returns undef when
  the repository or the task has no commit. `baseline_line` builds task 900's squash,
  checkpoints branch and j waiver by plumbing; the 16 users passed unchanged.
- **Deviations**: `baseline_line` takes the next free number (900, 901, …) on a second
  call in one repository, and its temporary index lives outside `.git` (a linked
  worktree's `.git` is a file). Both found by `t/checkpoints-branch-manager.t`.

### Steps 3–4: The start, owner route and query
- **Actual**: as planned: `Refusal` `route`; `parse` accepts `start` (phase `a`, no
  files); `task_context(%o)` with one trailer read over `origin^..HEAD`;
  `task_context_at`; `records` judges the context's entries, memoised per chain and
  level, start seals in both chains; `start_of` rules 1–4 with the top-level and subtask
  candidates; `verify_squash` steps 1–6; `closure` at a commit with the refusal trap;
  `seals_judge`; `bookkeeping_offenders` loses the Baseline Commit check;
  `seal_waiver(..., 'start', start => $sha)`; the `cwf-seal` CLI; the TrustFiles deny
  text; `checkpoints-branch-manager verify [<num>]`.
- **Deviations**:
  - `cwf-seal work` locates the task without deriving its start: the first commit of a
    task has no start yet, and a start refusal must not block committing work.
  - `verify` with no number, when HEAD is the task's own squash (retrospective § 10.3),
    verifies that squash; the seals are then only on the checkpoints branch.
  - `records` no longer takes an `end`: the range is the context's own (`lower..end`).

### Step 5: Callers
- **Actual**: `control` traps a `Refusal` around `resolves_findings` (`ask-user` with the
  route; `history` reported as an error) and reads an `uncommitted` task as having no
  seal; `_round_count` uses `start => 0`, returns `runs` and `counted_runs` (the owner's
  fold-in), and reads `uncommitted` as no rounds; `_at_limit` and `_limit_decision` read
  `counted_runs`; `resolves_findings` and `record_in_git` go through `seals_judge`; the
  producer calls `seals_judge` first and refuses a v2.2 task at steps 1–3; the withheld
  count and `Upstream::classify` take the derived start; `resolve_anchor` takes it,
  a `Refusal` giving no filtering with one stderr line.
- **Deviations**:
  - `record_in_git` keeps the line for a v2.1 task (it served v2.1 before).
  - `control` calls `seals_judge` for every phase before `round_family`, not only where
    `resolves_findings` runs: with 2.1 headers that is d and g alone, so b, c and f
    would have named the next phase over a format refusal. It prints a refusal's route
    whole; through `owner_question` it was cut at 200 characters.
  - `is_refusal` uses `blessed`, not an `eval`: a caller passing `$@` passes it by
    alias, and the inner `eval` cleared it (found by the control test).
- **Tests**: new `t/seal-start.t`; TC-2/TC-3 in `t/phase-set-history.t`, TC-20 in
  `t/v22-rounds.t`, TC-13 in `t/workflow-manager-control.t`, TC-18 in
  `t/checkpoints-branch-manager.t`. The Upstream fixture in
  `t/security-review-changeset.t` moved the Baseline Commit line to its install commit,
  the move this task stops; R1 is now installed before the previous task's squash.
  `prove -rQ -j16 t/`: 192 files, 3886 tests, all pass.

### Step 6: Documentation and hashes
- **Actual**: glossary `seal`, `review window`, `code-review waiver` edited (no new
  entry); `security-review.md` gains "Where a task's chain starts"; retrospective
  § 10.3; `Refusal` POD; hashes refreshed for every touched hashed file. `cwf-manage
  validate` OK.

### Step 7: Validation
- `verify 325` and `verify 324` on this repository: both verified, as the spike.
  This branch's derived start: `5d9a9720`, as Step 1; derivation 0.43s, `closure(f)`
  0.47s.
- Existing tests updated where they asserted the old rule: `seal.t` (signing now takes
  the start confirmation, as D3 says when the evidence is unsigned), `seal-closure.t`
  (TC-34: the line no longer sets the start), `retrospective-round.t` (a moved line is
  bookkeeping), `security-review-changeset.t` and `checkpoints-branch-manager.t`
  (v2.2 fixtures start after a squash).
- **NFR3, measured**: net production lines from `d9ea87d0` (`.cwf/lib`, `.cwf/scripts`):
  604 added, 111 deleted, 493 net with comments and POD; 393 net code lines. The plan
  estimated about 178 against the 150 cap. Put to the owner.

### Review round 1 (`5d9a97206184-1797595495`, seal `daca23e4`)
Privacy: no findings. Security 3, robustness 4, improvements 3, best-practice 5,
misalignment 5: all applied but best-practice-3 (declined: the fixture's 16 callers use
the line it returns). Fixes:
- `_ancestor` reads through `_git` (`status => 1`), so grafts, a shallow file and
  replace refs cannot answer ancestry (security-1, misalignment-1; a test plants grafts).
- The start refusal names what the confirmation waives, `<proposal>..HEAD` on both
  chains (commit count, paths), and an unverified candidate's own change; docs say the
  start seal waives start..HEAD (security-2).
- `_squash_mark` refuses a task path with a glob character and a task directory that
  existed before the candidate (security-3, robustness-4).
- `verify_squash` returns a failure to read the tip as its cause (robustness-1).
- `start_of` reads a subtask's own start seal before its parent's candidate, and reuses
  the parent's context for the walk (robustness-3, improvements-3); one
  `_start_admissible` serves it and the start seal (improvements-2).
- One `_write_seal` for the waiver and the start seal; public `find_squash` and
  `locate`; `verify` uses them, checks its git reads, and its usage names
  `verify [<num>]` (improvements-1, best-practice-1/2/4, misalignment-2/3).
- `is_refusal` lives in `CWF::TaskState` beside the class (misalignment-4); the docs
  link the glossary's reference commit (misalignment-5).
- **Deviation (robustness-2)**: `seals_judge` now takes a phase file's directory, but
  `resolves_findings` reads the headers only, not `seals_judge`: through it the status
  path would replay history, which `t/phase-set-status-no-git.t` forbids. D9's refusal
  holds where it decides something: `control`'s first check, `closure`, the producer.
- NFR3 after the fixes: 434 net code lines (545 added, 111 deleted).

### Review round 2 (`daca23e482fc-1797596601`, seal `20dd9fbc`)
Privacy: no findings. Security 1, robustness 3, best-practice 4, improvements 3,
misalignment 3: all applied (step-back: no; each refines a round-1 fix). Fixes:
- `_git`'s status mode returns only 0 or 1; a git that cannot run or is killed dies
  (security-1, robustness-1; tested with an empty `PATH`).
- `locate` returns `()` only for "not a git repository" (exit 128) and dies on any other
  failure or an unenterable directory; `seals_judge` takes a task directory only
  (robustness-2, best-practice-1). `control`'s first check now dies on a non-format,
  non-refusal failure rather than routing unjudged.
- The new catch sites test the eval's success flag (best-practice-2); `_write_seal` and
  `_start_refusal` take named options (best-practice-3).
- One `_paths_between` replaces four copies of the changed-paths read; `verify` passes
  the squash it found; `task_in_worktree` uses `worktree_top`; its history failure
  warns and exits 1 (improvements-2/3, misalignment-2/3).
- Every caller uses `CWF::TaskState::is_refusal`; record-phase-sets' inline copy is gone
  (improvements-1, misalignment-1).
- Tests, one subtest per behaviour: ancestry under grafts and a missing git, the waived
  range, an unreadable checkpoints tip, `locate`, a subtask's own start seal under a
  refusing parent, a checkpoint commit not being a squash (robustness-3, best-practice-4).
- Full suite: 192 files, 3892 tests pass; `validate` OK. NFR3: 434 net code lines.

### Review round 3 (`20dd9fbc4abe-1797597228`, seal `fdcf6c29`, the round limit)
Privacy, improvements, misalignment: no findings. Security 1 (important), robustness 2,
best-practice 2: all one cause. `locate` read exit 128 as "not in git", but 128 is
every git fatal error. Probed: a bogus `.git` file (whose message even reads "not a git
repository") and `GIT_CEILING_DIRECTORIES` both exit 128, so an agent-written `.git`
file let a v2.2 task with headers edited to 2.1 be judged 2.1. All flagged applied
(the security ones `--security`); `control`: agent close. The closure gate still
refuses changed work at an agent close, contrary to the docs, so on the owner's choice
the fix is committed as `g-` work and `g-`'s review covers it.
- `locate` treats 128 as "not in git" only when no `.git` entry exists at or above the
  task directory; otherwise it dies.
- Tests: a bogus `.git` file on a 2.2-history task with 2.1 headers dies (was 0); a git
  that cannot run, and an unenterable directory, die.
- Full suite: 192 files, 3893 tests pass; `validate` OK. NFR3: 441 net code lines
  (563 added, 122 deleted), against the 150 cap: put to the owner, who accepted the
  overrun. The plan missed the start confirmation route, the per-failure refusal routes
  and the history-versus-headers judgement; review hardening added ~60 lines.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps 1–7 done as above. NFR3 overrun (441 net code lines against 150) accepted by the
owner.

## Lessons Learned
An agent close at the round limit cannot commit its own fixes: the closure gate refuses changed work, contrary to the docs. Backlog: "Agent close refuses on the fixes it is meant to carry".
