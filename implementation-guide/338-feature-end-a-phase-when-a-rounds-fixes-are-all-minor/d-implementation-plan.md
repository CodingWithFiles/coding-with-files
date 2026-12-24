# End a phase when a round's fixes are all minor - Implementation Plan
**Task**: 338 (feature)

## Task Reference
- **Tracker ID**: internal-338
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/338-end-a-phase-when-a-rounds-fixes-are-all-minor
- **Template Version**: 2.2

## Goal
Let a review round whose applied findings are all minor end its phase, following the design's decisions D1 to D5.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: buys Efficient (fewer review rounds) and Simple (one order of steps for the author), and spends a
  little Correct: a minor fix goes one phase longer before a reviewer sees it
- **Expected size**: 200
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskState.pm` - `limit_decision` answers below the limit too, by a new `_below_limit`; `_limit_decision`
  can skip its check of the limit's value; `owner_question` changes the fix-round line; the POD of both
- `.cwf/lib/CWF/SecurityReview.pm` - `grade_holds_open`; `_findings_numbers` also gives each finding's lines; the comment
  above `verdict_detail`
- `.cwf/lib/CWF/ReportPreserve.pm` - `judged_weight`
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` - its warning asks `judged_weight`; header and help text
- `.cwf/scripts/command-helpers/security-review-changeset` - `agent_closed_note` and the legend line

### Supporting Changes
- `.cwf/docs/glossary.md` - "agent close" holds the rule; "round limit", "flag", "settled finding", "important finding",
  "security finding" and "grade" agree with it
- `.cwf/docs/skills/plan-review.md` - "Weighing a finding" and the author's own findings; the passages on the round limit
- `.cwf/docs/skills/checkpoint-commit.md`, `security-review.md`, `retrospective-extras.md` (all in `.cwf/docs/skills/`) and
  `.cwf/docs/reference/cwf-markdown-reader.md` - one line each, with a link
- `.cwf/docs/skills/cwf-agent-shared-rules.md` - tells reviewers that an unreadable grade or count costs another round
- `BACKLOG.md` - "Link the round-limit paragraph from the skills" is retired: four of its five skills lose the paragraph,
  and the fifth, the testing skill, has rules of its own in it
- `.claude/skills/` - `cwf-requirements-plan`, `cwf-design-plan`, `cwf-implementation-plan`, `cwf-implementation-exec` and
  `cwf-retrospective`
- `.cwf/security/script-hashes.json` - new hashes, in the same commit
- Tests: `t/security-review-module.t` (grades), `t/limit-decision-units.t` (`judged_weight`, the fix-round line),
  `t/limit-decision-agreement.t` (the decision, and the reviewers' note, which no test covers today),
  `t/commit-closure.t` (the closing commit), `t/retrospective-round.t`, `t/workflow-manager-control.t`,
  `t/cwf-record-finding-resolution.t` (the weight warning), and any test that pins a changed sentence

## Implementation Steps
### Step 1: Record today's answers
- [ ] A scratch script puts every kept round of every v2.2 task through `limit_decision`, as if it were its phase's
      newest, and writes down the answers. Squashed tasks have no seals left in history, so the script hands the round
      records in through the existing `seals` argument. It asks with `records_only`, as the status walk does, so backlog
      entries retired since do not change an answer

### Step 2: Weights (D2)
- [ ] Tests first: a table of grade forms for `grade_holds_open`, taken from forms that reviewers wrote
- [ ] `_findings_numbers` becomes `_findings_list`: one list of findings, each with its number and its lines up to the
      next numbered line. `verdict_detail`, its only caller, takes the numbers from it
- [ ] `grade_holds_open($body, $n)`: find the grades in finding `n`. None gives undef. More than one, or one that says
      neither word, gives `has a grade that cannot be read`. One that says `important` anywhere after the word "Grade"
      gives `is important`. One that says `minor` gives undef
- [ ] `judged_weight($reason)`: the first word when it is `important` or `minor` in any letter case, else undef. The flag
      helper's warning uses it

### Step 3: The decision (D1)
- [ ] Tests first, and each seen to fail: a table with a row for every kind of round that e- lists
- [ ] `_limit_decision`: a named argument leaves the limit's value unchecked, and `agent-close` also names the applied
      findings, beside the `security` ones it names today
- [ ] `limit_decision`: when the phase is not at the limit, is one of b-, c-, d- and f-, and has a counted round, answer
      with `_below_limit`; otherwise `not-at-limit` as now. All of `_below_limit` runs inside an `eval`, and a failure
      is a reason like any other, cut to one line by `_one_cause`
- [ ] `_below_limit` works in this order:
  1. Read the round's flags. When every reviewer with findings has one and none is `applied` or `raised`, answer
     `not-at-limit` with no reason: today's rule alone decides
  2. Ask `_limit_decision`. `flags-pending` gives `not-at-limit` with the labels and a reason; any other answer but
     `agent-close` gives `not-at-limit` with a reason
  3. `agent-close` with a security finding applied, or with an applied finding held open by a weight, gives
     `not-at-limit` with a reason. Otherwise it stands
- [ ] For each applied finding: read the kept report once per reviewer (`preserved_report_path`, `read_bytes`), check the
      reviewer's part against the round record (`author_response_region`), decode it strictly (`decode_text`), then ask
      `grade_holds_open` (not for privacy) and `judged_weight` (on `author_response_line`'s reason). A report that fails
      a check gives the reason "its report cannot be read"

### Step 4: What the author and the next reviewers are told (D3, D4)
- [ ] Tests first here too, for the two lines of `control` and for the reviewers' note
- [ ] `owner_question`, route `fix`: with labels, the existing "record a flag for each finding" line; else `apply the
      fixes, then re-run Step 8 (fix round)`, followed by the reason when there is one
- [ ] `agent_closed_note`: `not-at-limit` with a reason gives `undetermined`; without one, nothing, as now
- [ ] The legend says that the phase's applied findings are in `<run-dir>` and that no round has checked their fixes

### Step 5: Documents and skills (D5)
- [ ] The glossary entry "agent close" first, then the other files, each with a line and a link
- [ ] In the four skills the "At the round limit" paragraph goes. Its clause on putting a choice to the owner moves into
      the flag step, beside "stop and ask the owner". The line below it, about an owner who does not answer, stays
- [ ] Search the shipped documents, the skills, `.cwf/lib` and `.cwf/scripts` for "round limit", "at the limit", "fix
      round", "next round reviews" and "grade", and read each hit. Known comments that change: above the call in
      `.cwf/scripts/command-helpers/workflow-manager.d/control`, in `Seal.pm`'s `_closure`, in `phase_review_audit`'s
      POD, in `owner_question`, and above `agent_closed_note`

### Step 6: Check
- [ ] Change the tests that expect a fix round after one minor or ungraded finding
- [ ] Run the script of step 1 again. Every round below the limit that now closes its phase is compared with the count
      that b- measured, and every closed phase whose last round now carries a reason is read. f- explains both
- [ ] Task 338's own closed b- and c- read as before
- [ ] Read every applied finding with no grade in the kept reports, as D2 asks
- [ ] Refresh the hashes and permissions, then `cwf-manage validate` and the full test suite

## Code Changes
### Before
```perl
return ('not-at-limit') unless $at;
my @r = eval { _limit_decision(task_dir => $task_dir, …, count => $c) };
```

### After
```perl
my %arg = (task_dir => $task_dir, …, count => $c);
unless ($at) {
    return ('not-at-limit') unless $letter =~ /\A[bcdf]\z/ && $c && $c->{counted};
    my @r = eval { _below_limit(%arg) };
    return $@ ? ('not-at-limit', {why => _one_cause($@)}) : @r;
}
my @r = eval { _limit_decision(%arg) };
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**


## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Applied as written, but for the commit test, which came late. 462 production lines against 200 expected.

## Lessons Learned
Count the documents that repeat a rule when estimating a change to it.
