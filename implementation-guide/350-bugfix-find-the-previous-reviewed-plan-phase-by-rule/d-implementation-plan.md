# Find the previous reviewed plan phase by rule - Implementation Plan
**Task**: 350 (bugfix)

## Task Reference
- **Tracker ID**: internal-350
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/350-find-the-previous-reviewed-plan-phase-by-rule
- **Template Version**: 2.2

## Goal
Implement Find the previous reviewed plan phase by rule following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a few lines of code (Efficient); buys the right predecessor for every task type (Correct)
- **Expected size**: 50
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/plan-round-resolve` - one function gives the previous plan type; both lookups call it; the table goes
  - **Deletes**: %PREV_PLAN_TYPE
- `.cwf/docs/skills/plan-review.md` - the rule, the new cause of "unknown", and which stderr lines to pass on

### Supporting Changes
- `.cwf/lib/CWF/TaskLayout.pm` - comment only: the sentence naming the one caller of `phases_before`
- `t/v22-rounds.t`, `t/plan-round-resolve.t` - the new cases
- `.cwf/security/script-hashes.json` - the hash of each changed file that has one

## Implementation Steps
### Step 1: Tests first
- [ ] `t/v22-rounds.t`: let `v22_repo` make a chore (no `c-`), and add the cases in e-
- [ ] `t/plan-round-resolve.t`: add the v2.1 chore
- [ ] Run both: the chore and leftover-file cases fail, everything else passes

### Step 2: The script
- [ ] Add `previous_plan_type`, which returns a plan type, `none` or `unknown`:
  - `none` for a requirements plan, without asking for the phase set
  - otherwise `CWF::TaskLayout::phases_before` of the task's set and the plan's file name; `unknown` when it gives no names
  - otherwise the last of those names that is in `%PLAN_FILE`, as its type; `none` if there is none
- [ ] `resolve_cross_phase` and `resolve_cross_phase_v22` call it. `none` keeps the present "absent" text; `unknown` gives `unknown_predecessor`, with the version in the v2.2 one
- [ ] Remove `%PREV_PLAN_TYPE`; correct the comments at the header's construct rule, above `%PLAN_FILE` and above `resolve_cross_phase`

### Step 3: The document
- [ ] Step 0's introduction: 0f is a helper like the others, not a lookup in a table
- [ ] `prior_lens_review`: "the nearest earlier phase, among the reviewed plan phases (`b-`, `c-`, `d-`), in the task's phase set"; the table goes
- [ ] The causes of `predecessor state unknown` gain: the phase set cannot be determined, or lacks the phase under review
- [ ] The v2.2 list's item 3, which is what a v2.2 review follows: the values are as 0f describes `prior_lens_review`, and any `warning:` or `[CWF]` line on stderr goes to the user
- [ ] 0f's own stderr sentence, for v2.1, covers `[CWF]` lines as well as `warning:` ones

### Step 4: Finish
- [ ] Cut the caller sentence above `phases_before`
- [ ] Refresh the hashes, run both test files, then the full suite and `cwf-manage validate`

## Code Changes
### Before
```perl
my $prev_type = $PREV_PLAN_TYPE{ $opt{plan_type} };   # 'design' for every implementation plan
```

### After
```perl
my $prev_type = previous_plan_type();                 # from the task's phase set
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
All four steps done.

## Lessons Learned
Check which format's readers reach a step before changing it.
