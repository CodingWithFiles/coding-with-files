# Risk-assess reviewer findings in the review reduce - Implementation Execution
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: c3fa7b6bbbb19f17dce05af9adb808ec6c256793
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Setup
- **Actual**: no commit since Task 319 touches the three hashed files; each refresh
  covers only this task's edit.

### Step 2: Test first (D6)
- **Actual**: subtest `D6: the judged weight is warned about, never refused` added to
  `t/limit-decision-agreement.t` on its own `repo()`, one first round with a `privacy`
  report; all 12 planned cases. Before the helper change: 8 failures, exactly the
  warning assertions of cases 1, 4, 5, 6; the rest passed.
- **Deviations**: case 8 (re-flag after the line) is folded into case 2's call, which
  re-flags `robustness-1` after case 1 and checks the flag count stays 1.

### Step 3: The helper (D6)
- **Actual**: as planned: `my $weight_why;` before the resolution block, the check
  after the existing refusals, the warning after staging and the success line. POD
  paragraph added. `t/cwf-record-finding-resolution.t` now expects exactly the one
  warning line on stderr. Both files green.
- **Deviations**: the comment citing "plan-review.md step 5" now says question 6 (the
  step back moved from 5 to 6 in D1's order).

### Step 4: The rule (D1–D4, D7)
- **Actual**: § "Weighing a finding" rewritten: questions 1–6 plus once-per-round 7,
  D2's outcomes (the old `Correct` sentence gone), the line-form copy replaced by a link,
  D7's `Decision (…)` form, and an `author-findings` anchor holding D4's line and
  routing. Step-back block unchanged except "step 5's" → "question 6's". § "The header,
  and the Author Response block" holds D3's form, two examples and the
  line-before-flag rule.

### Step 5: The glossary (D5)
- **Actual**: `important finding`, `flag` (`raised`) and `security finding` changed as
  D5 says; the last links to the new `#author-findings` anchor.

### Step 6: Hashes and checks
- **Actual**: three `sha256` entries refreshed; working modes 0500/0400/0400 restored;
  `cwf-manage validate` OK. AC5 grep: no rule text holds the old phrases (remaining
  hits are unrelated uses, and the BACKLOG entry describing the old rule).

### Round 1 fixes (`059e8fe9cb87-1796808545`)
- The Author Response line is read once for both the `declined` refusals and the
  weight check (improvements-1, misalignment-2); the long ternary line is gone
  (best-practice-1).
- An `applied` flag over a line naming another verb now warns (robustness-1), with a
  test case.
- The author-findings target is a `##### Author findings` heading, moved to the end of
  § "Weighing a finding" so it does not swallow the step-back text; the glossary link
  names it (misalignment-1). A stale "Step 5 above" in the same section now says "the
  weighing above".

### Round 2 fixes (`8733271e6a51-1796808938`)
- The warning opens "`<label>`'s Author Response line is incomplete (`<why>`)", true for
  all three causes, where "has no judged weight" misdescribed the verb case
  (robustness-1).
- The new ternary row and the warning and POD lines rewrapped to the file's ~100
  columns (best-practice-1; round 1's fix had not fully done so).

### Owner step (pending)
The five phase skills' resolve step: `applied` — fix it, and the next round reviews it
→ `applied` — write its Author Response line, then fix it; the next round reviews it.
Put to the owner after this phase's review; `.claude/skills/` is not writable here.

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (AC6 measured at g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a (the owner step is the owner's, by plan)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `b13572d96ba2-1796809254`

### Security Review

**State**: no findings

Summary: the reworded weight warning echoes only a lowercase-letters verb from the report, the validated flag and the finding label; the security decline refusal still runs before any write; the script's hash is refreshed with its owner-only permissions unchanged

### Best-Practice Review

**State**: no findings

Summary: last round's line-length fix in the finding-flag helper is in (the ternary row and its doc paragraph are back within about 100 columns); the reworded warning, its guarded named message and the two updated tests conform to the Perl layout and expression sources

### Improvements Review

**State**: no findings

Summary: the round-2 changes only reword the finding-resolution helper's warning and add one local variable copying the existing no-weight one; the response line is still read once, and no doc or test still uses the old wording

### Robustness Review

**State**: no findings

Summary: last round's fix is in: the weight warning now opens by saying the finding's response line is incomplete, which is true for a wrong verb too; the verb string is built only when a parsed line exists, so it cannot touch an undefined value, and both tests match the new text

### Misalignment Review

**State**: no findings

Summary: the reworded weight warning keeps the glossary's Author Response line term and the helper's existing refusal wording, reuses the single response-line read, and refreshes the helper's hash with permissions unchanged

### Privacy Review

**State**: no findings

Summary: the implementation changeset names only repo-relative paths, public CwF helper and test names, task numbers, hashes, run keys and made-up test strings, with no person, host, account, private service, internal URL or local tool output

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Implemented in three review rounds (5 and 2 minor findings, all applied; round 3 clean).

## Lessons Learned
*To be captured during retrospective*
