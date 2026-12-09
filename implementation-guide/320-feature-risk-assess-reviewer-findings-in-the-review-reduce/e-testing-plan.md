# Risk-assess reviewer findings in the review reduce - Testing Plan
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: c3fa7b6bbbb19f17dce05af9adb808ec6c256793

## Goal
Define test strategy and validation approach for Risk-assess reviewer findings in the review reduce.

## Test Strategy
### Test Levels
- **Integration (helper, automated)**: the D6 subtest in `t/limit-decision-agreement.t`
  runs `cwf-record-finding-resolution` against a scratch repo (d- Step 2 cases 1–12).
  It covers b- AC3, and AC4's helper clauses.
- **Document checks (at g-, by reading and grep)**: the rule's text against b- FR1–FR6
  and c- D1–D4/D7 (AC1, and AC4's text clauses as c- supersedes them); the stale-sentence
  sweep (AC5).
- **Acceptance (measurement)**: c- D8 re-weighs Task 318's 59 exec findings in a fresh
  session (AC6).
- **Regression**: the full `prove -rQ -j16 t/`.

### Test Coverage Targets
- Every branch of the new warning: the line is missing, the weight word is missing, the
  weight word is only a prefix, the line is complete, and the exempt cases (privacy,
  `raised`, `backlog`).
- Every existing refusal that the warning sits beside still fires, with no warning
  printed before it (cases 7 and 12).
- No test is disabled or weakened. The one test that expected empty stderr gains the
  warning in its expectation.

## Test Cases
### Functional Test Cases
- **TC-1 (AC3): an incomplete line is warned about, and the flag still records.**
  - **Given** the D6 subtest's own repo, with one first round below the limit.
  - **When** `applied` or `declined` is flagged and the line is missing (case 1), has no
    weight word (cases 4 and 6), or has `minority` (case 5).
  - **Then** the run exits 0, prints one `warning:` line after `recorded …` naming the
    label and saying a re-run replaces the flag, and writes the flag to `resolutions`.
- **TC-2 (AC3): complete lines and exempt lines are silent.**
  - **When** the line starts with `minor;` (case 2) or `important (reviewer: minor)`
    (case 3); or the lens is privacy (case 11); or the flag is `raised` or `backlog`
    (case 9).
  - **Then** the run exits 0 and stderr carries no warning.
- **TC-3 (AC3): a re-run clears the warning.**
  - **When** case 1's line is written and the same label is flagged again (case 8).
  - **Then** there is no warning, and `resolutions` holds a single flag for the label.
- **TC-4 (AC4): the security refusals are unchanged.**
  - **Then** a declined security finding is still refused (existing assertion, lines
    273–275). A `minor` `applied` security finding is recorded (case 10, by the owner's
    decision). A declined line with no objective is refused with no warning first
    (case 7). A `raised` finding re-flagged `applied` is refused with no warning (case 12).
- **TC-5 (AC1, AC4 text): the rule's text.**
  - **When** `plan-review.md` § "Weighing a finding", § "The header, and the Author
    Response block" and the three glossary entries are read.
  - **Then** each of FR1–FR6 and D1–D4/D7 has a sentence that states it. The security
    question comes first. A security finding judged not real is raised. A security
    finding's weight is never lowered. A self-found security issue is routed to the owner
    at the round limit and when it is not fixed. The line form has one home, and "line
    before flag" is stated. Write each check off in g- against its source line.
- **TC-6 (AC2): one line per finding, nothing new.**
  - **Then** D3's form is a single `- <label>: <verb> — …` line. The diff adds no
    subagent, round or record.
- **TC-7 (AC5): the stale sentences are gone.**
  - **When** the repo is grepped for "A `Correct` concern is not declined", "never
    recorded" and "Only the security cases are enforced".
  - **Then** none of the three is found in its old form.
- **TC-8 (AC6): the benefit is measured.**
  - **When** a fresh session re-weighs all 59 Task 318 exec findings under the new rule.
  - **Then** it passes when no security finding is declined or down-graded and every
    resolution is one line. Report the share of minor findings declined, with no target.

### Non-Functional Test Cases
- **Security**: TC-4. Also, the warning echoes only the label and fixed reason strings,
  never report text. Check this in the diff at g-.
- **Usability**: the warning names its cause and its repair (TC-1).
- **Reliability**: a missing or unreadable report produces a warning, never a die (case 1
  runs with no line; the existing test runs with no report).
- **Integrity**: `cwf-manage validate` is clean after the hash refresh.

## Test Environment
### Setup Requirements
- Scratch repos come from the existing `repo()`/`round()` helpers in
  `t/limit-decision-agreement.t`. The D6 subtest builds its own repo, adding a privacy
  findings report.
- The AC6 measurement needs a fresh Claude session at g-, because agent definitions are
  cached per session. The owner runs it, or approves its run.

### Automation
- `prove -rQ -j16 t/`, run in the background.

## Validation Criteria
- [ ] TC-1 to TC-4 pass, and the full suite is green.
- [ ] TC-5 to TC-7 are written off in g-, each against its source line.
- [ ] TC-8 passes, and the decline share is reported.
- [ ] `cwf-manage validate` is clean.
- [ ] The owner step (the five skills' resolve clause) is done on the task branch, or
  recorded as still open.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1..TC-8 all pass. TC-8's corpus was 67 findings, not 59: the plan miscounted.

## Lessons Learned
*To be captured during implementation*
