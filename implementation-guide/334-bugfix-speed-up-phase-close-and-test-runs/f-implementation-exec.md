# Speed up phase close and test runs - Implementation Execution
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Failed calls are told apart (D8)
- **Actual**: as planned (`58ce3528`), corrected in `729af2ae`.
- **Deviations**: `_plain` first captured stderr, which needs a temporary file. With no writable
  temporary directory every git read then failed; `t/security-review-changeset.t` (TC-TMPDIR-2, -3)
  caught it. `_plain` now discards stderr, and `_cfg` asks again with stderr merged only after a
  non-zero exit. An unset key therefore costs two calls; the number does not grow with the tasks.

### Step 2: Kept answers that outlive a change (D4)
- **Actual**: as planned (`ba12d9cb`). `CWF::IO::decode_json_text` holds the decoding that `read_json`
  and `load_config` share.

### Step 3: The git root (D1)
- **Actual**: as planned (`cf33d0e5`).

### Step 4: One set of answers for `validate` (D2, D3)
- **Actual**: as planned (`5b2ddeab`), with `t/validate-reads.t`.
- **Deviations**: more was needed once the machine was idle (`6d60c87a`, `da2b53f1`). With the git calls
  gone, a close was at 0.37 of the old time, over the third NFR1 allows. A profile showed
  `Validate::Workflow` reading the header of every phase file of a task again, three times for each of
  its files. It now asks once per task and run, in the same `reads`. That part went from 21.7 s to 6.5 s.

### Step 5: The test suite (D6.2 and D6.3)
- **Actual**: as planned (`ebd09c4c`, `80cd2631`). Before and after: 184 subtests and 1,138 assertions,
  each in one file only. The differences are names holding per-run commit ids, and the two TMPDIR
  subtests that step 1 had broken.

### Step 6: Documents (D7)
- **Actual**: as planned (`8a6a7185`). The note on the backlog entry "Two config readers and two config
  worlds" goes in with this phase's checkpoint.

### Step 7: Evidence, on an idle machine
- **Writes** (TC-27): the suite was traced in a clone, every path resolved. Three were found, and fixed in
  `5d4f2834`:
  - `validate`'s `git status` rewrote the checkout's `.git/index`, taking its lock. `status_records` now
    never takes it, for every caller; two callers had each asked for that themselves.
  - `t/subagentstart-changeset-review-ledger.t` wrote to the checkout's review-capture log. It now runs
    the hook from a `.cwf/` of its own, which also lets it assert the lines a refusal logs.
  - `t/v22-rounds.t` wrote to the log in the shared scratch directory whose lines
    `t/subagentstop-changeset-review-capture.t` counts. It now has a log of its own.

  Traced again: no write in the checkout, and only that one test file uses the shared log.
- **Times** (TC-29), median of three alternated pairs, `09afcf2e` against `da2b53f1`, nothing else running:

  | | Before | After | Ratio | Target |
  |---|---|---|---|---|
  | Close, elapsed | 96.4 s | 21.3 s | 0.22 | 0.33 |
  | `validate`, elapsed | 93.2 s | 18.3 s | 0.20 | 0.33 |
  | Suite, elapsed | 150.7 s | 63.0 s | 0.42 | 0.50 |
  | Suite, CPU | 845.8 s | 697.9 s | 0.83 | 0.75, **missed** |

- **The CPU target**: the owner was asked and accepted 0.83. D6.4 was built and measured: 696 s, no gain,
  so it was removed. D6.5 was measured before building: origins take about 2 s of a scrub file's 33 s; the rest is
  the tool, which starts a scanner process per string. That is the backlog entry "The history-scrub tool
  starts a scanner per string".
- **Counts** (TC-22), at `5d4f2834`: a close 9,581 → 2,001 (limit 2,500); `validate` 1,769 (limit 2,000).
- **Same output** (TC-23): on the fixed clone old and new print the same `validate` output and exit
  status, and the same close output but for the commit id.
- **Alone** (TC-26): the three scrub files, `t/exec-changeset-reviewers.t` and
  `t/security-review-changeset.t` pass. The last two were run in one `prove`, one after the other.
- **Net lines** (TC-31): about 108 in `.cwf/`, against the goal of 150.

### TC-24: each violation and refusal, and its test
| Violation or refusal | Test |
|---|---|
| History: `git-unavailable`, `not-a-work-tree`, `no-commits`, `shallow`, `partial-clone`, `no-task-base`, `tree-unreadable`, `internal-error`, `git-failed` | `t/phase-set-history.t` |
| Phase set differs, unverifiable, `not-committed`, format version changed | `t/phase-set-history.t` |
| Migration record: `no-migration`, `not-the-migration-commit`, `modified-after-migration` | `t/phase-set-history.t` |
| Review round limit (`Validate::Workflow`) | `t/validate-reads.t` |
| Close: open subtask (exit 3) | `t/subtask-gate.t` |
| Close: already closed (exit 4) | `t/taskstack-end.t` |
| Close: work changed; untracked files under review | `t/seal.t`, `t/seal-closure.t` |
| Close: unresolved findings | `t/seal-closure.t` |
| Close: owner condition at the round limit | `t/commit-closure.t` |
| Close: unflagged findings at the round limit | `t/commit-closure.t` (gap, test added) |
| Close: j- bookkeeping unread, j- seal does not pass | `t/retrospective-round.t` |
| Close: the check could not run | `t/commit-closure.t`, `t/workflow-manager-control.t` |
| Close: privacy finding (exit 5) | `t/privacy-commit.t` |

### Other deviations
- **TC-20** has no test of its own: existing subtests of `t/seal-closure.t` make a commit between two of
  the gate's checks in one process.

### Review, round 1
Thirteen findings, eight distinct, all applied in `44824f6d`:
- **Important**: a config read asks git why after a failure, and the second call's exit status was
  dropped. Had that call failed in silence, an unreadable config would have read as "not set". Both calls
  must now exit 1 with nothing printed.
- **Minor, behaviour**: commit ids go to `diff-tree` in batches that fit a pipe; `find_git_root` also keeps
  the answer for a git directory kept elsewhere, as a submodule's is; `decode_json_text` refuses scalar
  context.
- **Minor, simpler**: one statement of which phases resolve findings, one git-call counter in the test
  fixtures, one wrapper removed, one comment put back.

The new assertions for the config read, the git root and scalar context fail on the reviewed code. The full
suite then passed: 197 files, 3,977 tests, 61 s.

### Review, round 2
Five reviewers found nothing. Best-practice raised one minor point, declined: when the second config read
fails in silence, the refusal says "exited 1" and not how that second call ended.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, but for the suite's CPU time, accepted by the owner
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
A close takes 21 s where it took 96 s, `validate` 18 s where it took 93 s, and the suite 63 s where it
took 151 s, with the same answers.

## Lessons Learned
Keep an answer only after deciding what a failure of that call means. The one important review finding was
a second git call whose exit status nobody looked at.
