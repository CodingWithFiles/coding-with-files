# re-hierarchy the task 1s under a rollup - Testing Execution
**Task**: 289.1 (chore)

## Task Reference
- **Tracker ID**: internal-289.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: chore/289.1-re-hierarchy-the-task-1s-under-a-rollup
- **Template Version**: 2.2
- **Review Anchor**: 72f228f556935c7d14e59542f1bcbe73fc819447
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
| Test ID | Test Case | Expected | Actual | Status |
|---------|-----------|----------|--------|--------|
| TC-1 | Placement + tree scan (AC1) | old paths gone, new exist, scan silent | `implementation-guide/` holds only `1-chore-rollup` at `1-*`; it holds 1.1–1.3 and the 7 rollup files; `task-289.1/tree-check.pl` printed nothing at `72f228f5` (positive control in f- Step 4) | PASS |
| TC-2 | Commit shape (AC2) | commit 1: 10 R100 only; commit 2: `1 1` ×3 | `8cea0fef`: `10 R100`, 0 insertions/deletions; `9996b6a5`: `1 1` on each of the three `a-plan.md`; headers read `1.1 (feature)`, `1.2 (bugfix)`, `1.3 (chore)` | PASS |
| TC-3 | History (AC3) | each file traces to its first add | 1.1: `604201de` ×2; 1.2: `050de75f` ×4; 1.3: `aaf76a16` ×4 (all 10 files, `log --follow --diff-filter=A`) | PASS |
| TC-4 | Rollup (AC4) | a- Finished, rest Skipped; 1.1–1.3 at 100% | `workflow-manager status 1 --workflow` (the backing of `/cwf-status`): rollup 100%, a- Finished, b/d/e/f/g/j Skipped, 1.1/1.2/1.3 each 100%. a- names the three moves and why | PASS |
| TC-5 | Baseline (AC5), pre-refresh | `OK`; 3 no-templates; 5 withheld; nothing else off-set | `validate` OK; `--verbose`: no-templates 1.1, 1.2, 1.3 (plus baselined 2, 3); off-set 24, 5, 7 (baselined); "5 phase baseline entries name no task (withheld)"; 7 baselined | PASS (pre-refresh half) |
| TC-6 | Only the header was needed | no header/consistency complaint | none after any commit; FR2 fallback not triggered | PASS |

**TC-5 post-refresh (PASS).** The owner ran `update-phase-baseline` in a terminal:
3 adds (no-templates 1.1, 1.2, 1.3) and "dropping: 5 entries naming no task". The
diff is exactly FR5's set: 3 no-templates plus 2 off-set entries under old `1-*` keys
are dropped, and the 3 new keys are added. Committed as `56639e18`, which touches only
`phase-baseline.json` (3+/13−). Plain `validate`: `OK`, 10 baselined, no withheld
line.

**TC-1 at the tip (PASS).** The tree scan printed nothing at `56639e18`.

`1.2`'s `f-rollout.md` and `1.3`'s `g-maintenance.md`/`validation.md` do not appear in
the rollup's status tree or in off-set reporting: subtask off-set files are not scanned
(BACKLOG "validate does not report off-set phase files in subtasks"). Expected by FR5.

### Non-Functional Tests
- **Reliability (AC6)**: `validate` OK after all four commits (f- records 1–3).
  `prove -r t/` at `72f228f5`: `Files=141, Tests=2874`, `Result: PASS`.
- **Task stack**: `task-stack list` → `289`, `289.1`.
- **Security (NFR4)**: `git diff --stat 23ca6181..HEAD -- .cwf .claude` is empty.

## Test Failures
None.

## Coverage Report
Every AC in `b-` has a passing case.

## Review: testing-exec

### Security Review

**State**: no findings

Summary: Markdown task records plus a phase baseline that only re-keys three moved entries and drops two stale ones, so no suppression is widened; nothing under .cwf or .claude changed

`security-review-changeset` warned `could not restore intent-to-add state` (a background
git process held `index.lock`). Five untracked stubs were left staged as intent-to-add.
The four that do not belong to this phase were unstaged with `git reset` before the
checkpoint; the artefact had been written before the failed restore and is complete.
Recorded in BACKLOG.

### Best-Practice Review

**State**: no findings

Summary: wf Markdown records and a baseline JSON re-key; the listed Claude Code, Perl, Go and Postgres guidance has nothing to apply to it

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC6 pass. Four commits in place (`8cea0fef`, `9996b6a5`, `3bcdf497`, `56639e18`);
`validate` OK with 10 baselined; tree scan silent at the tip. Next: j- (ff-only merge back
into the 289 branch).

## Lessons Learned
See j-retrospective.md. In short: TTY-guarded owner steps need "own terminal, not `!`"
in the plan, and the intent-to-add restore can fail silently under lock contention.
