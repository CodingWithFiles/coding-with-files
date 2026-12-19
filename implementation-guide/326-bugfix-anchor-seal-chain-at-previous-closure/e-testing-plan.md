# Anchor seal chain at previous closure - Testing Plan
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

## Goal
Show that no working-tree or history edit narrows the range a seal judges, that every
reader gets the same derived start, and that each missing-evidence case refuses with one
route (b- AC1–AC10).

## Test Strategy
### Test Levels
- **Unit**: `CWF::Seal` (`start_of`, `verify_squash`, `task_context`, `records`,
  `closure`, `seals_judge`, `seal_waiver` start form), `CWF::PhaseSetHistory`
  (`origin`, `first_v22`), `CWF::TaskState::Refusal`. Temporary git repos built by
  `CWFTest::Fixtures`.
- **Integration**: the callers run as scripts against fixture repos — `cwf-seal`,
  `checkpoints-branch-manager verify`, `security-review-changeset`, `control`,
  `alignment-resolve`, `Upstream::classify`.
- **System**: `checkpoints-branch-manager verify` on this repository (Tasks 319–325) and
  the derived start of this branch, against Step 1's spike answers.
- **Acceptance**: one case or more per AC below; the AC number is in each test's name.

### Test Coverage Targets
- Every `Refusal` kind (`start`, `format`, `uncommitted`, `history`) raised by at least
  one test and acted on by each caller that handles it.
- Every `start_of` rule (1–4) and every `verify_squash` step (1–6) has a passing and a
  refusing case.
- **Regression**: the 15 existing `baseline_line` users pass unchanged after Step 2
  (AC5); full `prove -rQ -j16 t/` green.

## Test Cases
Files: new `t/seal-start.t` unless named. Each "refuses" asserts the kind, that the
message names the condition, and that a route is present (NFR2).

### Failing first (AC1)
- **TC-1** Moved Baseline Commit line. **Given** a v2.2 task with unreviewed work after
  its last seal; **when** the a-task-plan Baseline Commit line is moved past that work
  (committed; separately, uncommitted); **then** `closure` and the producer still refuse
  the work. Run on the pre-change code at Step 3's start and seen to fail.

### History (AC2; `t/phase-set-history.t`)
- **TC-2** `origin`: plain add, rename, re-add after delete, root-commit origin → the
  record; git failure and shallow boundary → `Refusal` `history`; task not committed →
  undef.
- **TC-3** `first_v22` across a rename plus a header edit finds the first 2.2 commit;
  `_migration_commit_why` gives today's answers.
- **TC-4** Header edited to 2.1, `Parent Task` line edited, directory renamed, plan
  deleted and re-added: each leaves the derived start unchanged or refuses; a header at
  2.1 over 2.2 history refuses `format` with route "restore the 2.2 headers".

### Squash verification (AC3, AC9)
- **TC-5** Previous squash verifies → its commit is the start.
- **TC-6** Refuses, naming the cause, with no fallback to an older squash: no
  checkpoints branch; tree differs; chain does not close; recorded start not its
  parent; task number on a second branch; trunk commit carrying the mark only partly.
- **TC-7** Newest squash without the mark → falls in the task's first range, and the
  output names the widened range.
- **TC-8** Fast-forward, host squash-and-merge, merge-commit trunks: each verifies or
  refuses per c- D2.

### Subtasks and recorded starts (AC4)
- **TC-9** Subtask starts at the parent's newest passing seal of either chain reachable
  from its first commit; at the parent's start when the parent has none.
- **TC-10** Previous checkpoints branch deleted mid-task (between the plan and exec
  chains' first seals), then restored after a confirmation: the recorded start is
  unchanged and the task closes.
- **TC-11** Refused: a recorded start not an ancestor of the first commit; chains
  disagreeing; a first seal recording a start newer than the derived one; a pre-change
  task with its line moved forward (refused at its first check).
- **TC-12** A seal after `end`, or on another branch, is not counted by `records`;
  `records` dies on undef `lower` without `root`.

### Callers agree (AC5, AC6)
- **TC-13** On the TC-5, TC-6 and TC-11 fixtures, `closure`, the producer, `control`,
  `_round_count`, `resolves_findings`, `record_in_git`, `resolve_anchor` and
  `Upstream::_gate` see the same start, or each fails in its stated direction:
  - `control` (`t/workflow-manager-control.t`): `start`/`format`/`uncommitted` →
    `ask-user` with the route; `history` → error; any other die rethrown.
  - `_round_count`: `uncommitted` → no rounds.
  - `record_in_git`: refusal dies.
  - Producer: `format` and `uncommitted` exit 1 with message and route, before any
    header-derived round; never exit 2.
  - `resolve_anchor`: a `Refusal` → no filtering plus one stderr line; a runtime error
    planted in `start_of` is rethrown.
  - `_gate`: a passed `baseline` (including undef) is used; no key → the committed-blob
    read (v2.1 unchanged).
- **TC-14** `Fixtures::baseline_line` builds task 900's squash and closing checkpoints
  branch without touching the caller's index; the existing seal tests pass with no edit.

### Previous rounds past a waiver (owner fold-in, d- Step 5; `t/v22-rounds.t`)
- **TC-20** **Given** phase c with rounds then a passing waiver; **when** d's resolver
  runs; **then** `previous_round(c)` names c's last round and `plan-round-resolve` gives
  each lens c's report, not `absent`. **And** a round of the same phase after its own
  waiver gets the pre-waiver round as `prior_round_lens_review`, while `at_limit` and
  `_limit_decision` count only the rounds after the waiver (a phase at the limit before
  the waiver is not at it after).

### Owner confirmation (AC8)
- **TC-15** No verifiable start → refusal whose route is the `cwf-seal waive <num> start`
  line naming the range; running it from that state clears it; a later closure of the
  other chain reads the confirmed start.
- **TC-16** Refused: a confirmation not an ancestor of the first commit; one made while
  a start is derivable; one when `start_of` fails `format` or `uncommitted`. An ordinary
  phase waiver is not taken as a start confirmation.
- **TC-17** The agent-issued `cwf-seal waive … start` is blocked by the owner guard
  (TrustFiles deny names the start form).

### Query (AC7; `t/checkpoints-branch-manager.t`)
- **TC-18** `verify <num>` reports verified for a verified fixture, unverifiable with
  its cause for a pre-seal task; `verify` with no argument after a fixture squash checks
  the newest.

### Documentation (AC6a)
- **TC-19** Review check: the `seal`, `review window` and `code-review waiver` glossary
  entries name the derived start and the start confirmation; no new entry.

### Non-Functional Test Cases
- **Performance (NFR1)**: time the closure gate and the squash gate on Task 325's
  checkpoints branch tip at `5d9a9720` and at the exec tip; after ≤ 2× before.
- **Maintainability (NFR3)**: net production lines from `5d9a9720` to the exec tip,
  excluding `t/` and docs; target ≤ 150 (plan estimate ~170, put to the owner).
- **Security (NFR4)**: with `cwf.reviewSigning=required`, an unsigned seal on the
  checkpoints branch and an unsigned start confirmation each refuse; a crafted task
  number in a squash subject (`Task 1;x`, `Task ../1`) refuses before any ref is built.
- **Reliability (NFR5)**: covered by TC-2, TC-6, TC-11; no case passes on missing
  evidence.
- **Usability (NFR2)**: asserted in every refusing case.

## Test Environment
### Setup Requirements
- Temporary git repositories from `CWFTest::Fixtures` (task 900 as the prior closure, or
  the number Step 1 picks); signing cases use a throwaway ssh key made in the test.
- The system cases run read-only on this repository.

### Automation
- `prove -rQ -j16 t/` in the background; the system and timing cases are run by hand in
  g- and recorded there.

## Validation Criteria
- [ ] TC-1 seen failing before Step 3 and passing after
- [ ] TC-1 to TC-18 and TC-20 passing; TC-19 checked
- [ ] Full suite green
- [ ] `verify 325`, `verify 324` and this branch's start match Step 1's spike
- [ ] NFR1 timings and NFR3 count recorded in g-
- [ ] NFR4 signing and crafted-number cases refuse

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-20 all pass (g-). The `cwf-exec-size` comparison cannot measure once the Baseline line is no longer the start; NFR3's manual count stood in.

## Lessons Learned
A size check that reads the Baseline line needs moving to the derived start; recorded in j- Future Work.
