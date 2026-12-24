# Block releases with known security issues - Implementation Execution
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1 to 9 of d-, in that order.

## Step Results

### Step 1: Shared text and version rules
- **Actual**: as planned.

### Step 2: The record (D1, D2)
- **Actual**: as planned.
- **Deviations**: a `### Security-Impact` line with leading blanks is read by the parser as the field, so it counts as an
  impact. e- (TC-1) expected "cannot be read".

### Step 3: Closing a phase (D3)
- **Actual**: as planned. Two existing tests changed verdict because of D3: `t/limit-decision-agreement.t` and
  `t/cwf-record-finding-resolution.t`. A `backlog` flag now settles only the finding it names, and is refused for a
  reviewer whose finding count cannot be read.

### Step 4: Finishing a task (D4)
- **Actual**: as planned.

### Step 5: The release check (D5 to D7)
- **Actual**: the script, the hook part and both records are in place. A branch push spends 0.10 s in the hook.
- **Deviations**:
  - `.githooks/pre-push` and its part were laid down by copy, not by the installer, which would also have rewritten
    `CLAUDE.md`, `.gitattributes` and `.cwf-rules`. The end-to-end test runs the installer's own route in a scratch project.
  - On any refusal the check returns before it compares impacts, so one refusal hides what the comparison would have said.
  - An issue whose impact was lowered but which is still in the backlog is listed, even if the changelog holds it as fixed.

### Step 6: The deny rule (D8)
- **Actual**: done.
- **Deviations**: a walk over the command's words, not a pattern. It cannot match one text in two ways, which was the plan's
  condition; a 100 kB near miss is timed in `t/trust-files.t`.

### Step 7: Docs
- **Actual**: as planned.

### Step 8: Finish the code
- **Actual**: the full suite passed (203 files, 4,318 tests), and `cwf-manage validate` was OK.
- An earlier run failed in four files. Three were mistakes in the new tests or a plan count. The fourth was a test that
  repeated an existing one, and it was removed: the case of a project's own `.githooks/pre-push` is covered by the general
  hook tests.

### Step 9: The rating pass (D9)
- **Actual**: `security-ratings.md` holds all 377 entries, and the script found the same UIDs in it and in `BACKLOG.md`.
  43 are security issues: 4 medium, 39 low, none high. The owner confirmed all of them through the question tool, the
  three open mediums one by one.
- How deep it went: the title and opening of every entry, a search for security wording in the rest, and the whole text of
  79. Not every low rating was checked against the code.
- The impacts are written. The two entries this task fixed are retired as fixed (one medium, one low), and the
  `CWF::IO` entry is cut down to its other half and renamed.
- **Open after this task**: 3 medium and 38 low. The next release is blocked until these three are fixed:
  - "Trusted tool-check layer is never re-checked at the point of use, and the obvious fix disarms the plugin"
  - "The v2.2 migration's git status runs programs from the target repo's config"
  - "Inspect what a preserved review report quotes before it is committed"

### Reviews
- **Round 1**: 11 findings, one important: the glossary said that an agent cannot answer the release confirmation, and it can,
  by making a terminal of its own. All 11 were fixed. Two of them changed the finish check: a renamed subtask no longer
  blocks it, and its message now helps with an entry retired without an impact. The owner judged the one privacy finding
  private, and the sentence was reworded; the old wording stays in this branch's earlier commits.
- **Round 2**, on the fixes: security, robustness and privacy found nothing. The others gave six minor findings on three
  points, all applied after this commit, so g-'s round reviews them: one pass instead of a search in the finish check, one
  routine for the impact line in two messages, and four repeated test lines.
- The full suite passed again after round 1's fixes (203 files, 4,318 tests).

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met: the owner's push of a real release tag to a scratch remote is g-'s
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
See Step Results.

## Lessons Learned
Count what was read from a record, not from memory: the first count of entries read in full was wrong.
