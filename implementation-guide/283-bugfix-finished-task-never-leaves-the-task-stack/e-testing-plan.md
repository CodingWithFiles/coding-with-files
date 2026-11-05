# finished task never leaves the task stack - Testing Plan
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.2
- **Review Anchor**: 201ff1ad1352f25fa4c5041e7f745a35faa4ec44

## Goal
Define test strategy and validation approach for finished task never leaves the task stack.

Cases trace to `b-requirements-plan.md` (FRn/NFRn) and `d-implementation-plan.md`
(steps). Each subtask runs the cases for its part; 283.1 owns TC-D and TC-I, 283.2 the
rest.

## Test Strategy
### Test Levels
- **Unit**: `CWF::TaskStack` verdicts and writes; `SubtaskGate::task_is_terminal`
  with an override; message clamping.
- **Integration**: each helper as a subprocess (`task-stack`, `template-copier-v2.1`,
  `cwf-set-status`, `cwf-checkpoint-commit`, delete, `cwf-git-hook-dispatch`,
  `cwf-apply-artefacts`) against temp repos built with `CWFTest::Fixtures`.
- **System**: real git operations (checkout, `worktree add`, rebase, abort, bisect)
  firing the installed post-checkout hook in a temp repo.
- **Acceptance**: the one-off on this repository at 283.2's testing-exec.

### Test Coverage Targets
- Every FR1–FR9 acceptance case and every NFR4/NFR5 case below has a test.
- **Fail-first** (b-requirements AC1): each case marked ✱ is run against the unfixed
  code and shown failing before its implementation; the result is recorded in the
  subtask's g-testing-exec.
- **Regression**: `prove -r t/` has no new failures (the known
  `t/backlog-roundtrip-live.t` failure is pre-existing).

## Test Cases
### Functional Test Cases
**TC-A — the rule (`t/taskstack.t`, FR1, FR7)**
- ✱ **A1 corruption classes**: *Given* a task tree with 1 ⊃ 1.1 ⊃ 1.1.1 and a stack
  holding, in turn: an unresolvable top; an ended top; a missing ancestor; an extra
  line below the chain; a duplicate; a blank line; trailing whitespace; a CRLF ending;
  `DETACHED` not last. *When* `check()` runs. *Then* `corrupt`, with the right line
  number and class.
- **A2 empty forms**: missing file, zero bytes, a lone newline → `empty`.
- **A3 valid**: `[1]`, `[1, 1.1]`, `[1, 1.1, 1.1.1]` with the top not ended → `valid`.
- **A4 out of step**: valid stack, HEAD on another task's branch → `out_of_step`;
  on the ended subtask's own branch with the parent on top → in step.
- **A5 clean return**: `DETACHED` over the frame HEAD's branch expects, HEAD attached
  → `clean_return`, sentinel dropped by the next checking operation; `DETACHED` over
  an empty frame with HEAD on `main` → `clean_return`.
- ✱ **A6 inference**: the snapshot `task-stack.at-planning` (259, 275.1, 275.2) in a
  fixture tree → `confidence: error` naming line 1; a valid stack whose top is the
  branch's task → conclusive.

**TC-B — create (FR2, FR6)**
- ✱ **B1**: empty stack, top-level create → created. Non-empty stack, top-level create
  → refused, no directory, no branch.
- ✱ **B2**: subtask of the top → allowed; subtask of a non-top task, or grandchild
  without its child → refused, nothing written.
- ✱ **B3 sync**: no hook installed; create then `task-stack sync` → new task on top;
  sync again → no change.

**TC-C — end (FR4, `cwf-set-status` and `cwf-checkpoint-commit`)**
- ✱ **C1**: last non-terminal file set Finished on the top task → popped, parent on top.
- ✱ **C2**: same on a task that is not the top, or is absent → refused, status unchanged.
- ✱ **C3 rerun**: status already written, task still on top → next status write pops.
- **C4**: ended and absent → no stack change, no error.
- **C5**: a non-ending status change (a middle phase Finished) → no stack change.
- **C6**: `Cancelled` on the retrospective ends the task the same way.

**TC-D — dispatcher (`t/cwf-git-hook-dispatch.t`, FR8)**
- **D1**: parts `10-a`, `50-b`, `90-c` run in that order; `10-cwf-x~`,
  `50-repo-default.orig`, `README` are not run.
- **D2**: a symlinked part, a directory named like a part, a non-executable part → each
  a named failure; later parts still run; exit non-zero.
- **D3**: each part sees the hook's arguments and the full standard input.
- **D4**: a part that exits without reading more than 64 KiB of stdin, then a part that
  must run → both reported, dispatcher survives.
- **D5**: unknown hook name → refused before any listing.
- **D6**: CwF part with a wrong hash, with no manifest entry, and with an unreadable
  manifest → refused; project part with no entry → runs.
- **D7**: no parts → success.
- **D8**: a part named with control bytes that fails → reported by position, not echoed.

**TC-E — delete (`t/task-workflow-delete-stack.t`, FR5)**
- ✱ **E1**: deleting the top from its own branch → deleted, parent then `DETACHED` on
  the stack, no hook-driven change during the detach.
- ✱ **E2**: deleting a task that is not the top, or absent → refused, nothing deleted.
- ✱ **E3 rerun**: interrupted after the directory removal, before the pop → rerun
  completes.

**TC-F — manual commands (FR6)**
- ✱ **F1**: pushing an unrelated task onto a non-empty stack → refused.
- **F2**: on a corrupt stack: `list` shows it and reports; `pop` and `clear` succeed;
  `peek` and `size` refuse.
- **F3**: repair path: `clear` then `push` of a top-level task → valid.

**TC-G — the checkout hook (`t/taskstack-hook.t`, FR3)**
- ✱ **G1**: checkout of a task branch, a subtask branch, an ended subtask's branch,
  `main` → the expected stack in each case.
- **G2**: `checkout --detach` → `DETACHED` pushed over the stack.
- **G3**: `git worktree add` of a task branch → that worktree's own stack built; the
  main worktree's unchanged.
- **G4**: rebase → `DETACHED` during, `clean_return` after; conflict stop shows
  `DETACHED`; `--abort` → `clean_return`.
- **G5**: bisect start then reset → stack as before.
- **G6**: `git checkout -- file` → no change.
- **G7**: stack changed with a dirty tree → warning naming old and new top and the
  files; no change, or a clean tree → no warning.
- **G8**: a task-like branch whose task does not resolve → empty stack and a warning
  that does not echo the name.
- **G9**: attached checkout over a corrupt stack → replaced, with a warning naming
  what was replaced.
- **G10**: `CWF_STACK_OP=1` in the environment → no change.

**TC-H — gate (`t/subtask-gate.t`)**
- **H1**: `task_is_terminal` with and without an override agrees with
  `nonterminal_children`; the legacy `b-` carve-out holds under an override.

**TC-I — install (`t/cwf-apply-artefacts-hooks.t`, FR9)**
- **I1**: no hooks → dispatcher and CwF part in place, `core.hooksPath` = `.githooks`.
- **I2**: an existing `pre-commit` → copied to slot 50, runs exactly once per commit,
  move reported, original removed only after the config is set.
- **I3**: `.sample` files not moved; a symlinked hook → its target's content copied to
  slot 50 as a regular file and run once per event; a dangling link → no change at
  all (`core.hooksPath` untouched), warning.
- **I4**: in-repo `core.hooksPath`; an absolute path to `.git/hooks` → treated as inside.
- **I5**: relative path escaping with `..`; a hooks dir that is a symlink out of the
  repo; a path outside; `.husky/`; a `pre-commit`-framework hook → no change, warning.
- **I6**: an existing, different `50-repo-default` → both kept, warning.
- **I7**: `core.hooksPath` already `.githooks` → no move.
- **I8**: second run → "already up to date"; `--dry-run` → no change.
- **I9**: config write failing → originals still in place, `core.hooksPath` unchanged.
- **I10**: `cwf.previousHooksPath` recorded only when a previous value existed.

### Non-Functional Test Cases
- **Security (NFR4)**: A1's unresolvable-line message shows no content; D8, G7
  (unprintable file names counted, not echoed), G8; a symlinked stack file refused and
  a symlink at the lock path not followed; a manual push writes the canonical dirname,
  not its argument; D5; D6.
- **Reliability (NFR5)**: a write whose print fails leaves the old stack intact and no
  temp file; a lock held elsewhere gives a named warning within the retry bound in hook
  context; `end_guard` whose write croaks or whose re-check disagrees leaves the stack
  untouched; C3, E3, I9.
- **Usability (NFR2)**: every refusal names the offending line or task and the repair
  command (asserted in A1, B1, C2, E2, F1).
- **Performance (NFR1)**: not measured; the rule is one resolution and one compare.
- **Consumer**: the planning write guard denies a crown write on a corrupt stack, and
  allows it again once the stack is repaired.

## Test Environment
### Setup Requirements
- Temp repos and task trees from `t/lib/CWFTest/Fixtures.pm`: `create_git_repo`,
  `create_task_dir`, and a new `create_task_chain` for nested tasks.
- Hook tests install the dispatcher into the temp repo by running the
  `hooks-dispatch` strategy, so the install path is exercised too.
- The snapshot `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-283/task-stack.at-planning`
  is copied into A6's fixture.
- Tests never touch this repository's own `.cwf/task-stack` or git config.

### Automation
- `prove -r t/` (no inline `PERL5OPT`). Core Perl only. Git 2.43 is the measured
  baseline for TC-G.

## Validation Criteria
- [ ] All test cases passing
- [ ] Every ✱ case recorded failing before its fix
- [ ] Security and reliability cases passing
- [ ] `prove -r t/` has no new failures
- [ ] `cwf-manage validate` OK
- [ ] One-off at 283.2's testing-exec: this repo's stack reported corrupt, repaired by
      checkout or `task-stack sync`, inference then conclusive

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every case has a test, and all pass. Several are green without a red run, accepted by the owner pending the release end-to-end test. The fresh-session gate passed twice: once as planned, and once after Pass 2.

## Lessons Learned
The human-observed gate found what the unit tests could not.
