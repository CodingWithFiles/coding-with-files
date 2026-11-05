# Producer records the reviewed end tree - Implementation Execution
**Task**: 302.1 (chore)

## Task Reference
- **Tracker ID**: internal-302.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.1-producer-records-the-reviewed-end-tree
- **Template Version**: 2.2
- **Review Anchor**: 92f7e38b6fb2b5d5a1fbc59d0dfc9346ca42671c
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
Steps 1–6 of `d-`; code commits `4fd4c6d7` (Step 1) and `d7653f77` (Steps 2–6).

## Step Results

### Step 1: Marker and ref builder
- **Planned**: named `run_marker_text` args with `end`; `cwf_ref` in `CWF::TaskPath`; callers moved.
- **Actual**: as planned. TC-1.19 and TC-1.13 in `t/run-marker-contract.t`; four fixture
  writers moved to named args. Suite green.
- **Deviations**: none.

### Step 2: End tree and tree diff
- **Planned**: reorder; build E; tree-to-tree body and numstat; `# window-record`; masking.
- **Actual**: as planned; TC-1.1, 1.4, 1.7, 1.12, 1.14–1.18 added and green. No existing
  test needed changing.
- **Deviations** (both found by the new tests):
  1. `masked_by` runs over what `add -u` stages (`git diff --name-only -z`, index vs
     worktree), not over `@changed`. A path committed since the anchor under a directory
     then masked by a FIFO is in neither the anchor nor the worktree, so the anchor diff
     never lists it and E lost it as a deletion (TC-1.16 as written).
  2. The private index copy keeps the live index's mtime (whole seconds). A fresh mtime
     defeated git's racy-clean check, so a same-second, same-size edit was left out of E
     (TC-1.7 flaked). Rounding down only widens the check.
  3. `CWF::Validate::PerlConventions` `%GIT_Z_CALL_EXEMPT` (not in `d-`'s file list): the
     body call's shape changed, so its exemption pattern follows; the numstat count now
     takes `-z`, so its exemption is removed. `t/validate-perl-conventions.t` TC-14c updated.

### Step 3: Clean-filter refusal
- **Actual**: TC-1.8 (anchored `/file` and `dir/**`) and TC-1.9 green.
- **Deviations**: none.

### Step 4: Keepalive
- **Actual**: TC-1.10, TC-1.11 and the hooks case green. Probe confirmed the hooks case is
  not vacuous: without the prefix, `update-ref` and `add` fire both hooks.
- **Deviations**: none.

### Step 5: Interruption
- **Actual**: TC-1.5 (SIGINT, SIGTERM) and TC-1.6 green; TC-295-A3 gained the status assertion.
- **Deviations**: none.

### Step 6: Docs and exit
- **Actual**: `security-review.md` (records, exposure, exit-1 list); hashes refreshed;
  `prove -rQ t/` 157 files / 3237 tests green; `cwf-manage validate` OK. Live exit: below.

### Changeset review round 1 (`92f7e38b6fb2-1791630427`): all five lenses `findings`
Owner chose fix and re-review; fixes in `c56d73ab`.
- Applied: robustness 1 (utime fatal), 2 (reset by rule pathspec; also resets a path the
  anchor diff cannot list); security 1 (sweep not yet there, removal recipe), 2 (exemption
  matches the whole argument list, with a negative test); misalignment 1 / improvements 1 /
  best-practice 1 (`begin_review_run` returns the parsed marker; `keep_end_alive` takes
  arguments, keyed as review-report-preserve keys); misalignment 2 (stale comment);
  best-practice 2–4 (odd-argument guard, comment wrap, test nit).
- Deferred: the fourth `real_git` copy in tests (improvements 3 / misalignment 3) → move to
  `CWFTest::Fixtures` when next touched.
- Not changed: inline diff-hardening flags (improvements 2; predates this task, and the `-z`
  exemption matches the literal call).
- Noted, not changed (robustness advisories, both fail closed): a configured LFS clean
  filter on a changed or deleted path now exits 1; `core.safecrlf=true` makes `git add`
  stop the run, as a commit would.

### Changeset review round 2 (`92f7e38b6fb2-1791631588`): all five lenses `findings`
Owner chose fix all and re-review.
- Applied: security 1 / robustness 1 (a reset spec still negative after the substitution
  exits 1; not reachable from today's three rule sources, so untested); security 2 /
  best-practice 3 (TC-1.5 checks its `open` and kills only a numeric PID); best-practice 1 /
  misalignment 3 (removal recipe uses `update-ref --stdin`; repo-wide prune and reflog
  caveat); best-practice 2 (`cwf_ref` guard); misalignment 1–2 (`end` in the marker POD and
  `begin_review_run` args; `Output:` header); improvements 1 / misalignment 4 (`marker_of`
  uses `scratch_of`); robustness advisory (untracked `add` and `check-attr` run in 256-path
  batches; TC-1.4b, 600 paths).
- Not changed: per-run disk cost of untracked files (the 302.5 sweep owns it); library git
  calls without the hooks prefix (read-only commands, which run no hook).

### Changeset review round 3 (`92f7e38b6fb2-1791632381`): security, improvements, robustness `no findings`
Fixes in `1405dab0`. Owner chose to fix the two doc findings and close without round 4.
- Applied: misalignment 1 (`perl.md` and `git-path-output.md` drop the exemption counts
  rather than restate them); misalignment 2 (test comments no longer describe `add -N`).
- Not changed: best-practice 1 (a fourth wrapper for two direct calls, each with a stated
  reason; below the Rule of Three); best-practice 2 (restyling an untested fail-closed guard
  adds risk and changes no behaviour).

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.1-chore-producer-records-the-reviewed-end-tree/changeset-reviews/implementation-exec/92f7e38b6fb2-1791632381/best-practice.md`

### Improvements Review

**State**: no findings

### Robustness Review

**State**: no findings

### Misalignment Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.1-chore-producer-records-the-reviewed-end-tree/changeset-reviews/implementation-exec/92f7e38b6fb2-1791632381/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 delivered; three changeset review rounds, fixes in `c56d73ab`, `f41ef613`,
`1405dab0` and `b5833f25`. `prove -rQ t/` 157 files / 3238 tests green;
`cwf-manage validate` OK.

## Lessons Learned
See `j-retrospective.md`.
