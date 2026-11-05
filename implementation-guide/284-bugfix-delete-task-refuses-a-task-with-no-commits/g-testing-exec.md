# delete-task refuses a task with no commits - Testing Execution
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.2
- **Review Anchor**: b81471812c6d401c7f9427aed5d67afdff6b19ae
- **Reviewers launched**: security,best-practice

## Goal
Execute `e-testing-plan.md` against the helper as committed at the implementation
checkpoint (`b8147181`), and verify AC1–AC3 of `b-requirements-plan.md`.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Red first (AC2)
TC-1 and TC-2 were run against the unmodified helper at the start of implementation
exec and failed with the reported bug: `task already merged to main (squash commit
<base sha>)` for a task with no commits (`f-implementation-exec.md` Step 1). They
pass now.

**The review-found regressions have no red of their own.** TC-14, TC-17 (`GIT_DIR` /
`GIT_WORK_TREE`) and TC-19 (`core.worktree` below the repository) guard fail-opens
that the security reviewer *reproduced* against intermediate, uncommitted versions
of Check 8 (rounds 1–3, `f-implementation-exec.md`). Those versions were never
committed, so these tests were not run against them; against the unmodified helper
they fail only on message text, which is not the defect. Their red evidence is the
reviewers' reproductions, cited in each round's report, not these tests.

### Functional Tests — `t/task-workflow-delete-merged.t`
The plan's 13 cases grew to 22 during implementation exec, and to 25 here after the
supplementary review (below), as review rounds closed further cases; every addition is listed in `f-implementation-exec.md` under its
round. Subtest numbers below are the file's order, TC ids its labels.

| Test ID | Test Case | Expected | Status |
|---------|-----------|----------|--------|
| TC-1  | no commits, branch on main's tip | deleted, exit 0 | PASS |
| TC-2  | no commits, main moved past the branch point | deleted | PASS |
| TC-3  | fast-forwarded merge, with and without `--force` | refused, own commit cited | PASS |
| TC-4  | main moved on past the merged task | refused, own commit, not main's tip | PASS |
| TC-5  | baseline edited to the branch tip | refused | PASS |
| TC-6  | baseline missing / malformed | refused | PASS |
| TC-7  | baseline well-formed but unreachable | refused | PASS |
| TC-8  | no `refs/heads/main` | refused, names `versioning.main_branch` | PASS |
| TC-9  | Check 9's read fails (tip object removed) | refused by Check 9 | PASS |
| TC-10 | tag named `main` on an older commit | refused | PASS |
| TC-11 | tag named after the task branch at its baseline | work protected | PASS |
| TC-12 | cwd reached through a symlink | refused | PASS |
| TC-13 | task tree symlinked outside the repository | refused | PASS |
| TC-14 | `GIT_DIR` exported, run from a subdirectory | refused before any git call | PASS |
| TC-15 | from a linked worktree: no commits / merged | deleted / refused | PASS |
| TC-16 | `versioning.main_branch` = `trunk`: no commits / merged | deleted / refused citing trunk | PASS |
| TC-17 | `GIT_WORK_TREE` (two placements), `GIT_COMMON_DIR` | refused | PASS |
| TC-18 | `core.worktree` set after the merge | merged task still found | PASS |
| TC-19 | `core.worktree` below the repository, set before the merge (review repro) | refused by the positive control | PASS |
| TC-20 | task tree never committed to the trunk | refused, "commit it there" | PASS |
| TC-21 | config: not JSON, `null`, not an object, `versioning` scalar, `main_branch` array, invalid name, dangling link | refused, each with its cause | PASS |
| TC-22 | separate git dir: no commits / merged | deleted / refused | PASS |
| TC-23 | merged task whose directory is a symlink (supplementary repro) | refused | PASS |
| TC-24 | nested task tree whose config names `trunk`, stale `main` | refused against `trunk` | PASS |
| TC-25 | valid but hostile trunk name (U+202E) | escaped in the refusal | PASS |

Every refusal case asserts that the directory and task branch survive.

### Regression (AC3)
- `prove -r t/`: Files=132, Tests=2723, **PASS** (after the supplementary fixes below;
  2720 at the implementation checkpoint).
- `t/task-workflow-delete-stack.t`: PASS. **AC3 deviation** (recorded in
  `f-implementation-exec.md`, round 3): its fixture gained one line committing the
  task tree to main, as `/cwf-init` does; assertions unchanged.
- `t/taskstack-hook.t` (K5 drives delete), `t/versioning.t`, `t/cwf-version-tag.t`
  (the `tag_at` path now through `main_branch`): PASS within the full run.
- `cwf-manage validate`: OK.

### End-to-end
In a scratch clone of this repository (branch at `b8147181`, a local `main` from
`origin/main`): `task-workflow create --task-num=285 …`, `git checkout -b
chore/285-smoke-test-delete`, `task-stack sync`, then `task-workflow delete 285` →
`[CWF] deleted task 285 (task branch, directory, stack entry)`, exit 0; branch and
directory confirmed gone. This is the reported flow; before the fix it refused.
Clone removed afterwards.

### Non-Functional Tests
- **Usability (NFR2)**: every refusal asserts its message text (above).
- **Security (NFR4)**: TC-5, TC-10–TC-14, TC-17–TC-21.
- **Reliability (NFR5)**: TC-6–TC-9, TC-20, TC-21; all refusals leave state intact.
- **Performance (NFR1)**: measured on this repository (330 commits on main): Check 8's
  three queries — the path-limited `rev-list` for Task 283's directory plus the two
  `rev-parse --verify` lookups — took 0.010 s wall clock together.

### Supplementary review of the final code (owner-requested)
The implementation checkpoint moved the review anchor past the post-round-4 edits,
so this phase's changeset held only this file. The owner chose a supplementary
security + robustness pass over `git diff 334d66d..b814718` of the two code files and
the tests (scratch `task-284/supplementary-final-code.diff`). It ran outside the
capture path, so the reports are not preserved as files; their findings and
dispositions are recorded here.
- **Security — merged task with a symlinked directory is deleted (reproduced).** The
  task path was realpath'd, so git was asked about the link's target, which it never
  recorded; the positive control checks only the task tree, so it passed. **Fixed**:
  anything below the task tree being a symlink refuses. TC-23.
- **Robustness — trunk read from the git root's task tree, not the one in use.** In a
  nested layout the git-root config is absent, the trunk defaults to `main`, and a
  stale `main` holding the tree but not the task reads a merged task as unmerged.
  **Fixed**: the config is read from the resolved task tree (`$rbase`). TC-24. This
  reverses round 3's "read where `tag_at` reads"; correctness first.
- **Security (low) — a valid but hostile trunk name (U+202E) echoed raw.** **Fixed**:
  the raw name reaches git only as `refs/heads/<name>`; every message uses the
  escaped form. TC-25.
- Robustness advisory — TC-21's `null` case assumes JSON::PP ≥ 4 (`allow_nonref` on by
  default); accepted: core JSON::PP on supported Perls is 4.x. Both reviewers found
  the remaining post-round-4 edits fail closed.
- Re-verified: 25 cases pass; `prove -r t/` Files=132, Tests=2723, PASS;
  `task-workflow.d/delete` → `270c6be3…`; `cwf-manage validate` OK.
- **Security pass on the fix delta** (`task-284/supplementary-delta.diff`): all three
  fixes correct, none reopens a permissive path. One low finding: path-derived text
  (the task-tree path, the config path, the git common dir) was still echoed raw in
  three refusals. **Fixed**: each goes through `printable`. No test added (a path
  with control bytes needs a nested never-committed tree; the escaping is the same
  function TC-25 exercises). Helper → `30156114…`.

## Test Failures
None at this checkpoint.

## Coverage Report
No line-coverage tool is in use for helpers. Each branch of Check 8 has at least one
case: environment refusal (TC-14, TC-17), main-tree derivation both ways (TC-22 vs
the rest), config absent / present / malformed (TC-1, TC-16, TC-21), invalid and
missing trunk (TC-21, TC-8), containment (TC-13), positive control (TC-19, TC-20),
merged and not merged (TC-3, TC-1). Not exercised by a case: `capture_git` returning
-1/-2 (fork failure, signal), and the tip-tree cross-check firing (history walk and
tip disagree), which needs a corrupted commit-graph to provoke.

**Correction to `f-implementation-exec.md`, round 4**: it says the post-round-4 edits
are "each covered by a test". The tip-tree cross-check is not; it is a second,
fail-closed reading behind a walk that the other cases already exercise. Accepted as
untested rather than faked with a stub.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/changeset-reviews/testing-exec/b81471812c6d-1790362301/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 25 cases, the full suite and the end-to-end create-then-delete pass. AC1 and AC2
met; AC3 met with the recorded fixture deviation.

## Lessons Learned
The supplementary review of committed-but-unreviewed code found a real fail-open;
the gap it covered is worth closing in the workflow. See `j-retrospective.md`.
