# Namespace reviewer captures per run - Implementation Execution
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.2
- **Review Anchor**: 7cfe101fbc20f0f5b364512b02745d71fc73cee6
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–5 as written, in the plan's dependency order. The DD0 decision was taken as
planned: **move** the preserve invocation, do not fold it over classify, and do not build
the `Stop` hook here.

## Step Results

### Step 1: Patterns first
- **Planned**: re-read `begin_review_run`, `classify_dir`'s dating branch, `read_existing`
  plus the monotonic gate, and `review-report-preserve`'s print loop; confirm
  `_unlink_guarded` keeps a caller; note recorded permissions before editing.
- **Actual**: all four read. `_unlink_guarded` keeps its `extra_sweep` caller — the only
  `extra_sweep` user in the tree is `security-review-changeset:533`, passing its own
  `-docs.out`, so nothing became dead code. Recorded modes noted and restored at the end
  (`ArtefactHelpers.pm` 0400; `security-review-classify`, the capture hook,
  `plan-mechanical-check`, `review-report-preserve`, `security-review-changeset`,
  `cwf-record-code-review-disposition` 0500; `cwf-checkpoint-commit` 0700).
- **Deviations**: none.

### Step 2: Failing tests first
- **Planned**: the FR1 regression for both families, proven to fail on the pre-change code.
- **Actual**: `t/artefacthelpers.t`'s sweep case was rewritten as TC-1/TC-2 and run against
  the unmodified helpers. **Captured, because AC1 cannot be re-verified once the change
  lands:**

  ```
  #   Failed test 'TC-2: the previous round's report survives the changeset boundary'
  #   at t/artefacthelpers.t line 435.
  #          got: undef
  #     expected: 'round one'
  #   Failed test 'TC-1: the previous round's report survives the plan boundary'
  #   at t/artefacthelpers.t line 454.
  #          got: undef
  #     expected: 'plan round one'
  # Looks like you failed 2 tests of 81.
  ```

  `got: undef` is the slurp of a file the boundary had just deleted — the loss this task
  exists to stop, reproduced deterministically.
- **Deviations**: the equal-mtime, unreadable-mtime and no-attribution cases were written
  alongside the implementation rather than strictly before it, because each of them tests a
  branch that does not exist in the pre-change code and so has no failing form.

### Step 3: Core implementation, in dependency order
- **Planned**: `classify_dir` → the classify refusal → delete the sweep → the capture hook
  → `cwf-checkpoint-commit` → the DD0 move.
- **Actual**: all six, in that order.
  - `CWF::SecurityReview::classify_dir` — the `O_NOFOLLOW` open now comes first and the
    mtime is an `fstat` on that descriptor. `!@st || $st[9] <= $run_epoch` is stale, and the
    `next` is **before** `$found{$who} = 1`, so a stale report still produces its `missing:`
    line. A failed open still sets `$found{$who}` and classifies `error` — Task 243 D9's
    decision, pinned by a new assertion in TC-D4.
  - `security-review-classify` — refuses (exit 1, `[CWF] ERROR:` naming the reason, empty
    stdout) when it resolved attribution itself and got no epoch. Scoped to discovery mode:
    `classify_dir` returns `attribution => undef` for any caller that supplies `run_epoch`,
    which is exactly `review-report-preserve` under `ttl => 'exempt'`.
  - `begin_review_run` — the `readdir`/`_unlink_guarded` loop is gone. `extra_sweep`
    entries are still removed, and the scratch leaf is still required to exist (checked
    directly now that nothing enumerates it).
  - The capture hook — `read_existing` returns the descriptor's mtime as a third value; the
    gate treats an existing report as stale only when **strictly** older than the marker
    epoch; `(-1, …)` still refuses. `warn_nonwrite` puts a `[CWF] WARNING:` on **STDERR**
    for all six non-write paths, never on stdout.
  - `cwf-checkpoint-commit` — stages `plan-reviews/` and `changeset-reviews/` under the
    task directory alongside the wf file, best-effort and skipped when absent.
  - The move — `review-report-preserve` is invoked in the REDUCE in all four skill/doc
    files. Initially immediately *after* the classify; the changeset review then showed
    that ordering strands a round whenever the classify refuses, so it now runs **first**,
    before the classify. See § Security/Robustness Review below.
- **Deviations**: none in substance. One addition: `plan-review.md` § 3's duplicate fenced
  invocation was **deleted** rather than left in place. Two runnable copies of the command
  is two things to run, and AC7-as-restated asks for exactly one site per skill.

### Step 4: Documentation and manifest
- **Planned**: resolve every Supporting Changes site explicitly; refresh hashes; restore
  recorded permissions.
- **Actual**: every site resolved. Beyond the plan's list, three further files carried
  sweep prose that the source-level grep found and that is now false:
  `.cwf/lib/CWF/TaskState.pm` (three sites), `.cwf/scripts/command-helpers/cwf-record-code-review-disposition`
  (two), and both exec SKILLs' over-cap cross-check bullet ("artefact swept"). All rewritten
  and hash-refreshed. Sites **deliberately unchanged**, because "sweep" there means something
  else: `dead-code-audit.md`, `WorkflowFiles.pm`, `MarkdownParser.pm`, `AgentScope.pm`,
  `retrospective-extras.md`, `stop-hooks-framework.md`, `central-template-pool.md`,
  `cwf-markdown-reader.md`, and `security-review-changeset:1661` (the `git add -N` sweep).
  16 manifest entries refreshed in two passes.
- **Deviations**: `.claude/skills/*/SKILL.md` are **not** recorded in `script-hashes.json`,
  so the two exec SKILLs needed no hash entry. The plan's list assumed they did.

### Step 5: Validation
- **Planned**: `prove -r t/` green, `cwf-manage validate` clean, source-level grep, AC7 check.
- **Actual**: `prove -r t/` — **113 files, 2264 tests, PASS**. `cwf-manage validate` — **OK**
  (the residual lines are the standing "reported, not a violation" workflow notices on
  pre-v2.1 tasks). Source-level grep: every remaining `sweep`/`swept` hit accounted for
  above. AC7: exactly one `review-report-preserve` invocation in each of the four files,
  each **before** that file's `security-review-classify` call (the review round moved it;
  the "exactly one site per skill" half is what AC7-as-restated asks for and is met).
- **Deviations**: none.

## Blockers Encountered

None. Three contract reversals were required and are recorded rather than absorbed:

1. **`run-attribution: unavailable (<reason>)` is now unreachable in discovery mode.**
   `run_attribution` returns an epoch *or* a reason, never both, so making "no epoch" a
   refusal retires that line. The plan's wording ("that line remains for every other
   attribution shortfall") is true only of `ledger-absent`/`ledger-unavailable`, which do
   have an epoch. Task 273's `TC-23`–`TC-26` asserted the opposite disposition and were
   rewritten to assert the refusal — deliberately, with the reasoning recorded in the test
   file: that disposition was safe *because* the sweep guaranteed anything on disk was this
   round's, and the sweep is what this task removes.
2. **The availability cost of (1).** A round whose marker aged out past `RUN_MARKER_TTL`
   (2h) now refuses the whole reconcile rather than reporting verdicts with their age
   unchecked. Fail-closed, and the recovery is to re-run; worth the owner's eye.
3. **`<=` in `classify_dir` excludes a report written in the same second as the boundary.**
   Real reviewers take minutes, but `t/review-report-preserve.t`'s over-cap fixture wrote
   one synthetically and started failing. Fixed in the fixture with `utime`, never a sleep.

**One known limitation, stated because no test in this repo can settle it.** FR6 puts a
`[CWF] WARNING:` on the hook's STDERR so a non-write — and, after the review round, the
destructive cross-round overwrite — reaches the session in the turn it happens. The hook
always `exit 0`s, and whether the harness surfaces an exit-0 hook's stderr to the session
is a harness behaviour with no in-repo record, which I did not verify. The tests assert
the bytes are on the right handle and not on stdout; they cannot assert the session sees
them. If the harness discards it, FR6's fail-open is still open with a green suite over
it. Raised by the robustness lens.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/277-bugfix-namespace-reviewer-captures-per-run/changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/misalignment.md`

### Round disposition

`changeset-context: present`. `run-attribution:` read `ok` on the first reconcile and
`ledger-absent` on the second — worth the owner's eye: `ledger-absent` means the
`SubagentStart` hook recorded no launch for this run, so the straggler refusal was
silently off. It does not discard any verdict (the marker was fine and the reports were
dated), and the deployment step if it recurs is `cwf-claude-settings-merge`.

**The security reviewer's first capture was a 17-byte stub** — the hand-back defect, now
at six observations. Its stored report classified `error`, so the monotonic gate admitted
a re-emit as an upgrade; recovered in full (10,567 bytes) and re-classified `findings`.
The existing backlog entry owns this.

**Twenty-six findings across five lenses; all but four applied.** The one that changed the
design: robustness 1 showed that ordering preservation *after* the classify made a round
unrecoverable whenever the classify refused — the reports would sit complete in scratch,
uncommitted, and the instructed re-run would overwrite them at the new boundary.
**Preservation now runs first, at the start of REDUCE**, in both exec SKILLs and both
skill docs. The security lens reached the same ordering from the opposite direction.

Recorded rather than applied, with the reasoning in each report's Author Response:
security 5 and 6 (both already-true observations), improvements 2 / best-practice 5 (the
exec SKILLs restate a table they link to — a real duplication, deferred because the same
lines were being structurally reordered this round), improvements 5 and robustness 7.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**FR8/AC7 remain partially met, as d-implementation-plan.md put to the owner.** The move
orders preservation correctly but leaves it a step a session can skip; only a `Stop` hook
removes that, and the hook is carried by its existing backlog entry. AC7 is met in its
restated form (one invocation site per skill, after the classify, checked by grep).

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The change is a net subtraction. One deleter removed, one comparison hardened in the one
place that already made it, one invocation reordered, and no new component, flag, cause
token or run-identity scheme. Files changed: 4 helpers/libs in the plan plus
`TaskState.pm` and `cwf-record-code-review-disposition` for prose, 4 skill/doc files for
the move, 4 more for prose, the manifest, and 5 test files.

## Lessons Learned
The review round, not the implementation, did the design work: 26 findings across five
lenses, all but four applied, and one of them changed the shipped ordering. The two
findings that were double-sourced — the preservation ordering (robustness and security,
from opposite directions) and the `overwrite_licensed` extraction (security, echoed by
best-practice at `g`) — were applied without argument and were the two that mattered. The
single-lens findings took longer to adjudicate and account for all four that were recorded
rather than applied.

Two operational frictions recurred and are worth naming: editing a hashed script costs a
`chmod` to the recorded mode afterwards (missed three times here, caught each time by
`validate`), and `run-attribution: ledger-absent` on this round meant the straggler
refusal was silently off for a review of the very subsystem under repair. The second is
backlogged; the first is the standing cost of the integrity model.
