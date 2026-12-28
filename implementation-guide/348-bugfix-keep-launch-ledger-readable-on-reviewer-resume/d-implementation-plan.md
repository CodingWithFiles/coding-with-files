# Keep launch ledger readable on reviewer resume - Implementation Plan
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Template Version**: 2.2

## Goal
Implement Keep launch ledger readable on reviewer resume following the approved design and requirements.

## Trade-offs
- **Spends / buys**: spends Simple (a second pass in the clearing, three more words in one output line) and buys Correct (late reports are caught again after a resume, and a damaged ledger is no longer reported as a missing hook)
- **Expected size**: 150
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm` - `read_ledger` skips a line whose id it already holds. Comments: the one above `read_ledger`, "WHY NOT THE LEDGER", `$RUN_LEDGER_BASENAME` and `REVIEW_RETENTION`
- `.cwf/lib/CWF/ArtefactHelpers.pm` - `_compact_lines` keeps or drops all lines of an id together. Comments: `_compact_ledger` and `_compact_lines`
- `.cwf/lib/CWF/SecurityReview.pm` - `ledger_state` returns `ledger-` and the reason. Comments: `ledger_state` and the `classify_dir` return list

### Supporting Changes
- `.cwf/docs/skills/security-review.md` - § "Run attribution": the new row, the `ledger-unavailable` row, the prose under the table, the paragraph on id reuse
- `.cwf/docs/skills/plan-review.md`, `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md` - name the values and point to the table
- `.cwf/docs/glossary.md` - the launch-ledger entry: D1, D2, and a pointer to the table
- `.cwf/scripts/command-helpers/security-review-classify` - comments only: the header and the two inline ones
- `.cwf/security/script-hashes.json` - refresh `sha256` for each changed file it lists, in the same commit
- `t/run-marker-contract.t`, `t/artefacthelpers.t`, `t/security-review-classify.t`, `t/subagentstop-changeset-review-capture.t` - tests, see e-

## Implementation Steps
### Step 1: Tests first
- [x] Write the tests of e-, and see each fail for the reason it names, except those that pin what already holds

### Step 2: Core Implementation
- [x] `read_ledger`: `next if exists $entries{$id}` after both format checks, in place of the `malformed` return
- [x] `_compact_lines`: collect the lines with a valid run id, noting each line's `agent_id` (from the start of the line, if it has one) and whether it is within retention. Then keep a line if it is, or if its id has one that is. The final newline, the size log, the unchanged-file check and the write stay
- [x] `ledger_state`: both failure returns become `"ledger-$perr"` and `"ledger-$rerr"`

### Step 3: Documentation
- [x] The reference table and its prose first, then the documents and comments that point to it
- [x] State once, under the table, when the late-report check is off, and remove the sentence that says so from the two exec skills and the classifier's header. It is off for every reviewer when the ledger is absent or cannot be read. With `ledger-unavailable` it is off only for a reviewer with no launch record: one resumed from an earlier round still counts as late
- [x] Correct "no reviewer has a launch record" where it is said of `ledger-unavailable`: none has one for this round
- [x] Search `.cwf`, `.claude` and `docs` for `ledger-absent`, `ledger-unavailable` and "own run epoch", and check each hit against the table and D2

### Step 4: Validation
- [x] Refresh the hashes, run `cwf-manage validate`, then the full suite

## Code Changes
### Before
```perl
return wantarray ? (undef, 'malformed') : undef if exists $entries{$id};
```

### After
```perl
next if exists $entries{$id};
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Followed, with one change: the resume test went into the hand-back hook's test file. The start hook gained a comment change that the plan did not list.

## Lessons Learned
The search terms in the plan were the old values and phrases. They missed prose that told the old story in other words.
