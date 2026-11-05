# Hours-based estimation and active-hours measure - Testing Execution
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.2
- **Review Anchor**: 60ae4132f2da30dbba8aaa16ede1b21c21d3e7a5
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (tempdirs only; `CLAUDE_CONFIG_DIR` and `HOME` set to tempdirs in every helper run)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
Run on the f- checkpoint tree (`60ae413`). Evidence is the per-subtest `prove -v` output of
`t/active-hours.t` (21 subtests), `t/cwf-active-hours.t` (9), `t/checkpoint-anchor.t`
(subtest 28) and `t/template-copier-standing-requirements.t` (TC-N).

### Functional Tests
| Test ID | Test case | Where | Status |
|---|---|---|---|
| TC-1 | Templates carry hours, not days | TC-N (run red before the template edit, green after) | PASS |
| TC-2 | Hand-computed hours; `GAP_CAP` active, `GAP_CAP`+1 wait | active-hours 8, 11 | PASS |
| TC-3 | Parallel subagents give the merged span | active-hours 11 | PASS |
| TC-4 | Determinism: reverse creation order, equal timestamps, same first shape change | active-hours 8, 20 | PASS |
| TC-5 | Interleaved tasks; `280.1`, `2800` excluded | active-hours 12 | PASS |
| TC-6 | Boundary split; amend; epoch vs ISO pin | active-hours 9, 13 | PASS |
| TC-7 | Pre-first-boundary to that phase; other-branch unattributed; pre-branch not counted (design rule, owner-confirmed) | active-hours 13 | PASS |
| TC-8 | Renamed branch counts; detached `HEAD` unattributed; phases + unattributed = total | active-hours 14 | PASS |
| TC-9 | Open phase rules, zero boundaries, all terminal | active-hours 15 | PASS |
| TC-10 | Unmeasured, n/a, empty tree (totals undef), full rename/move/retype matrix, global no-recognised-kinds | active-hours 4, 5, 16, 17; helper 4, 5 | PASS |
| TC-11 | `baseline_get` incl. each `%CUT_SHORT` case | checkpoint-anchor 28 | PASS |
| TC-12 | Helper exits 0/1/2, re-thrown bug, baseline off cases | helper 1–3, 6, 8 | PASS |
| TC-13 | Boundary parsing | active-hours 9 | PASS |
| TC-14 | Document checks (below) | grep | PASS |

**TC-14 (grep, recorded here).** Both guidance sites (`cwf-retrospective/SKILL.md`,
`workflow-steps/retrospective.md`) name `cwf-active-hours`, link
`glossary.md#active-hours`, and state the refusal rule ("exits non-zero … do not
substitute estimated figures"). The glossary has exactly one `## active hours` entry with
the rule, the "What it cannot see" cases and "Advisory only". The launch-ledger paragraph
now scopes the rejection to run/reviewer attribution and gating, with the carve-out.
The helper's header (`ADVISORY ONLY`) and `--help` ("Advisory only: never a gate, never
run or reviewer attribution") state the limit; the `--help` text is also asserted in
helper subtest 2.

### Non-Functional Tests
- **Security (NFR4)**: markers absent from all output (active-hours 6, helper 7);
  symlinked session and subagents directories, symlinked file and FIFO not read, with an
  `alarm` guard, and a vanished file counted `unreadable` (active-hours 19);
  `cwd_confined` cases (7); environment refusals (helper 3; the `chmod 0000` case ran and
  was not skipped); logging `git` wrapper shows no bad baseline value reaches git
  (helper 8); projects tree identical before and after (helper 9). PASS.
- **Performance (NFR1)**: target only. Live run at f-: 5.0 s wall for 26 files and 3549
  entries.
- **Usability (NFR2)**: one decimal place (helper 1). PASS.
- **Reliability (NFR5)**: counts on the diagnostics line (helper 1). PASS.

### Regression
Full suite: 117 files, 2436 tests, PASS.

## Test Failures
None.

## Coverage Report
No coverage tooling (e-); the traceability table in e- is the target, and every AC
except AC5/AC6 (j-) has a passing test above.

## Review coverage gap (carried from f-)
The fixes applied after f-'s review round went into f-'s checkpoint, which is this phase's
anchor. So neither f-'s five-lens round nor this phase's round reviewed them. They
are listed in f- under "Changeset review fixes". They are all tested (suite green), but
unreviewed. Whether to run a supplementary round is the owner's decision.

This phase's own round was also thin. It was launched before the results above were
written, so both reviewers saw only the template stub and the sandbox placeholder
dotfiles.

## Review: testing-exec

### Security Review

**State**: no findings

Summary: testing-exec changeset is an unfilled testing-exec template stub plus 17 empty sandbox placeholder dotfiles; no code, commands, env use or untrusted-string interpolation

### Best-Practice Review

**State**: no findings

Summary: testing-exec changeset holds only sandbox placeholder dotfiles and an unfilled testing template, so there were no tests or results to check against Perl testing practice

Reconcile: `changeset-context: present`, `run-attribution: ok`.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass. Full suite `prove -r t/`: 117 files, 2436 tests, PASS (baseline
115 files, 2404 tests). `cwf-manage validate`: OK (at the f- checkpoint). One open item
goes to the owner: the review coverage gap above.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
