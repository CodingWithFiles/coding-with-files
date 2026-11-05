# fix the f- review findings - Testing Execution
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.2
- **Review Anchor**: cab2585ada5ad6931066e0570fb89dea48b2a883
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (not root; permission cases ran, none skipped)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none at g-)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
"Red before" was observed at f- Step 1, before any fix (f- Step Results). The g- run is
the targeted re-run of the 8 files at `cab2585a`: 219 tests, PASS.

| AC | Case | Red before | Green at `cab2585a` |
|----|------|------------|---------------------|
| AC1(a) | TC-1a: root 0000, checkout path with a space → one line, detail + "refusing to delete", no `line N` | yes | PASS |
| AC1(b) | TC-1b: Call 1 names an unreadable inner directory (regression) | — | PASS |
| AC1(c) | TC-1c: broken tree through `resolve_arg` / `find_children` → 65 (regression) | — | PASS |
| AC1(d) | TC-1d: prefix not at the start → passed on (exit 255), not refused; nothing changed | yes (1 / 0) | PASS |
| AC2 | TC-2: two withheld subtrees → `[1/1.1]` and `[1/1.2]`; a withheld task gets no command; a clamped one keeps it | yes | PASS |
| AC3 | TC-3: 0400 task directory → `list` croaks, prefix at the start, `diag_path` rendering | yes (`[]`) | PASS |
| AC3 | TC-3r: status walker cases (regression) | — | PASS |
| AC4 | the `enumerate_tasks` doc against `_version_preorder` (by reading) | n/a | holds |
| AC5 | TC-5: 0000 and 0300 root → exit 1, no write; ancestor 3 → 1; subtask still 3; POD names both | yes (13 / 3) | PASS |
| AC6 | TC-6: closed POD, open POD, `__END__`, indented `__END__`, a comment (regression), 0000 file, 0300 directory, root behind a 0000 parent, symlinked root, crafted `): ESC LF` name; no warning escapes; source rules unchanged after a heredoc `__END__`; this repository has none | yes | PASS |
| AC7 | TC-7: `$TASK_NUM_RE` flags contain `aa`; U+0661 rejected (regression) | yes | PASS |
| AC8 | TC-8: the fix text names the directory by its label, with no `(withheld)` | yes | PASS |
| AC9 | `prove -r t/` 146 files / 2961 tests PASS (f-, after the review fixes); `cwf-manage validate` OK | — | PASS |

### Non-Functional Tests
- **Security**:
  - TC-1d (an error carrying the prefix text cannot relabel itself);
  - TC-6's crafted name (no control byte in any field);
  - TC-2 (no placeholder inside a command).

  All PASS.
- **Reliability**: every unreadable case ends non-zero or as a violation. None reads as
  absent, empty or passing.
- **Performance (NFR1)**: no new traversal. The hook walk is the existing `find`, plus
  one `lstat` per root and one mode test per directory it already visits.
- **NFR3 net SLOC**: **+56** against a target of ≤ +40, measured with the parent's
  counter (`f61c587b..cab2585a`, production `.cwf/` only, no blank lines, comments or
  POD). **Missed.**
  - PerlConventions accounts for +41. This is the fail-closed hook walk, which grew
    with three review-driven additions: the d- warning-to-row conversion, and the f-
    symlinked-root check and whole-message match.
  - The rest: PhaseSetHistory +3, WorkflowFiles +6, delete +2, record-phase-sets +6,
    Consistency −2.
  - Reported, not trimmed: each line answers a recorded finding.

## Test Failures
None at g-. The f- failures are recorded there: two test-only corrections, and the TC-6
fixture move.

## Coverage Report
Every new or changed branch has a case:
- the anchored handlers (both delete traps, `root_unreadable` through both callers);
- each `hook_unreadable` source (root `lstat` error, symlinked root, directory mode,
  opendir warning, unreadable file);
- the `list` croak;
- both label paths in PhaseSetHistory.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC9 hold, with AC3 and AC5 as amended at c-. Every fail-first case was red before
its fix and is green now. NFR3's SLOC target was missed (+56 against ≤ +40), for the
reasons above.

## Lessons Learned
See j-retrospective.md § Key Learnings.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings
