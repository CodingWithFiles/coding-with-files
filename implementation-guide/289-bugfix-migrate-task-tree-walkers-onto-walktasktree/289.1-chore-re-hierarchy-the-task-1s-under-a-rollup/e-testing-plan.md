# re-hierarchy the task 1s under a rollup - Testing Plan
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Template Version**: 2.1
- **Review Anchor**: c16431be5e7b28097b84ba64f15a22e5fc7dcd0b

## Goal
Check `b-` AC1–AC6 on the live repository after the re-hierarchy.

## Test Strategy
### Test Levels
- **Acceptance only.** No code changes, so no unit or integration tests. Each case
  below is a command run on the 289.1 branch, with its output recorded in `g-`.
- **Regression**: `prove -r t/` at the tip (AC6); some tests scan the live tree.

### Test Coverage Targets
- Every AC in `b-` has at least one case; every case names its AC.
- This plan covers parent TC-P3, with one stated difference: TC-P3's "baselines the
  same warnings as before" is replaced by `b-` FR5's exact diff (two off-set entries
  drop). The `check_task_level` half of TC-P3 belongs to 289.2 (TC-P4).

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1, FR6): placement and tree rules**
  - **Given**: commits 1–3 are in.
  - **When**: list `implementation-guide/` and run `<scratch>/task-289.1/tree-check.pl`
    (d- Supporting Changes; D1's patterns).
  - **Then**: the three old paths are gone, the three new ones exist, and the scan
    prints nothing. Run again at the tip. Source and output are in `f-`.
- **TC-2 (AC2, FR2, FR3): commit shape**
  - **Given**: commits 1 and 2.
  - **When**: `git diff --stat -M` on commit 1; `git diff --numstat` on commit 2.
  - **Then**: commit 1 is 10 renames at 100% similarity and nothing else; commit 2
    changes one line in each of the three `a-plan.md` files and nothing else. Line 2
    of each reads `**Task**: 1.1 (feature)`, `1.2 (bugfix)`, `1.3 (chore)`.
- **TC-3 (AC3, FR3): history**
  - **Given**: the tip.
  - **When**: `git log --follow --diff-filter=A --format='%h %ad' --date=short` on
    each of the 10 moved files.
  - **Then**: each names the commit that first added it at its old path. The 10
    results are in `g-`; the three `a-plan.md` files give `604201de`, `050de75f`,
    `aaf76a16`.
- **TC-4 (AC4, FR4, NFR2): the rollup**
  - **Given**: commit 3.
  - **When**: `workflow-manager status 1 --workflow`, `/cwf-status`, and read the
    rollup's a-.
  - **Then**: a- Finished, b/d/e/f/g/j Skipped; `1-chore-rollup` listed with 1.1,
    1.2, 1.3, all at 100%; a- says why the rollup exists and names the three moves.
- **TC-5 (AC5, FR5, FR7): baseline**
  - **Given**: commits 1–3, before the refresh.
  - **When**: `validate`, then `validate --verbose`.
  - **Then**: `OK`; 3 `no-templates` (1.1, 1.2, 1.3); 5 entries withheld; no other
    warning outside FR5's set.
  - **When**: the owner runs `update-phase-baseline`.
  - **Then**: exactly 5 drops and 3 adds, matching FR5. After commit 4, plain
    `validate` reports 10 baselined and nothing stale.
- **TC-6 (FR2 check): only the numbered header was needed**
  - **Given**: each commit.
  - **When**: `validate`.
  - **Then**: no consistency or header complaint about 1.1–1.3. Any would trigger the
    FR2 fallback (d- Step 2) and be listed in `f-`.

### Non-Functional Test Cases
- **Reliability (AC6, NFR5)**: `validate` `OK` after each of the four commits;
  `prove -r t/` passes at the tip.
- **Task stack**: after commit 3, `task-stack list` shows `289`, `289.1`.
- **Security (NFR4)**: `git diff --stat` over the subtask touches nothing under
  `.cwf/` or `.claude/`; commit 4 changes only `phase-baseline.json`.

## Test Environment
### Setup Requirements
- The live repository on the 289.1 branch; the owner at a terminal for
  `update-phase-baseline`.
- `<scratch>` is `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files`.

### Automation
- None beyond `prove -r t/`; the checks are one-off commands, recorded in `g-`.

## Validation Criteria
- [ ] TC-1 to TC-6 pass, with output recorded in `g-`.
- [ ] Non-functional checks pass.
- [ ] Any failure stops the subtask before the merge back (d- stop rules).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
