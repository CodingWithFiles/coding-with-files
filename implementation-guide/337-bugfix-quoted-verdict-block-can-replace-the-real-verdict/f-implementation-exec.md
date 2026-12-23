# Quoted verdict block can replace the real verdict - Implementation Execution
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md
- [x] Prerequisites met
- [x] Steps executed in order
- [x] Step results recorded
- [x] Deviations recorded

## Step Results

### Step 1: Show the defect
- **Actual**: the new tests failed on the unchanged code. A report with the reviewer's `findings` and a quoted
  `no findings` after it read `no findings` (TC-D4b). In capture, a clean later message replaced a kept report that held
  two blocks, and one whose reviewer had written `state: error`.
- **Deviations**: none

### Step 2: The one reading (D1)
- **Actual**: `_read_verdict` replaces `_valid_verdicts`. `classify_text`, `verdict_detail`, `verdict_fault` and
  `holds_verdict_fence` rest on it or on its opener pattern. `classify_message`, `verdict_summary` and `$CLASSIFIER` are
  gone, so the hooks no longer start a process to classify a report.
- **Deviations**: none

### Step 3: Capture (D2, D3)
- **Actual**: as planned. The stop hook's header points to the module's rule.
- **Deviations**: none

### Step 4: The explanations (D4)
- **Actual**: as planned
- **Deviations**: none

### Step 5: Documents (D5)
- **Actual**: "Layout" in the shared rules is the one statement; the others link to it or lost their copy. The search was
  wider than planned, as promised in d-'s second round: every "last" near "block", "one" or "wins", bold or not, and
  "monotonic", "position-independent", "verdict-less", "not an upgrade", "valid verdict" and the old `State:` line. It
  found four more places: the two-mode paragraph and the "Monotonic refusal" item in `security-review.md`, the
  shared-rules bullet that told a reviewer the last block is read, and the classifier's header. What is left is either
  about something else or still true.
- **Deviations**: the comment in `plan-round-resolve` also claimed that no line of a diff can open a verdict block. That
  is wrong for an unchanged line, which starts with a space, and the comment now says so.

### Step 6: Check
- **Actual**: full suite 198 files, 4229 tests, PASS, on the final work. `cwf-manage validate` OK. All 4,381 preserved reports were read
  under both rules: 4,363 read the same, and 18 changed from `findings` to `error`. Those are the 15 old reports with text
  after the block and the three files merged by hand in Task 306, as predicted. A kept report is read for its verdict only
  while its round is being recorded, and closure reads the round file, so no closed phase reopens.
- **Deviations**: none

### Review rounds
- **Round 1**: ten minor findings from four lenses, all applied. The main ones: each report was parsed twice for one
  answer; some comments and one sentence still described the old capture rule; the new table repeated existing tests.
- **Round 2**: two minor findings, both applied. Deleting the repeated tests had also removed the only case of two blocks
  that agree, and the parser's refusal of scalar context had no test.
- **Round 3**: all six lenses clean

**Size**: 420 lines added and 468 deleted, tests and documents included and the hash file left out: 48 fewer than before.
Changed lines are well over the expected 330. The excess is the tests that moved into one table, and the documents that
held copies of the old rule.

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] Success criteria from a-task-plan.md met, subject to g-
- [x] Requirements from b-requirements-plan.md addressed
- [x] Design in c-design-plan.md followed
- [x] No planned work deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
A quoted verdict block can no longer replace the reviewer's own. A report has a verdict only when it holds one block, and
nothing follows it; any other report reads `error` and says why.


## Lessons Learned
Before deleting a test as a duplicate, find the row that would fail in its place.
