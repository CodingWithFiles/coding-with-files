# History scan misses reused-content file names - Implementation Execution
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Step Results

### Step 1: Failing tests
- **Actual**: eight new subtests in `t/cwf-privgrep.t`, one in `t/privacy-commit.t`, one in
  `t/history-scrub.t`. On the unchanged scanner every case of TC-1 to TC-8 failed for its own
  reason, except the parts that pass today at the top of the repository and the commit record
  header (guard). The guards of TC-9, TC-11 and TC-12 passed.
- **Deviations**: d- did not list `t/privacy-commit.t`; e- added it for the commit check.

### Step 2: One lookup of the repository's top
- **Actual**: as planned. `baseline` without a work tree now says that it needs one.

### Step 3: Two parsers
- **Actual**: as planned. One pattern reads both listings of `tree_entries`. The word a tree
  record has before its id is matched as `blob` or `commit` only: a looser match would read an
  index record's stage number as its id.

### Step 4: The scans
- **Actual**: as planned. The zero-id skip in the history reader is gone: only a deletion has a
  zero id there, and it is passed over by its mode.

### Step 5: Comments, hash and validation
- **Actual**: comments updated, sha256 refreshed, mode 0500 restored. `cwf-manage validate`: OK.
- **Size**: the scanner has 91 lines added and 66 removed, 25 net, under the goal of 40.
- **Full suite**: 193 files, 3,942 tests. One failed: the new case in `t/history-scrub.t`, whose
  expectation was wrong (below). That file was corrected and passes on its own; the full suite
  runs again in g-.
- **Deviation from e- TC-6**: `rewrite` scans the origin before it starts, so it now finds the
  name there and stops with nothing rewritten; it never reaches `verify`. The case checks both:
  `verify` run on a rewritten copy that has the two files, and `rewrite` stopping early.

### Step 6: Scan time
- Done in g-, as planned.

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (Step 6 belongs to g-)
- [x] All requirements from b-requirements-plan.md addressed; NFR1 is measured in g-
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Complete. One review round, two minor findings, both declined.

## Lessons Learned
One parser for two listing forms must name the words it allows: a loose word would have read a stage number as an id.
